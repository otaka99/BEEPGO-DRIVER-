import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class TimeUtils {
  static bool _initialized = false;
  static tz.Location? _cairoLocation;

  static void init() {
    if (!_initialized) {
      tz.initializeTimeZones();
      _cairoLocation = tz.getLocation('Africa/Cairo');
      _initialized = true;
    }
  }

  static tz.Location get egyptLocation {
    init();
    return _cairoLocation ?? tz.getLocation('Africa/Cairo');
  }

  /// Returns current date and time in Africa/Cairo timezone regardless of device settings.
  static tz.TZDateTime egyptNow() {
    init();
    return tz.TZDateTime.now(egyptLocation);
  }

  /// Centralized parser for Backend timestamps into Africa/Cairo TZDateTime.
  /// Handles:
  /// 1. ISO strings with offset -> parsed & converted to Cairo TZDateTime.
  /// 2. UTC strings ending with 'Z' -> parsed as UTC & converted to Cairo TZDateTime.
  /// 3. Legacy strings without offset (e.g. "2026-08-10 16:00:00") -> interpreted as Africa/Cairo directly.
  static tz.TZDateTime? parseBackendEgyptTime(dynamic input) {
    if (input == null) return null;
    init();

    if (input is DateTime) {
      return tz.TZDateTime.from(input, egyptLocation);
    }

    final str = input.toString().trim();
    if (str.isEmpty) return null;

    try {
      // Check if ISO with offset or UTC 'Z'
      if (str.contains('T') || str.endsWith('Z') || RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(str)) {
        final dt = DateTime.parse(str);
        return tz.TZDateTime.from(dt, egyptLocation);
      }

      // Legacy string without offset: extract components and construct as Africa/Cairo time
      int year = egyptNow().year;
      int month = egyptNow().month;
      int day = egyptNow().day;
      int hour = 0;
      int minute = 0;
      int second = 0;

      final dateRegExp = RegExp(r'(\d{4})[-/](\d{1,2})[-/](\d{1,2})');
      final dateMatch = dateRegExp.firstMatch(str);
      if (dateMatch != null) {
        year = int.parse(dateMatch.group(1)!);
        month = int.parse(dateMatch.group(2)!);
        day = int.parse(dateMatch.group(3)!);
      }

      final timeRegExp = RegExp(r'(\d{1,2}):(\d{2})(?::(\d{2}))?');
      final timeMatch = timeRegExp.firstMatch(str);
      if (timeMatch != null) {
        hour = int.parse(timeMatch.group(1)!);
        minute = int.parse(timeMatch.group(2)!);
        if (timeMatch.group(3) != null) {
          second = int.parse(timeMatch.group(3)!);
        }
      }

      return tz.TZDateTime(egyptLocation, year, month, day, hour, minute, second);
    } catch (_) {
      return null;
    }
  }
}
