import 'package:beepgo_driver/model/trip.dart';
import 'package:beepgo_driver/model/trip_lifecycle.dart';
import 'package:beepgo_driver/utils/tools.dart';

enum ResolvedStartButtonKind {
  navigation,
  startMoving,
  lateStartRequest,
  lateStartPending,
  lateStartExpired,
  disabledBeforeWindow,
}

class ResolvedStartButtonState {
  final ResolvedStartButtonKind kind;
  final bool enabled;
  final String label;
  final String subtitle;
  final int movementWindowMinutes;
  final bool isRejectedRetry;

  const ResolvedStartButtonState({
    required this.kind,
    required this.enabled,
    required this.label,
    this.subtitle = '',
    this.movementWindowMinutes = 30,
    this.isRejectedRetry = false,
  });
}

/// DP-2 §6.4: Pure resolver for start / late-start button states using server lifecycle
/// deadline timestamps when present, falling back to 30-minute window ONLY on old backends.
class TripStartButtonResolver {
  static DateTime? _parseServerDateTime(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final normalized = raw.trim().replaceFirst(' ', 'T');
    return DateTime.tryParse(normalized);
  }

  static ResolvedStartButtonState resolve({
    required Trip trip,
    required DateTime now,
    String? tripStatus,
    bool isArabic = true,
  }) {
    final isMovementStarted = trip.movementStartedAt != null ||
        trip.startedAt != null ||
        tripStatus == 'moving_to_stop';

    if (isMovementStarted) {
      return ResolvedStartButtonState(
        kind: ResolvedStartButtonKind.navigation,
        enabled: true,
        label: isArabic ? 'بدء الرحلة' : 'Start Trip',
      );
    }

    final TripLifecycle? lifecycle = trip.lifecycle;
    final int m = lifecycle?.movementWindowMinutes ?? 30;

    if (lifecycle != null && lifecycle.hasServerDeadlineFields) {
      final movementOpensAt = _parseServerDateTime(lifecycle.movementOpensAt);
      final lateOpensAt = _parseServerDateTime(lifecycle.lateStartRequestOpensAt);
      final lateClosesAt = _parseServerDateTime(lifecycle.lateStartRequestClosesAt);
      final lateStatus = lifecycle.lateStartRequestStatus;
      final isApproved = lateStatus == 'approved' || lifecycle.lateStartApproved;

      if (movementOpensAt != null && now.isBefore(movementOpensAt)) {
        final diff = movementOpensAt.difference(now);
        final minsLeft = diff.inMinutes > 0 ? diff.inMinutes : 1;
        final countdownFormatted = Tools.formatDurationArabic(minsLeft);
        return ResolvedStartButtonState(
          kind: ResolvedStartButtonKind.disabledBeforeWindow,
          enabled: false,
          label: isArabic
              ? 'متاح قبل الرحلة بـ $m دقيقة'
              : 'Available ${m}m before trip',
          subtitle: countdownFormatted,
          movementWindowMinutes: m,
        );
      }

      if (lateOpensAt != null && now.isBefore(lateOpensAt)) {
        return ResolvedStartButtonState(
          kind: ResolvedStartButtonKind.startMoving,
          enabled: true,
          label: isArabic ? 'بدء التحرك' : 'Start Moving',
          subtitle: isArabic ? 'جاهز الآن' : 'Ready now',
          movementWindowMinutes: m,
        );
      }

      // Past T + 1 min (late-start window)
      if (isApproved) {
        return ResolvedStartButtonState(
          kind: ResolvedStartButtonKind.startMoving,
          enabled: true,
          label: isArabic ? 'بدء التحرك' : 'Start Moving',
          subtitle: isArabic ? 'تمت الموافقة' : 'Approved',
          movementWindowMinutes: m,
        );
      }

      if (lateStatus == 'pending') {
        return ResolvedStartButtonState(
          kind: ResolvedStartButtonKind.lateStartPending,
          enabled: false,
          label: isArabic ? 'طلب بدء متأخر (قيد المراجعة)' : 'Late Start Request (Pending)',
          subtitle: isArabic ? 'قيد المراجعة' : 'Pending',
          movementWindowMinutes: m,
        );
      }

      if (lateClosesAt != null && !now.isBefore(lateClosesAt)) {
        return ResolvedStartButtonState(
          kind: ResolvedStartButtonKind.lateStartExpired,
          enabled: false,
          label: isArabic ? 'انتهت مهلة طلب البدء المتأخر' : 'Late start request window closed',
          subtitle: isArabic ? 'انتهت المهلة' : 'Expired',
          movementWindowMinutes: m,
        );
      }

      if (lateStatus == 'rejected') {
        return ResolvedStartButtonState(
          kind: ResolvedStartButtonKind.lateStartRequest,
          enabled: true,
          label: isArabic ? 'تم الرفض - إعادة طلب بدء متأخر' : 'Rejected - Retry Late Start',
          subtitle: isArabic ? 'مرفوض' : 'Rejected',
          movementWindowMinutes: m,
          isRejectedRetry: true,
        );
      }

      return ResolvedStartButtonState(
        kind: ResolvedStartButtonKind.lateStartRequest,
        enabled: true,
        label: isArabic ? 'طلب بدء متأخر' : 'Request Late Start',
        subtitle: isArabic ? 'الوقت مضى' : 'Past due',
        movementWindowMinutes: m,
      );
    }

    // Legacy backend fallback (server deadline keys absent): preserve existing 30-min logic
    if (lifecycle != null) {
      if (lifecycle.requiresLateStartApproval) {
        final lateStatus = lifecycle.lateStartRequestStatus;
        if (lateStatus == 'approved' || lifecycle.lateStartApproved) {
          return ResolvedStartButtonState(
            kind: ResolvedStartButtonKind.startMoving,
            enabled: true,
            label: isArabic ? 'بدء التحرك' : 'Start Moving',
            subtitle: isArabic ? 'تمت الموافقة' : 'Approved',
            movementWindowMinutes: 30,
          );
        }
        if (lateStatus == 'pending') {
          return ResolvedStartButtonState(
            kind: ResolvedStartButtonKind.lateStartPending,
            enabled: false,
            label: isArabic ? 'طلب بدء متأخر (قيد المراجعة)' : 'Late Start Request (Pending)',
            subtitle: isArabic ? 'قيد المراجعة' : 'Pending',
            movementWindowMinutes: 30,
          );
        }
        return ResolvedStartButtonState(
          kind: ResolvedStartButtonKind.lateStartRequest,
          enabled: true,
          label: lateStatus == 'rejected'
              ? (isArabic ? 'تم الرفض - إعادة طلب بدء متأخر' : 'Rejected - Retry Late Start')
              : (isArabic ? 'طلب بدء متأخر' : 'Request Late Start'),
          subtitle: lateStatus == 'rejected' ? 'مرفوض' : 'الوقت مضى',
          movementWindowMinutes: 30,
          isRejectedRetry: lateStatus == 'rejected',
        );
      }

      if (lifecycle.canStartNow) {
        return ResolvedStartButtonState(
          kind: ResolvedStartButtonKind.startMoving,
          enabled: true,
          label: isArabic ? 'بدء التحرك' : 'Start Moving',
          subtitle: isArabic ? 'جاهز الآن' : 'Ready now',
          movementWindowMinutes: 30,
        );
      }
    }

    final firstStop = (trip.plannedTripDetail != null && trip.plannedTripDetail!.isNotEmpty)
        ? trip.plannedTripDetail!.first
        : null;
    final String? tripTime = firstStop?.plannedTimeStamp;
    final tripStart = Tools.safeParseTripDateTime(trip.plannedDate, tripTime);

    if (tripStart == null) {
      return ResolvedStartButtonState(
        kind: ResolvedStartButtonKind.startMoving,
        enabled: true,
        label: isArabic ? 'بدء التحرك' : 'Start Moving',
        movementWindowMinutes: 30,
      );
    }

    final diff = tripStart.difference(now);
    if (diff.isNegative) {
      return ResolvedStartButtonState(
        kind: ResolvedStartButtonKind.lateStartRequest,
        enabled: true,
        label: isArabic ? 'طلب بدء متأخر' : 'Request Late Start',
        subtitle: isArabic ? 'الوقت مضى' : 'Past due',
        movementWindowMinutes: 30,
      );
    }

    if (diff.inMinutes <= 30) {
      return ResolvedStartButtonState(
        kind: ResolvedStartButtonKind.startMoving,
        enabled: true,
        label: isArabic ? 'بدء التحرك' : 'Start Moving',
        subtitle: isArabic ? 'جاهز الآن' : 'Ready now',
        movementWindowMinutes: 30,
      );
    }

    final minutesLeft = diff.inMinutes - 30;
    final countdownFormatted = Tools.formatDurationArabic(minutesLeft > 0 ? minutesLeft : 1);
    return ResolvedStartButtonState(
      kind: ResolvedStartButtonKind.disabledBeforeWindow,
      enabled: false,
      label: isArabic ? 'متاح قبل الرحلة بـ 30 دقيقة' : 'Available 30m before trip',
      subtitle: countdownFormatted,
      movementWindowMinutes: 30,
    );
  }
}
