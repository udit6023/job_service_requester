import 'package:flutter/material.dart';
import 'package:job_service_requester/job_service_requester.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Initialize.loadDataRepository();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Porter requester',
      theme: requesterTheme(),
      // Shows the sign-in until the requester signs in; a sign-in from an
      // earlier run is kept.
      home: const PorterRequestScreen(venueName: 'DEPwd'),
    );
  }
}
