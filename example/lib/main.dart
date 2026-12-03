import 'package:flutter/material.dart';
import 'package:job_service_requester/job_service_requester.dart';

import 'main_screen.dart';


void main() async{
  await Initialize.loadDataRepository();
  runApp(const MyApp());
}


class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Demo',
      theme: ThemeData(
        // This is the theme of your application.
        //
        // TRY THIS: Try running your application with "flutter run". You'll see
        // the application has a purple toolbar. Then, without quitting the app,
        // try changing the seedColor in the colorScheme below to Colors.green
        // and then invoke "hot reload" (save your changes or press the "hot
        // reload" button in a Flutter-supported IDE, or press "r" if you used
        // the command line to start the app).
        //
        // Notice that the counter didn't reset back to zero; the application
        // state is not lost during the reload. To reset the state, use hot
        // restart instead.
        //
        // This works for code too, not just values: Most code changes can be
        // tested with just a hot reload.
        colorScheme: .fromSeed(seedColor: Colors.deepPurple),
      ),
      home: const MyHomePage(title: 'Flutter Demo Home Page'),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  // This widget is the home page of your application. It is stateful, meaning
  // that it has a State object (defined below) that contains fields that affect
  // how it looks.

  // This class is the configuration for the state. It holds the values (in this
  // case the title) provided by the parent (in this case the App widget) and
  // used by the build method of the State. Fields in a Widget subclass are
  // always marked "final".

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  int _counter = 0;


  bool _isLoading = false;
  List<Landmarks> landmarkList = [];
  Future<void>loadServices()async{
    setState(() {
      _isLoading = true;
    });
    await Login.sigIn("mishorpatra1608@gmail.com","Mishor@123");
   final response = await GlobalGeoJSONVenueAPI().getGeoJSONData("DEPwd");
   if(response!=null){
     landmarkList = GlobalGeoJSONVenueAPI().catalyticConverter(response);
   }

    setState(() {
      _isLoading = false;
    });
   try {
     Navigator.push(context, MaterialPageRoute<void>(
       builder: (BuildContext context) =>
           RequestJobScreen(landmarkList: landmarkList,
             onRequestJob: (Landmarks source, Landmarks destination) {
               return CreateJob.requestJob(
                   source!.sId!, destination!.sId!, "DEPwd", context);
             },),
     ));
   }catch(e){
     print("error in navigating to RequestJobScreen--${e}");
   }
   return;
  }

  @override
  void initState() {
    // TODO: implement initState
    loadServices();
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    // This method is rerun every time setState is called, for instance as done
    // by the _incrementCounter method above.
    // The Flutter framework has been optimized to make rerunning build methods
    // fast, so that you can just rebuild anything that needs updating rather
    // than having to individually change instances of widgets.
    return Scaffold(
      body:(_isLoading)?Center(child: CircularProgressIndicator(),):Center(
        child: Container(),
      ),
    );
  }
}
