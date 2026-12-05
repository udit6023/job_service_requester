
import 'package:data_repository/data_repository.dart';
import 'package:flutter/material.dart';
import 'package:unified_map_view/unified_map_view.dart';
import 'package:unified_map_view/maplibre.dart';
import '../../job_service_requester.dart';


class RequesterTrackingScreen extends StatefulWidget {
  const RequesterTrackingScreen({
    super.key,
    required this.socketHandler,
    required this.venueName,
  });

  final RequesterSocketHandler socketHandler;
  final String venueName;

  @override
  State<RequesterTrackingScreen> createState() =>
      _RequesterTrackingScreenState();
}

class _RequesterTrackingScreenState
    extends State<RequesterTrackingScreen> {

  late UnifiedMapController _mapController;

  static const String _workerMarkerId = 'assigned-worker-marker';

  bool _mapReady = false;
  bool _workerMarkerAdded = false;

  @override
  void initState() {
    super.initState();

    _mapController = UnifiedMapController(
      initialProvider: MapProvider.mapLibre,
      venueName: widget.venueName,
      initialLocation: UnifiedCameraPosition(
        mapLocation: MapLocation(
          latitude: 28.6139,
          longitude: 77.2090,
        ),
        zoom: 16,
        bearing: 0,
        tilt: 0,
      ),
      providers: {
        MapProvider.mapLibre: MaplibreMapProvider(),
      },
      onVenueRendered:_renderWorkerLoc,
      styleConfig: MapStyleConfig(immersive: false)
    );

    widget.socketHandler.addListener(_onSocketChanged);

    // IMPORTANT:
    // Socket listeners are initialized here, not job creation.
    // Job creation is already handled by your existing button.
    widget.socketHandler.initialize();
  }

  void _renderWorkerLoc(){
    _mapReady = true;

    final location = widget.socketHandler.workerLocation;

    if (location != null) {
      _updateWorkerMarker(location);
    }
  }

  void _onSocketChanged() {
    if (!mounted) return;

    final socket = widget.socketHandler;

    if (socket.status == RequesterStatus.tracking &&
        socket.workerLocation != null) {
      _updateWorkerMarker(socket.workerLocation!);
    }

    setState(() {});
  }

  Future<void> _updateWorkerMarker(TrackingUpdate location) async {
    if (!_mapReady) return;
    _mapController.showWorkerLocation(workerId: _workerMarkerId, latitude: location.lat??0.0, longitude: location.lon??0.0, floor: location.floor??0);
  }

  Future<void> _removeWorkerMarker() async {
    if (!_workerMarkerAdded) return;

    try {
      await _mapController.removeMarker(_workerMarkerId);
      _workerMarkerAdded = false;
    } catch (e) {
      debugPrint('Worker marker removal failed: $e');
    }
  }

  Widget _buildBottomPanel(RequesterSocketHandler socket) {
    switch (socket.status) {
      case RequesterStatus.tracking:
        return _trackingPanel(socket);

      case RequesterStatus.rejected:
        return _rejectedPanel();

      case RequesterStatus.completed:
        return _completedPanel();

      case RequesterStatus.noResponders:
        return _noRespondersPanel();

      case RequesterStatus.error:
        return _errorPanel(socket);

      default:
        return const SizedBox.shrink();
    }
  }

  Widget _trackingPanel(RequesterSocketHandler socket) {
    final location = socket.workerLocation;

    return _panel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.delivery_dining, size: 30),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Worker assigned',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Icon(Icons.circle, color: Colors.green, size: 12),
            ],
          ),
          const SizedBox(height: 12),
          if (socket.worker?.displayName != null)
            WorkerDetailsCard(worker: socket.worker)
          else
            Text('Worker ID: ${socket.workerId}'),
          const SizedBox(height: 8),
          if (location != null) ...[
            Text('Floor: ${location.floor}'),
            Text(
              location.fromBeacons
                  ? 'Location source: Indoor beacon'
                  : 'Location source: GPS',
            ),
          ] else
            const Text('Waiting for worker location...'),
        ],
      ),
    );
  }

  Widget _rejectedPanel() {
    return _panel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cancel_outlined,
              color: Colors.red, size: 42),
          const SizedBox(height: 10),
          const Text(
            'Worker declined your request',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          const Text('The worker is unable to accept this request.'),
        ],
      ),
    );
  }

  Widget _completedPanel() {
    return _panel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle,
              color: Colors.green, size: 45),
          const SizedBox(height: 10),
          const Text(
            'Request completed!',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Your requested service has been completed successfully.',
          ),
          if (widget.socketHandler.worker?.displayName != null) ...[
            const SizedBox(height: 14),
            WorkerDetailsCard(worker: widget.socketHandler.worker, caption: 'Completed by'),
          ],
        ],
      ),
    );
  }

  Widget _noRespondersPanel() {
    return _panel(
      child: const Text(
        'No workers are currently available.',
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _errorPanel(RequesterSocketHandler socket) {
    return _panel(
      child: Text('Something went wrong: ${socket.error}'),
    );
  }

  Widget _panel({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.12),
            blurRadius: 15,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // BASE LAYER: MAP
          Positioned.fill(
            child: UnifiedMapWidget(
              controller: _mapController,
            ),
          ),

          // TOP PANEL
          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            left: 16,
            right: 16,
            child: _panel(
              child: const Row(
                children: [
                  Icon(Icons.location_on, color: Colors.blue),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Tracking your assigned worker',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // BOTTOM DYNAMIC PANEL
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: _buildBottomPanel(widget.socketHandler),
            ),
          ),

          Positioned(
              right: 16,
              bottom: 200,
              child: FloorSpeedDial(controller: _mapController)),
        ],
      ),
    );
  }

  @override
  void dispose() {
    widget.socketHandler.removeListener(_onSocketChanged);
    _mapController.dispose();
    super.dispose();
  }
}
