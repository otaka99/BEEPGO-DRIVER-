import 'package:flutter/foundation.dart';

void logDebug(Object? msg) {
  if (kDebugMode) {
    // ignore: avoid_print
    print(msg);
  }
}
