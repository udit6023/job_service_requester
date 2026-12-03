import 'package:data_repository/data_repository.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:job_service_requester/job_service_requester.dart';

import '../widgets/mapScreen.dart';

class CreateJob {
  static final requester= Initialize.porter.requester;
  static Future<void> requestJob(String sourceId,String destinationId,String venueName,BuildContext context) async {
    PorterSocketManager.initialize();
    final result = await requester.requestJob(
      sourceId: sourceId,      // GeoJSON feature ids
      destinationId: destinationId,
      jobType: JobType.patient,
      via: PorterChannel.http
    );
    print("requestJob::${result}--${sourceId}--${destinationId}");
    if (result.success) {
      final job = result.job!;
      Navigator.push(context,MaterialPageRoute<void>(
        builder: (BuildContext context) => RequesterTrackingScreen(socketHandler: PorterSocketManager.requesterHandler, venueName: venueName,),
      ),);
    } else {
      print(result.message);
    }
  }
}