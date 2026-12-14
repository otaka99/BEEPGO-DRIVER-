
import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'package:intl/intl.dart';
import 'package:beepgo_driver/model/trip.dart';
import 'package:beepgo_driver/utils/time_utils.dart';


class Tools {

  static double getScreenHeight(BuildContext context) {
    return MediaQuery
        .of(context)
        .size
        .height;
  }



  static double calculateDistance(lat1, lon1, lat2, lon2){
    var p = 0.017453292519943295;
    var c = cos;
    var a = 0.5 - c((lat2 - lat1) * p)/2 +
        c(lat1 * p) * c(lat2 * p) *
            (1 - c((lon2 - lon1) * p))/2;
    return 12742 * asin(sqrt(a));
  }

  
  static String formatDouble(double? n, {int fractionDigits=1}) {
    if(n == null) return "";
    return n.toStringAsFixed(n.truncateToDouble() == n ? 0 : fractionDigits);
  }

  static DateTime? safeParseTripDateTime(String? dateStr, String? timeStr) {
    if ((dateStr == null || dateStr.trim().isEmpty) && (timeStr == null || timeStr.trim().isEmpty)) {
      return null;
    }
    String combined = "";
    if (dateStr != null && dateStr.trim().isNotEmpty) {
      combined = dateStr.trim();
    }
    if (timeStr != null && timeStr.trim().isNotEmpty) {
      if (combined.isNotEmpty && !combined.contains(timeStr.trim())) {
        combined = "$combined ${timeStr.trim()}";
      } else if (combined.isEmpty) {
        combined = timeStr.trim();
      }
    }
    return TimeUtils.parseBackendEgyptTime(combined);
  }

  static String formatTripTime(String? dateStr, String? timeStr) {
    final parsed = safeParseTripDateTime(dateStr, timeStr);
    if (parsed == null) {
      if (timeStr != null && timeStr.isNotEmpty) return timeStr;
      return "--";
    }
    try {
      return DateFormat('hh:mm a', 'ar').format(parsed);
    } catch (_) {
      return DateFormat('hh:mm a').format(parsed);
    }
  }

  static String formatTime(String? s) {
    if (s == null || s.isEmpty) return "";
    final parsed = safeParseTripDateTime(null, s);
    if (parsed == null) {
      return s;
    }
    try {
      return DateFormat('hh:mm a', 'ar').format(parsed);
    } catch (_) {
      return DateFormat('hh:mm a').format(parsed);
    }
  }

  static String formatDurationArabic(int totalMinutes) {
    if (totalMinutes < 1) {
      return "أقل من دقيقة";
    }
    if (totalMinutes < 60) {
      return "$totalMinutes دقيقة";
    }
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;

    String hourStr;
    if (hours == 1) {
      hourStr = "ساعة";
    } else if (hours == 2) {
      hourStr = "ساعتان";
    } else if (hours >= 3 && hours <= 10) {
      hourStr = "$hours ساعات";
    } else {
      hourStr = "$hours ساعة";
    }

    if (minutes == 0) {
      return hourStr;
    }
    return "$hourStr و$minutes دقيقة";
  }

  static String formatDurationLocalized(int totalMinutes, bool isArabic) {
    if (!isArabic) {
      if (totalMinutes < 60) return "$totalMinutes min";
      final hours = totalMinutes ~/ 60;
      final mins = totalMinutes % 60;
      if (mins == 0) return "${hours}h";
      return "${hours}h ${mins}m";
    }
    return formatDurationArabic(totalMinutes);
  }

  static DateTime? getTripLocalDate(Trip trip) {
    if (trip.plannedDate == null) return null;
    final dateRegExp = RegExp(r'^(\d{4})[-/](\d{1,2})[-/](\d{1,2})');
    final match = dateRegExp.firstMatch(trip.plannedDate!.trim());
    if (match != null) {
      final year = int.parse(match.group(1)!);
      final month = int.parse(match.group(2)!);
      final day = int.parse(match.group(3)!);
      return DateTime(year, month, day);
    }
    final parsed = safeParseTripDateTime(trip.plannedDate, null);
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  static DateTime? getTripLocalDateTime(Trip trip) {
    if (trip.plannedDate == null) return null;
    final firstStop = (trip.plannedTripDetail != null && trip.plannedTripDetail!.isNotEmpty)
        ? trip.plannedTripDetail!.first
        : null;
    return safeParseTripDateTime(trip.plannedDate, firstStop?.plannedTimeStamp);
  }

  static bool isSameLocalDate(DateTime? d1, DateTime? d2) {
    if (d1 == null || d2 == null) return false;
    return d1.year == d2.year && d1.month == d2.month && d1.day == d2.day;
  }

}
