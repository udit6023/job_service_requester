import 'package:data_repository/data_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../Api_client/geojson_api.dart';
import '../ApiModels/landmark.dart';
import '../initialize.dart';
import '../socketHandler.dart';
import '../widgets/worker_details_card.dart';
import 'landmark_picker.dart';
import 'porter_tracking_map.dart';
import 'requester_sign_in_view.dart';
import 'requester_style.dart';

/// The whole requester flow in one screen: choose what and where, find a
/// porter, follow them on the map, and see the delivery. While nobody is
/// signed in it shows [RequesterSignInView]; a sign-in kept from an earlier
/// run is used as is. [landmarks] are the venue's places; when null they
/// are loaded for [venueName].
class PorterRequestScreen extends StatefulWidget {
  const PorterRequestScreen({
    super.key,
    required this.venueName,
    this.landmarks,
    this.appId = 'com.iwayplus.navigation',
    this.onSignedOut,
  });

  final String venueName;
  final List<Landmarks>? landmarks;

  /// The `appId` the built-in sign-in sends.
  final String appId;

  /// Called after the requester signs out from the form's menu.
  final VoidCallback? onSignedOut;

  @override
  State<PorterRequestScreen> createState() => _PorterRequestScreenState();
}

enum _Phase { form, searching, tracking, noPorter, returned, done }

class _PorterRequestScreenState extends State<PorterRequestScreen> {
  RequesterSocketHandler get _socket => PorterSocketManager.requesterHandler;
  PorterRequesterRepository get _requester => Initialize.porter.requester;

  List<Landmarks>? _landmarks;
  bool _loadFailed = false;

  JobType _jobType = JobType.patient;
  Landmarks? _source;
  Landmarks? _destination;

