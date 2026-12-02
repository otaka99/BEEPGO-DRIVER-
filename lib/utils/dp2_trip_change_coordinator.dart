/// DP-2 §6.2: Single-shot coordinator for exiting active navigation safely
/// when the backend cancels or unassigns an active trip.
///
/// Guarantees:
/// - Executes at most ONCE even if push + sync + location error fire simultaneously.
/// - Stops guidance, stops background tracking, clears manifest, cancels timers,
///   clears pending skip UI, shows ONE blocking dialog, and exits navigation.
/// - NEVER calls `endTripRedesign` or any settlement path.
class Dp2TripCancellationExitCoordinator {
  bool _handled = false;

  bool get hasHandled => _handled;

  static const Set<String> tripChangePushTypes = {
    'trip_cancelled',
    'trip_rescheduled',
    'trip_withdrawn',
    'trip_unassigned',
  };

  static const Set<String> terminatingPushTypes = {
    'trip_cancelled',
    'trip_withdrawn',
    'trip_unassigned',
  };

  static bool isTripChangePush(String? type) {
    return type != null && tripChangePushTypes.contains(type);
  }

  static bool isTerminatingPush(String? type) {
    return type != null && terminatingPushTypes.contains(type);
  }

  static String formatDialogMessage({String? cause, String? reasonText}) {
    final trimmedReason = (reasonText ?? '').trim();
    if (trimmedReason.isNotEmpty) {
      return 'تم إلغاء الرحلة: $trimmedReason';
    }
    switch (cause) {
      case 'no_driver_assigned':
        return 'تم إلغاء الرحلة تلقائياً لعدم تعيين كابتن.';
      case 'driver_no_start':
        return 'تم إلغاء الرحلة تلقائياً لعدم بدء التحرك في الموعد المحدد.';
      case 'late_start_rejected':
        return 'تم إلغاء الرحلة تلقائياً بعد رفض طلب البدء المتأخر.';
      case 'unassigned':
      case 'reassigned':
        return 'تم إلغاء الرحلة: لم تعد هذه الرحلة مسندة إليك.';
      case 'parent_paused':
      case 'parent_trashed':
      case 'date_suspended':
        return 'تم إلغاء الرحلة: تم سحب الرحلة من جدول التشغيل.';
      default:
        return 'تم إلغاء الرحلة من قبل النظام أو إدارة العمليات.';
    }
  }

  Future<bool> handleOnce({
    required Future<void> Function() stopGuidance,
    required Future<void> Function() stopBackgroundTracking,
    required void Function() clearManifest,
    required void Function() cancelTimersAndPendingSkip,
    required Future<void> Function(String dialogMessage) showBlockingDialog,
    required void Function() exitNavigation,
    String? cause,
    String? reasonText,
  }) async {
    if (_handled) {
      return false;
    }
    _handled = true;

    try {
      await stopGuidance();
    } catch (_) {}

    try {
      await stopBackgroundTracking();
    } catch (_) {}

    try {
      clearManifest();
    } catch (_) {}

    try {
      cancelTimersAndPendingSkip();
    } catch (_) {}

    final msg = formatDialogMessage(cause: cause, reasonText: reasonText);
    try {
      await showBlockingDialog(msg);
    } catch (_) {}

    exitNavigation();
    return true;
  }
}
