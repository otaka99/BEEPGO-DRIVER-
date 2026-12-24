import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

/// Shared pre-start permission gate used before calling `startTripRedesign()`
/// from both `CurrentTripScreen._handleStartTrip` and `main.dart._startTripFromRing`.
///
/// Ensures location services (GPS) are enabled and foreground location permission
/// is granted (requesting it once if denied). Also requests Android 13+ notification
/// permission non-blockingly. Shows an actionable SnackBar and returns `false`
/// when GPS or location permission is unavailable.
Future<bool> ensureTripStartPermissions(BuildContext context) async {
  final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';

  final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'يرجى تفعيل خدمة الموقع (GPS) أولاً لبدء الرحلة.'
                : 'Please enable Location Services (GPS) first to start the trip.',
            style: const TextStyle(fontFamily: 'Cairo'),
          ),
          backgroundColor: Colors.redAccent,
          action: SnackBarAction(
            label: isArabic ? 'الإعدادات' : 'Settings',
            textColor: Colors.white,
            onPressed: () {
              Geolocator.openLocationSettings();
            },
          ),
        ),
      );
    }
    return false;
  }

  LocationPermission permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }

  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'إذن الموقع مطلوب لبدء الرحلة ومشاركة موقع الحافلة.'
                : 'Location permission is required to start the trip and share live bus location.',
            style: const TextStyle(fontFamily: 'Cairo'),
          ),
          backgroundColor: Colors.redAccent,
          action: SnackBarAction(
            label: isArabic ? 'فتح الإعدادات' : 'Open Settings',
            textColor: Colors.white,
            onPressed: () {
              openAppSettings();
            },
          ),
        ),
      );
    }
    return false;
  }

  // Request Android 13+ notification permission (non-blocking if denied)
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    try {
      final notifStatus = await Permission.notification.status;
      if (!notifStatus.isGranted) {
        await Permission.notification.request();
      }
    } catch (_) {}
  }

  return true;
}

/// Runs the shared permission gate before starting a trip from a ring/notification.
///
/// If [alreadyStarted] is `false` and the permission gate fails, calls [onOpenTrip]
/// with `initialNavigationActive: false` and does NOT invoke [onStartTrip].
/// Otherwise invokes [onStartTrip] (when not already started) and opens the trip
/// with `initialNavigationActive: true`.
Future<bool> executeStartTripFromRing({
  required BuildContext context,
  required bool alreadyStarted,
  required Future<void> Function() onStartTrip,
  required void Function({required bool initialNavigationActive}) onOpenTrip,
}) async {
  if (!alreadyStarted) {
    final bool permissionsReady = await ensureTripStartPermissions(context);
    if (!permissionsReady) {
      if (context.mounted) {
        onOpenTrip(initialNavigationActive: false);
      }
      return false;
    }
    await onStartTrip();
  }
  if (context.mounted) {
    onOpenTrip(initialNavigationActive: true);
  }
  return true;
}
