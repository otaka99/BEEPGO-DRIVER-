import '../model/passenger_manifest.dart';

/// Represents a single structured blocker preventing departure or arrival confirmation.
class StationBlockerReason {
  final String code;
  final String message;
  final int? count;
  final double? amount;

  const StationBlockerReason({
    required this.code,
    required this.message,
    this.count,
    this.amount,
  });

  factory StationBlockerReason.fromJson(Map<String, dynamic> json) {
    final amountRaw = json['amount'];
    final double? parsedAmount = amountRaw is num
        ? amountRaw.toDouble()
        : double.tryParse(amountRaw?.toString() ?? '');
    return StationBlockerReason(
      code: json['code']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      count: json['count'] is int
          ? json['count'] as int
          : int.tryParse(json['count']?.toString() ?? ''),
      amount: parsedAmount,
    );
  }
}

/// Canonical blocker summary for D-18 & D-25 (alighting pending, passengers pending, cash pending, or combinations).
class StationBlockerSummary {
  static const String codeAlightingPending = 'STOP_ALIGHTING_PENDING';
  static const String codePassengersPending = 'STOP_PASSENGERS_PENDING';
  static const String codeCashCollectionPending = 'STOP_CASH_COLLECTION_PENDING';

  static const String defaultAlightingMessage =
      'لا يمكن التحرك قبل تأكيد نزول جميع الركاب المقرر نزولهم في هذه المحطة';
  static const String defaultPassengersMessage =
      'لا يمكن التحرك قبل إنهاء حالة جميع الركاب في هذه المحطة';
  static const String defaultCashMessage =
      'يوجد تحصيل نقدي لم يتم تأكيده بعد';

  final List<String> blockerCodes;
  final List<StationBlockerReason> reasons;
  final int alightingPendingCount;
  final int pendingCount;
  final int uncollectedCashCount;
  final double uncollectedCashAmount;
  final String headlineMessage;

  const StationBlockerSummary({
    required this.blockerCodes,
    required this.reasons,
    this.alightingPendingCount = 0,
    required this.pendingCount,
    required this.uncollectedCashCount,
    required this.uncollectedCashAmount,
    required this.headlineMessage,
  });

  bool get hasAlightingPending =>
      blockerCodes.contains(codeAlightingPending) || alightingPendingCount > 0;

  bool get hasPassengersPending =>
      blockerCodes.contains(codePassengersPending) || pendingCount > 0;

  bool get hasCashCollectionPending =>
      blockerCodes.contains(codeCashCollectionPending) || uncollectedCashCount > 0;

  bool get isStopBlocker =>
      hasAlightingPending || hasPassengersPending || hasCashCollectionPending;

  bool get hasMultipleBlockers => reasons.length > 1;

  String get primaryCode => blockerCodes.isNotEmpty
      ? blockerCodes.first
      : (hasAlightingPending
          ? codeAlightingPending
          : (hasPassengersPending
              ? codePassengersPending
              : (hasCashCollectionPending ? codeCashCollectionPending : '')));

