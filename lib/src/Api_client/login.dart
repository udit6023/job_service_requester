import 'package:data_repository/data_repository.dart';
import 'package:flutter/cupertino.dart';
import 'package:job_service_requester/src/initialize.dart';


class Login {
  static final auth = DataRepository.instance.auth;


  static Future<void> sigIn(String username,String password)async{
    final result = await auth.signIn(
      username: username,
      password: password,
      appId: 'com.iwayplus.navigation',          // default 'cms'; mode also defaults to 'cms'
      // deviceId: deviceId,    // optional, saved on the user
    );
    print("signinresult:${result}");
    if (result.success) {
      result.user!.userId;   // also result.user!.roles
      await Initialize.porter.socket.connect();
    } else {
      debugPrint(result.message); // "Invalid username or password", "Password Incorrect 3 attempt left", ...
      result.attemptsLeft;       // tries left before a 10-minute lock
      result.lockedForMinutes;   // set while the account is locked
    }
  }




}