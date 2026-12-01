import 'package:data_repository/data_repository.dart';
import 'package:hive/hive.dart';
import 'package:hive_flutter/hive_flutter.dart';

class Initialize {
  static final porter = DataRepository.instance.porter;

  final requester = porter.requester;

  static Future<void> loadDataRepository()async{
    await Hive.initFlutter();
    await DataRepository.init(const DataConfig(
      baseUrl: 'https://maps.iwayplus.in',
      apiKey: '98f13750-c905-11f0-b802-d78f56bdcf4f',
    ));
  }

  static Future<void> initializeSocket(String userId) async {
    final ok = await porter.socket.connect();
    if (ok) print(porter.socket.state.message);

    await porter.socket.connect(
      auth: PorterSocketAuth.apiKey, // use the API key instead of the token
      userId: userId,          // needed with apiKey: it can't be read from a key
      url: 'https://maps.iwayplus.in',   // defaults to DataConfig.baseUrl
      );
    }

}