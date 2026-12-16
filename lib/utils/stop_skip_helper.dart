import 'package:beepgo_driver/model/trip_details.dart';

class StopSkipReasonOption {
  final String code;
  final String titleAr;
  final String subtitleAr;
  final bool requiresText;

  const StopSkipReasonOption({
    required this.code,
    required this.titleAr,
    required this.subtitleAr,
    this.requiresText = false,
  });
}

/// Canonical D-02 reasons matching backend `StopSkipService::REASONS`.
const List<StopSkipReasonOption> kCanonicalStopSkipReasons = [
  StopSkipReasonOption(
    code: 'road_closed',
    titleAr: 'الطريق مغلق',
    subtitleAr: 'إغلاق مروري أو تحويلات تمنع الوصول إلى المحطة',
  ),
  StopSkipReasonOption(
    code: 'accident',
    titleAr: 'حادث مروري',
    subtitleAr: 'حادث في المسار المؤدي للمحطة يمنع المرور',
  ),
  StopSkipReasonOption(
    code: 'access_blocked',
    titleAr: 'المدخل أو الموقع مسدود',
    subtitleAr: 'عائق فعلي أو مركبات متوقفة تغلق مدخل المحطة',
  ),
  StopSkipReasonOption(
    code: 'security_restriction',
    titleAr: 'منع أو تقييد أمني',
    subtitleAr: 'نقطة تفتيش أو حظر أمني يمنع دخول المحطة',
  ),
  StopSkipReasonOption(
    code: 'other',
    titleAr: 'سبب آخر',
    subtitleAr: 'اكتب توضيحاً مختصراً لسبب تعذر الوصول',
    requiresText: true,
  ),
];

class StopSkipHelper {
  static const String phaseFinalStopSkippedReview =
      'final_stop_skipped_requires_operations_review';
  static const String customerCodeFinalStopSkippedReview =
      'FINAL_STOP_SKIPPED_REQUIRES_OPERATIONS_REVIEW';

  static StopSkipReasonOption? findReason(String? code) {
    if (code == null || code.trim().isEmpty) return null;
    final normalized = code.trim();
    for (final option in kCanonicalStopSkipReasons) {
      if (option.code == normalized) {
        return option;
      }
    }
    return null;
  }

  static String reasonLabel(String? code, {String? customText}) {
    final option = findReason(code);
    if (option != null) {
      if (option.code == 'other' &&
          customText != null &&
          customText.trim().isNotEmpty) {
        return '${option.titleAr}: ${customText.trim()}';
      }
      return option.titleAr;
    }
    if (customText != null && customText.trim().isNotEmpty) {
      return customText.trim();
    }
    return 'تعذر الوصول للمحطة';
  }

  static bool isDetailSkipped(TripDetails? detail) {
    return detail?.isSkipped == true;
  }

  static bool isDetailArrived(TripDetails? detail) {
    return detail?.isArrived == true;
  }

  static bool isDetailResolved(TripDetails? detail) {
    return detail?.isResolved == true;
  }

  static int countSkippedStops(List<TripDetails>? details) {
    if (details == null || details.isEmpty) return 0;
    return details.where((d) => d.isSkipped).length;
  }

  static bool isFinalStopSkipped(List<TripDetails>? details) {
    if (details == null || details.isEmpty) return false;
    return details.last.isSkipped && details.last.actualTimestamp == null;
  }
}

class StopSkipValidation {
  final bool isValid;
  final String? errorMessage;

  const StopSkipValidation({
    required this.isValid,
    this.errorMessage,
  });

  static StopSkipValidation validate({
    required String? reasonCode,
    required String? reasonText,
    required String? photoPath,
    required double? lat,
    required double? lng,
  }) {
    final reason = StopSkipHelper.findReason(reasonCode);
    if (reason == null) {
      return const StopSkipValidation(
        isValid: false,
        errorMessage: 'يرجى اختيار سبب تعذر الوصول للمحطة.',
      );
    }

    if (reason.requiresText &&
        (reasonText == null || reasonText.trim().isEmpty)) {
      return const StopSkipValidation(
        isValid: false,
        errorMessage: 'يرجى كتابة السبب عند اختيار "سبب آخر".',
      );
    }

    if (photoPath == null || photoPath.trim().isEmpty) {
      return const StopSkipValidation(
        isValid: false,
        errorMessage: 'يرجى التقاط صورة بالكاميرا لتوثيق تعذر الوصول.',
      );
    }

    if (lat == null ||
        lng == null ||
        lat.isNaN ||
        lng.isNaN ||
        (lat == 0.0 && lng == 0.0)) {
      return const StopSkipValidation(
        isValid: false,
        errorMessage: 'يلزم تحديد الموقع الحالي عبر GPS قبل الإرسال.',
      );
    }

    return const StopSkipValidation(isValid: true);
  }
}
