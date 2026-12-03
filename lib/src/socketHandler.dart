
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:data_repository/data_repository.dart';

import '../job_service_requester.dart';

enum RequesterStatus {
  idle,
  tracking,
  rejected,
  completed,
  noResponders,
  error,
}

class RequesterSocketHandler extends ChangeNotifier {
  final PorterRequesterRepository requester;
  RequesterSocketHandler(this.requester);

  final List<StreamSubscription> _subscriptions = [];

  StreamSubscription<TrackingUpdate>? _trackingSub;

  RequesterStatus _status = RequesterStatus.idle;
  RequesterStatus get status => _status;

  TrackingUpdate? _workerLocation;
  TrackingUpdate? get workerLocation => _workerLocation;

  String? _workerId;
  String? get workerId => _workerId;

  Object? _error;
  Object? get error => _error;

  bool get isTracking => _trackingSub != null;

  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void initialize() {
    if (_subscriptions.isNotEmpty) return;
    _listenToJobAccepted();
    _listenToJobRejected();
    _listenToJobCompleted();
    _listenToNoResponders();
    _listenToJobErrors();
  }

  void _listenToJobAccepted() {
    _subscriptions.add(
      requester.jobAccepted.listen((update) {
        final id = update.job.assignedTo;

        if (id == null) return;

        _workerId = id;
        _workerLocation = null;

        _status = RequesterStatus.tracking;
        _notify();

        _trackingSocket(id);
      }),
    );
  }

  void _listenToJobRejected() {
    _subscriptions.add(
      requester.jobRejected.listen((update) {
        _stopTracking();

        _workerLocation = null;
        _status = RequesterStatus.rejected;

        _notify();
      }),
    );
  }

  void _listenToJobCompleted() {
    _subscriptions.add(
      requester.jobCompleted.listen((update) {
        _stopTracking();

        _status = RequesterStatus.completed;

        _notify();
      }),
    );
  }

  void _listenToNoResponders() {
    _subscriptions.add(
      requester.noResponders.listen((jobId) {
        _stopTracking();

        _status = RequesterStatus.noResponders;
        _notify();
      }),
    );
  }

  void _listenToJobErrors() {
    _subscriptions.add(
      requester.jobErrors.listen((socketError) {
        _error = socketError;

        _status = RequesterStatus.error;
        _notify();
      }),
    );
  }

  void _trackingSocket(String workerId) {
    _stopTracking();

    _trackingSub = requester.workerLocation(workerId).listen(
          (location) {
        _workerLocation = location;
        _notify();
      },
      onError: (e) {
        _error = e;
        _status = RequesterStatus.error;
        _notify();
      },
    );
  }

  void _stopTracking() {
    _trackingSub?.cancel();
    _trackingSub = null;
  }

  @override
  void dispose() {
    _disposed = true;

    for (final subscription in _subscriptions) {
      subscription.cancel();
    }

    _subscriptions.clear();
    _stopTracking();

    super.dispose();
  }
}

class PorterSocketManager {
  static final RequesterSocketHandler requesterHandler =
  RequesterSocketHandler(Initialize.porter.requester);

  static bool _initialized = false;

  static void initialize() {
    if (_initialized) return;

    requesterHandler.initialize();
    _initialized = true;
  }
}