  factory StationBlockerSummary.fromResponse(Map<String, dynamic> response) {
    final Map<String, dynamic>? body = response['body'] is Map
        ? Map<String, dynamic>.from(response['body'] as Map)
        : null;

    int parseInt(dynamic v) =>
        v is int ? v : (int.tryParse(v?.toString() ?? '') ?? 0);

    double parseDouble(dynamic v) =>
        v is num ? v.toDouble() : (double.tryParse(v?.toString() ?? '') ?? 0.0);

    final alightingPendingCount =
        parseInt(response['alighting_pending_count'] ?? body?['alighting_pending_count']);
    final pendingCount = parseInt(response['pending_count'] ?? body?['pending_count']);
    final uncollectedCashCount =
        parseInt(response['uncollected_cash_count'] ?? body?['uncollected_cash_count']);
    final uncollectedCashAmount =
        parseDouble(response['uncollected_cash_amount'] ?? body?['uncollected_cash_amount']);

    final rawCodes = <String>{};
    final singleCode = (response['code'] ?? body?['code'])?.toString().trim() ?? '';
    if (singleCode.isNotEmpty) {
      rawCodes.add(singleCode);
    }

    final blockerCodesList = response['blocker_codes'] ?? body?['blocker_codes'];
    if (blockerCodesList is List) {
      for (final item in blockerCodesList) {
        final s = item?.toString().trim() ?? '';
        if (s.isNotEmpty) rawCodes.add(s);
      }
    }

    if (alightingPendingCount > 0) rawCodes.add(codeAlightingPending);
    if (pendingCount > 0) rawCodes.add(codePassengersPending);
    if (uncollectedCashCount > 0) rawCodes.add(codeCashCollectionPending);

    final Map<String, StationBlockerReason> parsedReasonsByCode = {};
    final rawReasonsList = response['blocker_reasons'] ?? body?['blocker_reasons'];
    if (rawReasonsList is List) {
      for (final item in rawReasonsList) {
        if (item is Map) {
          final parsed = StationBlockerReason.fromJson(Map<String, dynamic>.from(item));
          if (parsed.code.isNotEmpty) {
            parsedReasonsByCode[parsed.code] = parsed;
            rawCodes.add(parsed.code);
          }
        }
      }
    }

    final serverMsg = (response['message'] ?? body?['message'])?.toString().trim() ?? '';
    final orderedReasons = <StationBlockerReason>[];
    final orderedCodes = <String>[];

    if (rawCodes.contains(codeAlightingPending)) {
      orderedCodes.add(codeAlightingPending);
      final existing = parsedReasonsByCode[codeAlightingPending];
      orderedReasons.add(StationBlockerReason(
        code: codeAlightingPending,
        message: (existing != null && existing.message.isNotEmpty)
            ? existing.message
            : defaultAlightingMessage,
        count: existing?.count ?? (alightingPendingCount > 0 ? alightingPendingCount : null),
      ));
    }

    if (rawCodes.contains(codePassengersPending)) {
      orderedCodes.add(codePassengersPending);
      final existing = parsedReasonsByCode[codePassengersPending];
      orderedReasons.add(StationBlockerReason(
        code: codePassengersPending,
        message: (existing != null && existing.message.isNotEmpty)
            ? existing.message
            : defaultPassengersMessage,
        count: existing?.count ?? (pendingCount > 0 ? pendingCount : null),
      ));
    }

    if (rawCodes.contains(codeCashCollectionPending)) {
      orderedCodes.add(codeCashCollectionPending);
      final existing = parsedReasonsByCode[codeCashCollectionPending];
      orderedReasons.add(StationBlockerReason(
        code: codeCashCollectionPending,
        message: (existing != null && existing.message.isNotEmpty)
            ? existing.message
            : defaultCashMessage,
        count: existing?.count ?? (uncollectedCashCount > 0 ? uncollectedCashCount : null),
        amount: existing?.amount ?? (uncollectedCashAmount > 0 ? uncollectedCashAmount : null),
      ));
    }

    // Preserve any non-standard blocker code & server message if present
    for (final c in rawCodes) {
      if (c != codeAlightingPending &&
          c != codePassengersPending &&
          c != codeCashCollectionPending) {
        orderedCodes.add(c);
        final existing = parsedReasonsByCode[c];
        final msg = (existing != null && existing.message.isNotEmpty)
            ? existing.message
            : serverMsg;
        if (msg.isNotEmpty) {
          orderedReasons.add(StationBlockerReason(code: c, message: msg));
        }
      }
    }

    final headline = orderedReasons.isNotEmpty
        ? orderedReasons.map((r) => r.message).join('\n')
        : (serverMsg.isNotEmpty ? serverMsg : 'تعذر تأكيد الوصول');

    return StationBlockerSummary(
      blockerCodes: orderedCodes,
      reasons: orderedReasons,
      alightingPendingCount: alightingPendingCount,
      pendingCount: pendingCount,
      uncollectedCashCount: uncollectedCashCount,
      uncollectedCashAmount: uncollectedCashAmount,
      headlineMessage: headline,
    );
  }

  factory StationBlockerSummary.fromManifestSummary(
    PassengerManifestSummary summary, {
    double? pendingCashAmount,
  }) {
    final reasons = <StationBlockerReason>[];
    final codes = <String>[];

    if (summary.alightingPendingCount > 0) {
      codes.add(codeAlightingPending);
      reasons.add(StationBlockerReason(
        code: codeAlightingPending,
        message: defaultAlightingMessage,
        count: summary.alightingPendingCount,
      ));
    }

    if (summary.pendingCount > 0) {
      codes.add(codePassengersPending);
      reasons.add(StationBlockerReason(
        code: codePassengersPending,
        message: defaultPassengersMessage,
        count: summary.pendingCount,
      ));
    }

    if (summary.uncollectedCashCount > 0) {
      codes.add(codeCashCollectionPending);
      reasons.add(StationBlockerReason(
        code: codeCashCollectionPending,
        message: defaultCashMessage,
        count: summary.uncollectedCashCount,
        amount: pendingCashAmount ?? summary.pendingCashTotal,
      ));
    }

    return StationBlockerSummary(
      blockerCodes: codes,
      reasons: reasons,
      alightingPendingCount: summary.alightingPendingCount,
      pendingCount: summary.pendingCount,
      uncollectedCashCount: summary.uncollectedCashCount,
      uncollectedCashAmount: pendingCashAmount ?? summary.pendingCashTotal,
      headlineMessage: reasons.map((r) => r.message).join('\n'),
    );
  }
}

/// Formats numeric money amount cleanly (e.g., 75.0 -> "75 ج.م", 75.5 -> "75.5 ج.م").
String formatStationAmount(double amount, {String currency = 'ج.م'}) {
  final rounded = (amount * 100).round() / 100.0;
  final String formatted;
  if ((rounded - rounded.roundToDouble()).abs() < 0.001) {
    formatted = rounded.round().toString();
  } else {
    formatted = rounded
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }
  return '$formatted $currency'.trim();
}