  /// The job asked for; null while on the form.
  PorterJob? _job;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _landmarks = widget.landmarks?.isNotEmpty == true ? widget.landmarks : null;
    _socket.addListener(_onSocket);
    if (_signedIn) {
      _connect();
      if (_landmarks == null) _loadLandmarks();
    }
  }

  bool get _signedIn => DataRepository.instance.auth.currentUser != null;

  /// The socket brings job updates; a kept sign-in has to connect it.
  Future<void> _connect() async {
    if (!Initialize.porter.socket.isConnected) await Initialize.porter.socket.connect();
    PorterSocketManager.initialize();
  }

  Future<void> _signOut() async {
    if (_job != null) return;
    Initialize.porter.socket.disconnect();
    await DataRepository.instance.auth.signOut();
    _socket.reset();
    if (!mounted) return;
    setState(() {
      _source = null;
      _destination = null;
    });
    widget.onSignedOut?.call();
  }

  @override
  void dispose() {
    _socket.removeListener(_onSocket);
    super.dispose();
  }

  Future<void> _loadLandmarks() async {
    setState(() => _loadFailed = false);
    final api = GlobalGeoJSONVenueAPI();
    final response = await api.getGeoJSONData(widget.venueName);
    if (!mounted) return;
    setState(() {
      _landmarks = response == null ? null : api.catalyticConverter(response);
      _loadFailed = _landmarks == null;
    });
  }

  RequesterStatus? _lastStatus;

  void _onSocket() {
    if (!mounted) return;
    final status = _socket.status;
    if (status == RequesterStatus.error && _lastStatus != status && _job != null) {
      _snack('Connection problem: ${_socket.error ?? 'unknown error'}');
    }
    _lastStatus = status;
    setState(() {});
  }

  _Phase get _phase {
    if (_job == null) return _Phase.form;
    return switch (_socket.status) {
      RequesterStatus.tracking || RequesterStatus.pickedUp => _Phase.tracking,
      RequesterStatus.rejected => _Phase.returned,
      RequesterStatus.noResponders => _Phase.noPorter,
      RequesterStatus.completed => _Phase.done,
      RequesterStatus.error => _socket.worker != null ? _Phase.tracking : _Phase.searching,
      RequesterStatus.idle => _Phase.searching,
    };
  }

  void _snack(String text) =>
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text)));

  // ---- actions ----

  Future<void> _pick({required bool delivery}) async {
    final landmarks = _landmarks;
    if (landmarks == null) return;
    final chosen = await Navigator.push<Landmarks>(
      context,
      MaterialPageRoute(
        builder: (_) => Theme(
          data: requesterTheme(),
          child: LandmarkPicker(
            landmarks: landmarks,
            title: delivery ? 'Deliver to' : 'Pick up from',
            delivery: delivery,
          ),
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    setState(() => delivery ? _destination = chosen : _source = chosen);
  }

  void _swap() => setState(() {
        final s = _source;
        _source = _destination;
        _destination = s;
      });

  Future<void> _request() async {
    final s = _source, d = _destination;
    if (s?.sId == null || d?.sId == null) return;
    setState(() => _busy = true);
    PorterSocketManager.initialize();
    final result = await _requester.requestJob(
      sourceId: s!.sId!,
      destinationId: d!.sId!,
      jobType: _jobType,
      via: PorterChannel.http,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    final job = result.job;
    if (!result.success || job == null) {
      _snack(result.message ?? "Couldn't request a porter. Try again.");
      return;
    }
    _socket.watchJob(job.id);
    setState(() => _job = job);
  }

  /// Cancels the current job (failures ignored: it may be over already)
  /// and asks again for the same trip.
  Future<void> _requestAgain() async {
    final old = _job;
    setState(() => _busy = true);
    if (old != null) await _requester.cancelJob(old.id, via: PorterChannel.http).catchError((_) => const PorterJobResult.failure(''));
    if (!mounted) return;
    setState(() => _job = null);
    _socket.reset();
    await _request();
  }

  /// After no responders the job is still `REQUESTED`: ask the server to
  /// search again for the same job instead of making a new one.
  Future<void> _searchAgain() async {
    final job = _job;
    if (job == null) return;
    setState(() => _busy = true);
    final result = await _requester.reRequestJob(job.id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!result.success) {
      _snack(result.message ?? "Couldn't search again. Try again.");
      return;
    }
    _socket.watchJob(job.id);
    setState(() => _job = result.job ?? job);
  }

  /// [force]: go back to the form even if the server refuses (the job is
  /// over anyway, as after no responders).
  Future<void> _cancel({bool force = false}) async {
    final job = _job;
    if (job == null) return;
    setState(() => _busy = true);
    final result = await _requester
        .cancelJob(job.id, via: PorterChannel.http)
        .catchError((Object e) => PorterJobResult.failure('$e'));
    if (!mounted) return;
    setState(() => _busy = false);
    if (!result.success && !force) {
      _snack("Couldn't cancel: ${result.message ?? 'try again'}");
      return;
    }
    _backToForm();
  }

  void _backToForm({bool clearPlaces = false}) {
    _socket.reset();
    setState(() {
      _job = null;
      _busy = false;
      if (clearPlaces) {
        _source = null;
        _destination = null;
      }
    });
  }

  Future<void> _confirmLeave() async {
    final phase = _phase;
    if (_socket.status == RequesterStatus.pickedUp) {
      _snack("It's been picked up, so it can't be canceled now.");
      return;
    }
    if (phase == _Phase.done || phase == _Phase.noPorter) {
      _backToForm(clearPlaces: phase == _Phase.done);
      return;
    }
    final cancel = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel this request?'),
        content: const Text('The porter will no longer come for this job.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep it')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: RequesterColors.red),
            child: const Text('Cancel request'),
          ),
        ],
      ),
    );
    if (cancel == true) await _cancel(force: phase == _Phase.returned);
  }

  // ---- build ----

  @override
  Widget build(BuildContext context) {
    final phase = _phase;
    return Theme(
      data: requesterTheme(),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
        child: PopScope(
          canPop: phase == _Phase.form,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _confirmLeave();
          },
          child: !_signedIn
              ? RequesterSignInView(
                  appId: widget.appId,
                  onSignedIn: () {
                    PorterSocketManager.initialize();
                    if (!mounted) return;
                    setState(() {});
                    if (_landmarks == null) _loadLandmarks();
                  },
                )
              : Scaffold(
                  body: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: KeyedSubtree(key: ValueKey(phase), child: _body(phase)),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _body(_Phase phase) {
    final job = _job;
    final s = _source, d = _destination;
    if (phase == _Phase.form || job == null || s == null || d == null) return _form();
    return switch (phase) {
      _Phase.searching => _searching(s, d, job),
      _Phase.tracking => _TrackingView(
          venueName: widget.venueName,
          source: s,
          destination: d,
          jobType: _jobType,
          socket: _socket,
          busy: _busy,
          onCancel: _confirmLeave,
        ),
      _Phase.noPorter => _noPorter(s, d, job),
      _Phase.returned => _returned(s, d),
      _Phase.done => _done(s, d),
      _Phase.form => _form(),
    };
  }

  Widget _form() {
    final s = _source, d = _destination;
    final same = s != null && d != null && s.sId == d.sId;
    final ready = s != null && d != null && !same && _landmarks != null;
    return _Page(
      onBack: Navigator.canPop(context) ? () => Navigator.maybePop(context) : null,
      trailing: PopupMenuButton<void>(
        tooltip: 'Menu',
        icon: const Icon(Icons.more_vert),
        itemBuilder: (context) => [
          PopupMenuItem(onTap: _signOut, child: const Text('Sign out')),
        ],
      ),
      bottom: PillButton(label: 'Request porter', onPressed: ready ? _request : null, busy: _busy),
      children: [
        const Text('Request a porter', style: headline),
        const SizedBox(height: 4),
        Text(widget.venueName, style: bodyMuted),
        const SizedBox(height: 28),
        const _SectionTitle('What needs moving?'),
        const SizedBox(height: 12),
        _JobTypeGrid(selected: _jobType, onSelected: (t) => setState(() => _jobType = t)),
        const SizedBox(height: 28),
        const _SectionTitle('Where?'),
        const SizedBox(height: 12),
        if (_landmarks == null)
          _loadFailed
              ? _Card(
                  child: Row(
                    children: [
                      const Expanded(child: Text("Couldn't load the venue's places.", style: bodyMuted)),
                      TextButton(onPressed: _loadLandmarks, child: const Text('Retry')),
                    ],
                  ),
                )
              : const _Card(child: Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())))
        else
          _WhereCard(
            source: s,
            destination: d,
            onPickSource: () => _pick(delivery: false),
            onPickDestination: () => _pick(delivery: true),
            onSwap: (s != null || d != null) ? _swap : null,
          ),
        if (same) ...[
          const SizedBox(height: 10),
          const Text(
            'Pick-up and delivery are the same place.',
            style: TextStyle(color: RequesterColors.red, fontSize: 14),
          ),
        ],
      ],
    );
  }

  Widget _searching(Landmarks s, Landmarks d, PorterJob job) => _Page(
        bottom: PillButton(label: 'Cancel request', style: PillStyle.outlined, onPressed: _confirmLeave, busy: _busy),
        children: [
          const SizedBox(height: 24),
          const Center(child: _PulseRings()),
          const SizedBox(height: 28),
          const Center(child: Text('Finding a porter', style: headline)),
          const SizedBox(height: 8),
          const Center(child: Text('Asking available porters.', style: bodyMuted, textAlign: TextAlign.center)),
          const SizedBox(height: 32),
          JobSummaryCard(jobType: _jobType, source: s, destination: d, jobId: job.id),
        ],
      );

  Widget _noPorter(Landmarks s, Landmarks d, PorterJob job) => _Page(
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PillButton(label: 'Search again', onPressed: _searchAgain, busy: _busy),
            const SizedBox(height: 12),
            PillButton(
              label: 'Cancel request',
              style: PillStyle.outlined,
              onPressed: _busy ? null : () => _cancel(force: true),
            ),
          ],
        ),
        children: [
          const SizedBox(height: 24),
          const _StateIcon(icon: Icons.person_search_outlined, color: RequesterColors.muted, tint: RequesterColors.border),
          const SizedBox(height: 24),
          const Text('No porter took this job', style: headline),
          const SizedBox(height: 8),
          const Text('Everyone may be busy. You can search again now, or cancel and ask later.', style: bodyMuted),
          const SizedBox(height: 28),
          JobSummaryCard(jobType: _jobType, source: s, destination: d, jobId: job.id),
        ],
      );

  Widget _returned(Landmarks s, Landmarks d) => _Page(
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PillButton(label: 'Find another porter', onPressed: _requestAgain, busy: _busy),
            const SizedBox(height: 8),
            PillButton(
              label: 'Cancel request',
              style: PillStyle.text,
              color: RequesterColors.red,
              onPressed: _busy ? null : () => _cancel(force: true),
            ),
          ],
        ),
        children: [
          const SizedBox(height: 24),
          const _StateIcon(icon: Icons.undo_rounded, color: RequesterColors.amberDark, tint: RequesterColors.amberTint),
          const SizedBox(height: 24),
          const Text("Your porter couldn't take this job", style: headline),
          const SizedBox(height: 8),
          const Text('Nothing was picked up. Find another porter for the same trip.', style: bodyMuted),
          const SizedBox(height: 28),
          JobSummaryCard(jobType: _jobType, source: s, destination: d, flat: true),
        ],
      );

  Widget _done(Landmarks s, Landmarks d) {
    final porter = _socket.worker?.displayName ?? 'Your porter';
    return _Page(
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PillButton(label: 'New request', onPressed: () => _backToForm(clearPlaces: true)),
          const SizedBox(height: 8),
          PillButton(label: 'Same trip again', style: PillStyle.text, onPressed: _requestAgain, busy: _busy),
        ],
      ),
      children: [
        const SizedBox(height: 24),
        const _StateIcon(icon: Icons.check_rounded, color: Colors.white, tint: RequesterColors.green),
        const SizedBox(height: 24),
        const Text('Delivered', style: headline),
        const SizedBox(height: 8),
        Text('$porter has delivered to ${d.name ?? 'the delivery point'}.', style: bodyMuted),
        const SizedBox(height: 28),
        _Card(
          child: Column(
            children: [
              _InfoRow('What', _jobType.label),
              _InfoRow('From', [s.name ?? 'Pick-up point', if (s.floor != null) floorLabel(s.floor)].join(' · ')),
              _InfoRow('To', [d.name ?? 'Delivery point', if (d.floor != null) floorLabel(d.floor)].join(' · ')),
              _InfoRow('Porter', porter, last: true),
            ],
          ),
        ),
      ],
    );
  }
}

