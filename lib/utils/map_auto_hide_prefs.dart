import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How long the map screen waits without a touch before hiding its panels
/// (0 = never hide). Shared by the navigation screen and the More > settings row.
class MapAutoHidePrefs {
  MapAutoHidePrefs._();

  static const String _key = 'map_auto_hide_seconds';
  static const int defaultSeconds = 5;
  static const List<int> options = [0, 5, 10, 20];

  /// Current value, updated immediately when the setting changes.
  static final ValueNotifier<int> seconds = ValueNotifier<int>(defaultSeconds);

  static Future<int> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final v = prefs.getInt(_key);
      seconds.value = (v != null && options.contains(v)) ? v : defaultSeconds;
    } catch (_) {
      seconds.value = defaultSeconds;
    }
    return seconds.value;
  }

  static Future<void> save(int value) async {
    if (!options.contains(value)) return;
    seconds.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_key, value);
    } catch (_) {}
  }

  static String labelAr(int value) {
    switch (value) {
      case 0:
        return 'لا تخفِ الأزرار';
      case 5:
        return 'بعد 5 ثوانٍ';
      case 10:
        return 'بعد 10 ثوانٍ';
      default:
        return 'بعد $value ثانية';
    }
  }
}