/// Produces explicit, unambiguous payment method & amount visibility labels for D-06.
String formatPaymentBadgeLabel(PaymentSemanticInfo payment) {
  final type = payment.type.toLowerCase();
  if (payment.isCash || type == 'cash') {
    if (payment.cashCollected) {
      final paidAmt = payment.cashCollectedAmount > 0 ? payment.cashCollectedAmount : payment.amountDue;
      if (paidAmt > 0) {
        return 'نقدي — تم التحصيل (${formatStationAmount(paidAmt, currency: payment.currency)})';
      }
      return 'نقدي — تم التحصيل';
    }
    if (payment.amountDue > 0) {
      return 'نقدي — ${formatStationAmount(payment.amountDue, currency: payment.currency)}';
    }
    return 'نقدي';
  }

  switch (type) {
    case 'wallet':
      return 'محفظة';
    case 'subscription':
      return 'اشتراك';
    case 'card':
    case 'online':
      return 'مدفوع إلكترونيًا';
    default:
      return payment.label.isNotEmpty ? payment.label : 'مدفوع إلكترونيًا';
  }
}

/// Formats the canonical station-level pending cash collection banner for D-06.
String formatStationPendingCashBanner(double pendingCashTotal, {String currency = 'ج.م'}) {
  return 'المطلوب تحصيله نقدًا في هذه المحطة: ${formatStationAmount(pendingCashTotal, currency: currency)}';
}

/// D-25 ordered station steps: Alighting -> Boarding -> Depart.
enum StationWorkflowStep { alighting, boarding, depart }

/// Resolves the canonical active station workflow step from the manifest summary.
StationWorkflowStep resolveStationWorkflowStep(PassengerManifestSummary summary) {
  if (summary.alightingPendingCount > 0 || summary.workflowStep == 'alighting') {
    return StationWorkflowStep.alighting;
  }
  if (summary.pendingCount > 0 ||
      summary.uncollectedCashCount > 0 ||
      summary.workflowStep == 'boarding') {
    return StationWorkflowStep.boarding;
  }
  return StationWorkflowStep.depart;
}

/// Formats compact D-09 expected vs actual boarding counts strip.
String formatBoardingCountsSummary(
  PassengerManifestSummary summary, {
  bool isArabic = true,
}) {
  if (isArabic) {
    return 'الصعود: متوقع ${summary.expectedBoarding} / ركب ${summary.actualBoarded} / لم يحضر ${summary.noShowCount}';
  }
  return 'Boarding: Exp ${summary.expectedBoarding} / Boarded ${summary.actualBoarded} / No-Show ${summary.noShowCount}';
}

/// Formats compact D-09 expected vs actual alighting counts strip.
String formatAlightingCountsSummary(
  PassengerManifestSummary summary, {
  bool isArabic = true,
}) {
  if (isArabic) {
    return 'النزول: متوقع ${summary.expectedAlighting} / تم النزول ${summary.actualAlighted}';
  }
  return 'Alighting: Exp ${summary.expectedAlighting} / Alighted ${summary.actualAlighted}';
}

/// Canonical D-29 structured rejection / no-show option definition.
class NoShowReasonOption {
  final String code;
  final String labelAr;
  final String labelEn;
  final bool requiresCustomText;

  const NoShowReasonOption({
    required this.code,
    required this.labelAr,
    required this.labelEn,
    this.requiresCustomText = false,
  });
}

/// Canonical 6 D-29 rejection / no-show reasons matching backend DriverController / StationPassengerService.
const List<NoShowReasonOption> kCanonicalNoShowReasons = [
  NoShowReasonOption(
    code: 'customer_not_present',
    labelAr: 'العميل غير موجود',
    labelEn: 'Customer Not Present',
  ),
  NoShowReasonOption(
    code: 'animal',
    labelAr: 'معه حيوان',
    labelEn: 'Bringing an Animal',
  ),
  NoShowReasonOption(
    code: 'excess_baggage',
    labelAr: 'أمتعة أكثر من المسموح',
    labelEn: 'Excess Baggage',
  ),
  NoShowReasonOption(
    code: 'extra_passenger',
    labelAr: 'فرد إضافي غير موجود في الحجز',
    labelEn: 'Extra Unbooked Passenger',
  ),
  NoShowReasonOption(
    code: 'payment_refused',
    labelAr: 'رفض الدفع',
    labelEn: 'Payment Refused',
  ),
  NoShowReasonOption(
    code: 'other',
    labelAr: 'سبب آخر',
    labelEn: 'Other Reason',
    requiresCustomText: true,
  ),
];

/// Resolves a human-readable display string for a stored NoShowInfo.
String resolveNoShowReasonDisplay(NoShowInfo? info, {bool isArabic = true}) {
  if (info == null) return '';
  final rawText = info.reasonText?.trim() ?? '';
  if (rawText.isNotEmpty) return rawText;
  final code = info.reasonCode?.trim() ?? '';
  for (final option in kCanonicalNoShowReasons) {
    if (option.code == code) {
      return isArabic ? option.labelAr : option.labelEn;
    }
  }
  return code;
}