/// The map with the porter, and a sheet with the progress and the porter.
class _TrackingView extends StatefulWidget {
  const _TrackingView({
    required this.venueName,
    required this.source,
    required this.destination,
    required this.jobType,
    required this.socket,
    required this.busy,
    required this.onCancel,
  });

  final String venueName;
  final Landmarks source;
  final Landmarks destination;
  final JobType jobType;
  final RequesterSocketHandler socket;
  final bool busy;
  final VoidCallback onCancel;

  @override
  State<_TrackingView> createState() => _TrackingViewState();
}

class _TrackingViewState extends State<_TrackingView> {
  final _sheetKey = GlobalKey();
  double _sheetHeight = 320;

  void _measure() {
    final h = _sheetKey.currentContext?.size?.height;
    if (h != null && (h - _sheetHeight).abs() > 1 && mounted) setState(() => _sheetHeight = h);
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    final top = MediaQuery.paddingOf(context).top;
    final porter = widget.socket.workerLocation;
    final pickedUp = widget.socket.status == RequesterStatus.pickedUp;
    final hasPosition = porter?.lat != null && porter?.lon != null;
    return Stack(
      children: [
        Positioned.fill(
          child: PorterTrackingMap(
            venueName: widget.venueName,
            source: widget.source,
            destination: widget.destination,
            porter: porter,
            pickedUp: pickedUp,
            padding: EdgeInsets.only(top: top + 64, bottom: _sheetHeight),
          ),
        ),
        Positioned(
          top: top + 12,
          left: 16,
          child: Row(
            children: [
              Material(
                color: RequesterColors.surface,
                shape: const CircleBorder(),
                elevation: 3,
                child: IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.maybePop(context),
                ),
              ),
              const SizedBox(width: 10),
              Material(
                color: RequesterColors.surface,
                elevation: 3,
                borderRadius: BorderRadius.circular(24),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: hasPosition ? RequesterColors.amber : RequesterColors.line,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        hasPosition
                            ? 'Porter is on ${(porter!.floor ?? 0) == 0 ? 'the ground floor' : 'floor ${porter.floor}'}'
                            : "Waiting for the porter's position",
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: RequesterColors.ink),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            key: _sheetKey,
            decoration: const BoxDecoration(
              color: RequesterColors.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 16, offset: Offset(0, -2))],
            ),
            padding: EdgeInsets.fromLTRB(20, 10, 20, 12 + MediaQuery.paddingOf(context).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: RequesterColors.line, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  pickedUp ? 'Picked up' : 'Porter on the way',
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: RequesterColors.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  pickedUp
                      ? 'On the way to ${widget.destination.name ?? 'the delivery point'}'
                      : 'Heading to ${widget.source.name ?? 'the pick-up'}',
                  style: bodyMuted,
                ),
                const SizedBox(height: 16),
                _Progress(pickedUp: pickedUp),
                const SizedBox(height: 16),
                WorkerDetailsCard(
                  worker: widget.socket.worker,
                  caption: 'Your porter',
                  subtitle: '${widget.jobType.label} · to ${widget.destination.name ?? 'delivery'}',
                ),
                if (pickedUp)
                  const SizedBox(height: 8)
                else ...[
                  const SizedBox(height: 4),
                  PillButton(
                    label: 'Cancel request',
                    style: PillStyle.text,
                    color: RequesterColors.red,
                    height: 52,
                    busy: widget.busy,
                    onPressed: widget.onCancel,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Requested ✓ — Porter assigned ✓ — Picked up — Delivered; the next step
/// partly filled in amber.
class _Progress extends StatelessWidget {
  const _Progress({required this.pickedUp});

  final bool pickedUp;

  @override
  Widget build(BuildContext context) {
    Widget step(String label, {required double fill, required bool done}) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: fill,
                  minHeight: 6,
                  backgroundColor: RequesterColors.divider,
                  color: done ? RequesterColors.ink : RequesterColors.amber,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  if (done) const Icon(Icons.check, size: 14, color: RequesterColors.ink),
                  if (done) const SizedBox(width: 3),
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: done ? FontWeight.w600 : FontWeight.w400,
                        color: done ? RequesterColors.ink : RequesterColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
    return Semantics(
      label: pickedUp
          ? 'Requested, porter assigned, picked up, delivery in progress'
          : 'Requested, porter assigned, pick-up in progress',
      excludeSemantics: true,
      child: Row(
        children: [
          step('Requested', fill: 1, done: true),
          const SizedBox(width: 6),
          step('Assigned', fill: 1, done: true),
          const SizedBox(width: 6),
          step('Picked up', fill: pickedUp ? 1 : 0.35, done: pickedUp),
          const SizedBox(width: 6),
          step('Delivered', fill: pickedUp ? 0.35 : 0, done: false),
        ],
      ),
    );
  }
}

/// A scrolling page with the actions pinned to the bottom.
class _Page extends StatelessWidget {
  const _Page({required this.children, required this.bottom, this.onBack, this.trailing});

  final List<Widget> children;
  final Widget bottom;
  final VoidCallback? onBack;

  /// At the top right, e.g. a menu.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(20, onBack == null && trailing == null ? 24 : 4, 20, 24),
              children: [
                if (onBack != null || trailing != null)
                  Row(
                    children: [
                      if (onBack != null)
                        IconButton(
                          tooltip: 'Back',
                          onPressed: onBack,
                          icon: const Icon(Icons.arrow_back),
                          style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
                        ),
                      const Spacer(),
                      ?trailing,
                    ],
                  ),
                ...children,
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 16), child: bottom),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: RequesterColors.ink)),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: RequesterColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: RequesterColors.border),
        ),
        child: child,
      );
}

