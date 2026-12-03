import 'package:flutter/material.dart';
import 'package:google_navigation_flutter/google_navigation_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum DriverAudioMode {
  allAudio,
  alertsOnly,
  silent,
}

extension DriverAudioModeX on DriverAudioMode {
  String get storageValue {
    switch (this) {
      case DriverAudioMode.allAudio:
        return 'all_audio';
      case DriverAudioMode.alertsOnly:
        return 'alerts_only';
      case DriverAudioMode.silent:
        return 'silent';
    }
  }

  String get labelAr {
    switch (this) {
      case DriverAudioMode.allAudio:
        return 'كل الأصوات';
      case DriverAudioMode.alertsOnly:
        return 'تنبيهات فقط';
      case DriverAudioMode.silent:
        return 'صامت';
    }
  }

  IconData get icon {
    switch (this) {
      case DriverAudioMode.allAudio:
        return Icons.volume_up;
      case DriverAudioMode.alertsOnly:
        return Icons.notifications_active_outlined;
      case DriverAudioMode.silent:
        return Icons.volume_off;
    }
  }

  bool get navigationVoiceEnabled => this == DriverAudioMode.allAudio;

  bool get alertsEnabled => this != DriverAudioMode.silent;

  NavigationAudioGuidanceType get sdkGuidanceType {
    switch (this) {
      case DriverAudioMode.allAudio:
        return NavigationAudioGuidanceType.alertsAndGuidance;
      case DriverAudioMode.alertsOnly:
        return NavigationAudioGuidanceType.alertsOnly;
      case DriverAudioMode.silent:
        return NavigationAudioGuidanceType.silent;
    }
  }

  bool allowsAlertSound({bool isMandatory = false}) =>
      isMandatory || alertsEnabled;

  DriverAudioMode get nextMode {
    switch (this) {
      case DriverAudioMode.allAudio:
        return DriverAudioMode.alertsOnly;
      case DriverAudioMode.alertsOnly:
        return DriverAudioMode.silent;
      case DriverAudioMode.silent:
        return DriverAudioMode.allAudio;
    }
  }

  static DriverAudioMode fromStorage(String? raw) {
    switch (raw) {
      case 'alerts_only':
        return DriverAudioMode.alertsOnly;
      case 'silent':
        return DriverAudioMode.silent;
      case 'all_audio':
      default:
        return DriverAudioMode.allAudio;
    }
  }
}

typedef AudioGuidanceSetter = Future<void> Function(
  NavigationAudioGuidanceSettings settings,
);

class NavigationAudioController {
  static const String prefsKey = 'driver_navigation_audio_mode';

  static final NavigationAudioController instance = NavigationAudioController();

  final SharedPreferences? _injectedPrefs;
  final AudioGuidanceSetter _guidanceSetter;

  final ValueNotifier<DriverAudioMode> modeNotifier =
      ValueNotifier<DriverAudioMode>(DriverAudioMode.allAudio);

  bool _isNavSessionInitialized = false;

  NavigationAudioController({
    SharedPreferences? prefs,
    AudioGuidanceSetter? guidanceSetter,
  })  : _injectedPrefs = prefs,
        _guidanceSetter =
            guidanceSetter ?? GoogleMapsNavigator.setAudioGuidance;

  DriverAudioMode get currentMode => modeNotifier.value;

  bool get isNavSessionInitialized => _isNavSessionInitialized;

  static NavigationAudioGuidanceSettings buildSdkSettingsForMode(
    DriverAudioMode mode,
  ) {
    return NavigationAudioGuidanceSettings(
      isBluetoothAudioEnabled: mode != DriverAudioMode.silent,
      isVibrationEnabled: true,
      guidanceType: mode.sdkGuidanceType,
    );
  }

  static bool isSupportNotificationType(String? type) {
    final normalized = (type ?? '').trim().toLowerCase();
    return normalized == 'driver_ticket' ||
        normalized == 'support_ticket' ||
        normalized == 'ticket_reply';
  }

  static bool isMandatoryNotificationType(String? type) {
    final normalized = (type ?? '').trim().toLowerCase();
    return normalized == 'trip_start_mandatory' ||
        normalized == 'mandatory_trip_start' ||
        normalized == 'emergency' ||
        normalized == 'driver_emergency_end';
  }

  bool allowsAlertSound({bool isMandatory = false}) {
    return currentMode.allowsAlertSound(isMandatory: isMandatory);
  }

  /// Navigation audio mode applies ONLY to navigation & non-mandatory
  /// operational alerts. Support ticket/chat notifications remain decoupled
  /// and always stay audible across all navigation audio modes.
  bool allowsForegroundNotificationSound({String? notificationType}) {
    if (isSupportNotificationType(notificationType)) {
      return true;
    }
    return allowsAlertSound(
      isMandatory: isMandatoryNotificationType(notificationType),
    );
  }

  Future<DriverAudioMode> load() async {
    try {
      final prefs = _injectedPrefs ?? await SharedPreferences.getInstance();
      final loaded = DriverAudioModeX.fromStorage(prefs.getString(prefsKey));
      if (modeNotifier.value != loaded) {
        modeNotifier.value = loaded;
      }
      return loaded;
    } catch (_) {
      return modeNotifier.value;
    }
  }

  Future<void> setMode(DriverAudioMode mode) async {
    modeNotifier.value = mode;
    try {
      final prefs = _injectedPrefs ?? await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, mode.storageValue);
    } catch (_) {}
    if (_isNavSessionInitialized) {
      await applyToNavigationSession(isNavSessionInitialized: true);
    }
  }

  Future<DriverAudioMode> cycleMode() async {
    final next = currentMode.nextMode;
    await setMode(next);
    return next;
  }

  Future<void> applyToNavigationSession({
    required bool isNavSessionInitialized,
  }) async {
    _isNavSessionInitialized = isNavSessionInitialized;
    if (!isNavSessionInitialized) return;
    try {
      await _guidanceSetter(buildSdkSettingsForMode(currentMode));
    } catch (_) {}
  }

  void markSessionInactive() {
    _isNavSessionInitialized = false;
  }
}
