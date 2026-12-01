import 'package:data_repository/data_repository.dart';
import 'package:job_service_requester/job_service_requester.dart';

class CreateJob {
  static final requester= Initialize.porter.requester;
  static Future<void> requestJob(String sourceId,String destinationId) async {
    final result = await requester.requestJob(
      sourceId: sourceId,      // GeoJSON feature ids
      destinationId: destinationId,
      jobType: JobType.patient,
    );
    print("requestJob::${result}--${sourceId}--${destinationId}");
    if (result.success) {
      final job = result.job!;
    } else {
      print(result.message);
    }
  }
}