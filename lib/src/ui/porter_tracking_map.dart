import 'dart:math' as math;

import 'package:data_repository/data_repository.dart';
import 'package:flutter/material.dart';
import 'package:unified_map_view/maplibre.dart';
import 'package:unified_map_view/unified_map_view.dart';

import '../ApiModels/landmark.dart';
import 'requester_style.dart';

/// The venue map for a job: the pick-up and delivery pinned, the porter's
/// live position ([porter]) as a stick figure, the path the porter takes
/// (Data_Repository's `routing.masterPath3d`), a column of floors on the
/// right and a button that centres on the porter.
///
/// Like the worker's app: the path from the porter's position to the
/// pick-up, then, once [pickedUp], to the delivery; asked again once the
/// porter moved 15 m or changed floor, at most every 10 s. [padding] is the
/// part covered by the host's sheet and top bar.
///
/// The camera goes to the porter's first position, or to the pick-up until
/// there is one; after that it stays where the viewer leaves it.
class PorterTrackingMap extends StatefulWidget {
  const PorterTrackingMap({
    super.key,
    required this.venueName,
    required this.source,
    required this.destination,
    this.porter,
    this.pickedUp = false,
    this.padding = EdgeInsets.zero,
    this.zoom = 19,
  });

  final String venueName;
  final Landmarks source;
  final Landmarks destination;

  /// The porter's latest position; null hides the porter.
  final TrackingUpdate? porter;

  /// The porter has the item: the path goes to the delivery.
  final bool pickedUp;
  final EdgeInsets padding;
  final double zoom;

  @override
  State<PorterTrackingMap> createState() => _PorterTrackingMapState();
}

const _porterId = 'assigned-porter';

/// Pin ids hold no building id: a floor change removes markers whose id
/// contains the building's. They are shown and hidden by _syncPins.
const _sourcePin = 'requestpinpickup';
const _destinationPin = 'requestpindestination';

/// Path polyline ids: `reqroute<n>`, one per run of the path on the shown
/// floor. No "path" and no building id in them: the map removes polylines
/// by substring on its own path redraws and floor changes. `path: true` in
/// the properties still puts them on the path layer (white casing, arrows).
const _routePrefix = 'reqroute';
const _routeColor = '#448AFF';

MapLocation? _locationOf(Landmarks l) {
  final lat = double.tryParse(l.properties?.latitude ?? '');
  final lng = double.tryParse(l.properties?.longitude ?? '');
  if (lat == null || lng == null) return null;
  return MapLocation(latitude: lat, longitude: lng);
}

class _PorterTrackingMapState extends State<PorterTrackingMap> {
  late final UnifiedMapController _controller;
  bool _rendered = false;
  bool _focused = false;
  bool _porterShown = false;
  final _shownPins = <String>{};

  /// The path on the map, and what was drawn for it.
  List<PathPoint> _route = const [];
  final _routeIds = <String>[];
  String? _routeDrawn;
  bool _drawingRoute = false;

  /// Where the path was asked from, and when.
  PathPoint? _routeFrom;
  DateTime? _routeAt;
  int _routeRequest = 0;

  @override
  void initState() {
    super.initState();
    _controller = UnifiedMapController(
      initialProvider: MapProvider.mapLibre,
      providers: {MapProvider.mapLibre: MaplibreMapProvider()},
      venueName: widget.venueName,
      initialLocation: UnifiedCameraPosition(
        mapLocation: _locationOf(widget.source) ?? MapLocation(latitude: 28.6139, longitude: 77.2090),
        zoom: 16,
        bearing: 0,
        tilt: 0,
      ),
      onVenueRendered: _onRendered,
      styleConfig: MapStyleConfig(immersive: false),
    );
    _controller.addListener(_syncPins);
    _controller.addListener(_syncRoute);
  }

  /// maplibre_gl_web doesn't implement content insets and throws; on web the
  /// map then centres on its full area instead of the part above the sheet.
  Future<void> _setInsets({bool animated = true}) async {
    try {
      await _controller.setContentInsets(widget.padding, animated: animated);
    } on UnimplementedError {
      // Web.
    }
  }

  Future<void> _onRendered() async {
    _rendered = true;
    await _setInsets(animated: false);
    _syncPorter();
    _syncPins();
    _updateRoute();
    if (!_focused) {
      // No porter position yet: show the pick-up on its floor.
      final pickup = _locationOf(widget.source);
      final floor = widget.source.floor;
      if (pickup != null) {
        if (floor != null) await _controller.changeAllBuildingsFloor(floor: floor);
        await _controller.animateCamera(pickup, zoom: widget.zoom, duration: const Duration(milliseconds: 600));
      }
    }
  }

