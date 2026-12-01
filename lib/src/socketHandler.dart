import 'dart:async';

import 'package:data_repository/data_repository.dart';

class RequesterSocketHandler {
  final PorterRequesterRepository requester;
  RequesterSocketHandler(this.requester);

  final List<StreamSubscription> _subscriptions = [];

  void initialize() {
    _listenToJobAccepted();
    _listenToJobRejected();
    _listenToJobCompleted();
    _listenToNoResponders();
    _listenToJobErrors();
  }

  void _listenToJobAccepted() {
    _subscriptions.add(
      requester.jobAccepted.listen((update) {
        final workerId = update.job.assignedTo!;

        // Start tracking worker
      }),
    );
  }

  void _listenToJobRejected() {
    _subscriptions.add(
      requester.jobRejected.listen((update) {
        // Job is requested again.
      }),
    );
  }

  void _listenToJobCompleted() {
    _subscriptions.add(
      requester.jobCompleted.listen((update) {
        // Handle completion
      }),
    );
  }

  void _listenToNoResponders() {
    _subscriptions.add(
      requester.noResponders.listen((jobId) {
        // Handle no available workers
      }),
    );
  }

  void _listenToJobErrors() {
    _subscriptions.add(
      requester.jobErrors.listen((error) {
        // Handle socket errors
      }),
    );
  }

  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }

    _subscriptions.clear();
  }
}