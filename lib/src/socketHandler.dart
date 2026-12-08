
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:data_repository/data_repository.dart';

import '../job_service_requester.dart';

enum RequesterStatus {
  idle,

  /// A worker accepted and is heading for the pick-up.
  tracking,

  /// The worker picked the job up and is taking it to the destination.
  pickedUp,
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

  /// The worker who accepted the job: name, email, mobile as the server
  /// sent them (`assignedTo`). Null until a worker accepts; kept after the
  /// job completes, for the completed panel.
  JobPerson? _worker;
  JobPerson? get worker => _worker;

  Object? _error;
  Object? get error => _error;

  bool get isTracking => _trackingSub != null;

  /// The job being followed; updates for other jobs are ignored. Null
  /// follows every job (the old behaviour).
  String? _jobId;
  String? get jobId => _jobId;

  /// Starts following [jobId] from scratch: no worker, no position, idle.
  void watchJob(String jobId) {
    _stopTracking();
    _jobId = jobId;
    _status = RequesterStatus.idle;
    _worker = null;
    _workerId = null;
    _workerLocation = null;
    _error = null;
    _notify();
  }

  /// Stops following any job and goes back to idle.
  void reset() {
    _stopTracking();
    _jobId = null;
    _status = RequesterStatus.idle;
    _worker = null;
    _workerId = null;
    _workerLocation = null;
    _error = null;
    _notify();
  }

  bool _isOther(String? jobId) => _jobId != null && jobId != null && jobId != _jobId;

  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void initialize() {
    if (_subscriptions.isNotEmpty) return;
    _listenToJobAccepted();
    _listenToJobPickedUp();
    _listenToJobRejected();
    _listenToJobCompleted();
    _listenToNoResponders();
    _listenToJobErrors();
  }

  void _listenToJobAccepted() {
    _subscriptions.add(
      requester.jobAccepted.listen((update) {
        if (_isOther(update.job.id)) return;
        final worker = JobPerson.fromJson(update.job.assignedTo);

        if (worker == null) return;

        final id = worker.id;
        _workerId = id;
        _worker = worker;
        _workerLocation = null;

        _status = RequesterStatus.tracking;
        _notify();

        _trackingSocket(id);
      }),
    );
  }

  void _listenToJobPickedUp() {
    _subscriptions.add(
      requester.jobPickedUp.listen((update) {
        if (_isOther(update.job.id)) return;
        final worker = JobPerson.fromJson(update.job.assignedTo);
        if (worker != null && (_worker == null || worker.displayName != null)) {
          _worker = worker;
          if (_workerId != worker.id) {
            _workerId = worker.id;
            _trackingSocket(worker.id);
          }
        }
        _status = RequesterStatus.pickedUp;
        _notify();
      }),
    );
  }

  void _listenToJobRejected() {
    _subscriptions.add(
      requester.jobRejected.listen((update) {
        if (_isOther(update.job.id)) return;
        _stopTracking();

        _workerLocation = null;
        _worker = null;
        _status = RequesterStatus.rejected;

        _notify();
      }),
    );
  }

  void _listenToJobCompleted() {
    _subscriptions.add(
      requester.jobCompleted.listen((update) {
        if (_isOther(update.job.id)) return;
        _stopTracking();

        _status = RequesterStatus.completed;

        _notify();
      }),
    );
  }

  void _listenToNoResponders() {
    _subscriptions.add(
      requester.noResponders.listen((jobId) {
        if (_isOther(jobId)) return;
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