  @override
  void didUpdateWidget(PorterTrackingMap old) {
    super.didUpdateWidget(old);
    if (!_rendered) return;
    if (old.padding != widget.padding) _setInsets();
    if (old.porter != widget.porter) _syncPorter();
    if (old.pickedUp != widget.pickedUp) {
      // The old path goes at once; the new one follows.
      _route = const [];
      _routeFrom = null;
      _routeAt = null;
      _routeRequest++;
      _syncRoute();
    }
    if (old.porter != widget.porter || old.pickedUp != widget.pickedUp) _updateRoute();
  }

  static PathPoint? _pointOf(Landmarks l) {
    final at = _locationOf(l);
    return at == null ? null : PathPoint(latitude: at.latitude, longitude: at.longitude, level: l.floor ?? 0);
  }

  /// Asks for the path from the porter's position to the place they're
  /// heading for, when they moved 15 m or changed floor since the last ask,
  /// at most every 10 s. A failed ask is tried again once due.
  void _updateRoute() {
    if (!_rendered) return;
    final p = widget.porter, to = _pointOf(widget.pickedUp ? widget.destination : widget.source);
    if (p == null || p.lat == null || p.lon == null || to == null) return;
    final at = PathPoint(latitude: p.lat!, longitude: p.lon!, level: p.floor ?? 0);
    final from = _routeFrom;
    final moved = from == null || from.level != at.level || _metres(from, at) > 15;
    final due = _routeAt == null || DateTime.now().difference(_routeAt!) > const Duration(seconds: 10);
    if (!moved || !due) return;
    _routeFrom = at;
    _fetchRoute(at, to);
  }

  Future<void> _fetchRoute(PathPoint from, PathPoint to) async {
    final request = ++_routeRequest;
    _routeAt = DateTime.now();
    final result = await DataRepository.instance.routing.masterPath3d(source: from, destination: to);
    if (!mounted || request != _routeRequest) return;
    if (result.success) {
      _route = result.path;
      _syncRoute();
    } else {
      debugPrint('[PorterTrackingMap] no path: ${result.message}');
      _routeFrom = null;
    }
  }

