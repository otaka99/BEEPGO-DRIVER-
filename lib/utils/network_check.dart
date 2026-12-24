import 'package:beepgo_driver/utils/log.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';

class NetworkCheck {
  final Connectivity _connectivity = Connectivity();
  // Platform messages are asynchronous, so we initialize in an async method.
  Future<List<ConnectivityResult>?> initConnectivity() async {
    late List<ConnectivityResult> result;
    // Platform messages may fail, so we use a try/catch PlatformException.
    try {
      result = await _connectivity.checkConnectivity();
    } on PlatformException catch (e) {
      logDebug('Couldn\'t check connectivity status: ${e.toString()}');
      return null;
    }

    return result;
  }

  // A failed platform query is unknown. Keep the original API error.
  static bool isOffline(List<ConnectivityResult>? results) =>
      results != null && !results.any((r) => r != ConnectivityResult.none);
}