class _JobTypeGrid extends StatelessWidget {
  const _JobTypeGrid({required this.selected, required this.onSelected});

  final JobType selected;
  final ValueChanged<JobType> onSelected;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      const gap = 10.0;
      final width = (box.maxWidth - gap * 2) / 3;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final type in JobType.values)
            SizedBox(
              width: width,
              child: _JobTypeTile(type: type, selected: type == selected, onTap: () => onSelected(type)),
            ),
        ],
      );
    });
  }
}

class _JobTypeTile extends StatelessWidget {
  const _JobTypeTile({required this.type, required this.selected, required this.onTap});

  final JobType type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : RequesterColors.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? RequesterColors.ink : RequesterColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: selected ? RequesterColors.ink : RequesterColors.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: SizedBox(
            height: 92,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(type.icon, color: fg, size: 28),
                const SizedBox(height: 8),
                Text(type.label, style: TextStyle(color: fg, fontSize: 14, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WhereCard extends StatelessWidget {
  const _WhereCard({
    required this.source,
    required this.destination,
    required this.onPickSource,
    required this.onPickDestination,
    required this.onSwap,
  });

  final Landmarks? source;
  final Landmarks? destination;
  final VoidCallback onPickSource;
  final VoidCallback onPickDestination;
  final VoidCallback? onSwap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: RequesterColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: RequesterColors.border),
      ),
      child: Stack(
        children: [
          Column(
            children: [
              _PlaceRow(caption: 'Pick up from', place: source, delivery: false, onTap: onPickSource),
              const Divider(height: 1, indent: 64, endIndent: 72, color: RequesterColors.divider),
              _PlaceRow(caption: 'Deliver to', place: destination, delivery: true, onTap: onPickDestination),
            ],
          ),
          Positioned(
            right: 12,
            top: 0,
            bottom: 0,
            child: Center(
              child: IconButton(
                tooltip: 'Swap pick-up and delivery',
                onPressed: onSwap,
                icon: const Icon(Icons.swap_vert),
                style: IconButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  backgroundColor: RequesterColors.background,
                  foregroundColor: RequesterColors.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({required this.caption, required this.place, required this.delivery, required this.onTap});

  final String caption;
  final Landmarks? place;
  final bool delivery;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = place;
    final details = p == null ? '' : landmarkDetails(p);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 72, 14),
        child: Row(
          children: [
            PlaceBadge(delivery: delivery),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(caption, style: const TextStyle(fontSize: 12, color: RequesterColors.muted)),
                  const SizedBox(height: 2),
                  Text(
                    p?.name ?? 'Choose a place',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: p == null ? RequesterColors.muted : RequesterColors.ink,
                    ),
                  ),
                  if (details.isNotEmpty)
                    Text(details, style: const TextStyle(fontSize: 13, color: RequesterColors.muted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StateIcon extends StatelessWidget {
  const _StateIcon({required this.icon, required this.color, required this.tint});

  final IconData icon;
  final Color color;
  final Color tint;

  @override
  Widget build(BuildContext context) => Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
        child: Icon(icon, size: 36, color: color),
      );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value, {this.last = false});

  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: last ? null : const Border(bottom: BorderSide(color: RequesterColors.divider)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 72, child: Text(label, style: const TextStyle(fontSize: 14, color: RequesterColors.muted))),
            Expanded(
              child: Text(
                value,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: RequesterColors.ink),
              ),
            ),
          ],
        ),
      );
}

/// Amber rings growing out of a porter icon, while the search runs.
class _PulseRings extends StatefulWidget {
  const _PulseRings();

  @override
  State<_PulseRings> createState() => _PulseRingsState();
}

class _PulseRingsState extends State<_PulseRings> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const size = 180.0;
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Stack(
            alignment: Alignment.center,
            children: [
              for (var i = 0; i < 3; i++)
                Builder(builder: (context) {
                  final t = (_c.value + i / 3) % 1;
                  final d = 72 + (size - 72) * t;
                  return Container(
                    width: d,
                    height: d,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: RequesterColors.amber.withValues(alpha: (1 - t) * 0.8), width: 2),
                    ),
                  );
                }),
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(color: RequesterColors.amber, shape: BoxShape.circle),
                child: const Icon(Icons.directions_walk, size: 36, color: RequesterColors.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