  static double _metres(PathPoint a, PathPoint b) {
    const r = 6371000.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(b.latitude - a.latitude);
    final dLon = rad(b.longitude - a.longitude);
    final h = math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(a.latitude)) * math.cos(rad(b.latitude)) * math.pow(math.sin(dLon / 2), 2);
    return 2 * r * math.asin(math.sqrt(h));
  }

  /// The floor the path is drawn for: that shown for the place the porter
  /// is heading to, else for the building in focus.
  int? get _shownFloor {
    final bid = (widget.pickedUp ? widget.destination : widget.source).buildingID;
    return (bid == null ? null : _controller.selectedFloor[bid]) ?? _controller.focusBuildingSelectedFloor;
  }

  /// Draws the path's runs on the shown floor, replacing what was drawn.
  /// Runs on every map change, so it only redraws when the path or the
  /// floor changed.
  Future<void> _syncRoute() async {
    if (!_rendered || _drawingRoute) return;
    final route = _route;
    final floor = _shownFloor;
    final key = '${identityHashCode(route)}|$floor';
    if (key == _routeDrawn) return;
    _drawingRoute = true;
    try {
      for (final id in _routeIds) {
        await _controller.removePolyline(id);
      }
      _routeIds.clear();
      final runs = <List<MapLocation>>[];
      for (var i = 0; i < route.length; i++) {
        if (route[i].level != floor) continue;
        if (i == 0 || route[i - 1].level != floor) runs.add([]);
        runs.last.add(MapLocation(latitude: route[i].latitude, longitude: route[i].longitude));
      }
      for (final run in runs.where((r) => r.length >= 2)) {
        final id = '$_routePrefix${_routeIds.length}';
        _routeIds.add(id);
        await _controller.addPolyline(GeoJsonPolyline(
          id: id,
          points: run,
          properties: const {'path': true, 'style': 'solid', 'fillColor': _routeColor, 'width': 8.0, 'fillOpacity': 1.0},
        ));
      }
      _routeDrawn = key;
    } finally {
      _drawingRoute = false;
    }
    // The path or the floor may have changed while drawing.
    if (mounted && '${identityHashCode(_route)}|$_shownFloor' != _routeDrawn) _syncRoute();
  }

  void _syncPorter() {
    if (!_rendered) return;
    final p = widget.porter;
    if (p == null || p.lat == null || p.lon == null) {
      if (_porterShown) {
        _porterShown = false;
        _controller.removeWorkerLocation(_porterId);
      }
      return;
    }
    _porterShown = true;
    _controller.showWorkerLocation(workerId: _porterId, latitude: p.lat!, longitude: p.lon!, floor: p.floor ?? 0);
    if (_focused) return;
    _focused = true;
    _controller.animateCamera(
      MapLocation(latitude: p.lat!, longitude: p.lon!),
      zoom: widget.zoom,
      duration: const Duration(milliseconds: 600),
    );
  }

  /// Each pin is drawn while its building shows its floor.
  void _syncPins() {
    if (!_rendered) return;
    void sync(String id, Landmarks l, GeoJsonMarker Function(MapLocation) marker) {
      final at = _locationOf(l);
      final bid = l.buildingID;
      final visible = at != null && (bid == null || l.floor == null || _controller.selectedFloor[bid] == l.floor);
      if (visible && !_shownPins.contains(id)) {
        _shownPins.add(id);
        _controller.addUserMarker(marker(at));
      } else if (!visible && _shownPins.remove(id)) {
        _controller.removeMarker(id);
      }
    }

    sync(_sourcePin, widget.source, (at) => PredefinedMarkers.getSourceMarker(at, _sourcePin));
    sync(_destinationPin, widget.destination, (at) => PredefinedMarkers.getDestinationMarker(at, _destinationPin));
  }

  Future<void> _centerOnPorter() async {
    final p = widget.porter;
    if (p == null || p.lat == null || p.lon == null) return;
    await _controller.changeAllBuildingsFloor(floor: p.floor ?? 0);
    await _controller.animateCamera(
      MapLocation(latitude: p.lat!, longitude: p.lon!),
      zoom: widget.zoom,
      duration: const Duration(milliseconds: 600),
    );
  }

  @override
  void dispose() {
    _controller.removeListener(_syncPins);
    _controller.removeListener(_syncRoute);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pad = widget.padding;
    final hasPorter = widget.porter?.lat != null;
    return Stack(
      fit: StackFit.expand,
      children: [
        UnifiedMapWidget(controller: _controller),
        Positioned(
          right: 16,
          top: pad.top + 12,
          bottom: pad.bottom + 84,
          child: Align(
            alignment: Alignment.topRight,
            child: _FloorColumn(
              controller: _controller,
              porterFloor: hasPorter ? widget.porter?.floor ?? 0 : null,
              source: widget.source,
              destination: widget.destination,
            ),
          ),
        ),
        if (hasPorter)
          Positioned(
            right: 16,
            bottom: pad.bottom + 16,
            child: Tooltip(
              message: 'Centre on the porter',
              child: Material(
                color: RequesterColors.surface,
                shape: const CircleBorder(),
                elevation: 3,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _centerOnPorter,
                  child: const SizedBox(
                    width: 52,
                    height: 52,
                    child: Icon(Icons.my_location, color: RequesterColors.amberDark),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Floors of the building in view, top first, with dots for where the
/// porter (amber), the pick-up (green) and the delivery (ink) are.
class _FloorColumn extends StatelessWidget {
  const _FloorColumn({
    required this.controller,
    required this.porterFloor,
    required this.source,
    required this.destination,
  });

  final UnifiedMapController controller;
  final int? porterFloor;
  final Landmarks source;
  final Landmarks destination;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final floors = controller.focusedBuildingAvailableFloors;
        final selected = controller.focusBuildingSelectedFloor;
        final bid = controller.focusedBuilding ?? '';
        if (floors == null || floors.length < 2 || selected == null) return const SizedBox.shrink();
        final all = controller.floorSwitchesAllBuildings;
        bool here(String? placeBid) => all || placeBid == null || placeBid == bid;
        final ordered = floors.toList()..sort((a, b) => b.compareTo(a));
        return Material(
          color: RequesterColors.surface,
          elevation: 3,
          borderRadius: BorderRadius.circular(26),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final floor in ordered)
                  _FloorButton(
                    label: _label(floor, bid),
                    selected: floor == selected,
                    dots: [
                      if (porterFloor == floor) RequesterColors.amber,
                      if (source.floor == floor && here(source.buildingID)) RequesterColors.green,
                      if (destination.floor == floor && here(destination.buildingID)) RequesterColors.ink,
                    ],
                    onTap: () {
                      if (all) {
                        controller.changeAllBuildingsFloor(floor: floor);
                      } else if (bid.isNotEmpty) {
                        controller.changeBuildingFloor(buildingID: bid, floor: floor);
                      }
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _label(int floor, String bid) {
    final level = controller.getFloorRenderLevel(floor, bid);
    return level == 0 ? 'G' : '$level';
  }
}

class _FloorButton extends StatelessWidget {
  const _FloorButton({required this.label, required this.selected, required this.dots, required this.onTap});

  final String label;
  final bool selected;
  final List<Color> dots;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label == 'G' ? 'Ground floor' : 'Floor $label',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: selected ? RequesterColors.ink : null, shape: BoxShape.circle),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : RequesterColors.ink,
                ),
              ),
              if (dots.isNotEmpty)
                Positioned(
                  right: -14,
                  top: -12,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final c in dots)
                        Container(
                          width: 10,
                          height: 10,
                          margin: const EdgeInsets.only(left: 1),
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
