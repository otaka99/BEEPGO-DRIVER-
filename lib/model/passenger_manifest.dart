class PassengerManifest {
  final bool success;
  final StationStopInfo? stop;
  final PassengerManifestSummary summary;
  final List<AlightingPassengerItem> alightingPassengers;
  final List<PassengerManifestItem> passengers;

  PassengerManifest({
    required this.success,
    this.stop,
    required this.summary,
    this.alightingPassengers = const [],
    required this.passengers,
  });

  factory PassengerManifest.fromJson(Map<String, dynamic> json) {
    final parsedPassengers = (json['passengers'] is List)
        ? (json['passengers'] as List)
            .whereType<Map<String, dynamic>>()
            .map((e) => PassengerManifestItem.fromJson(e))
            .toList()
        : <PassengerManifestItem>[];

    final parsedAlighting = (json['alighting_passengers'] is List)
        ? (json['alighting_passengers'] as List)
            .whereType<Map<String, dynamic>>()
            .map((e) => AlightingPassengerItem.fromJson(e))
            .toList()
        : <AlightingPassengerItem>[];

    final summaryMap = json['summary'] != null && json['summary'] is Map
        ? Map<String, dynamic>.from(json['summary'] as Map)
        : null;

    var summary = summaryMap != null
        ? PassengerManifestSummary.fromJson(summaryMap)
        : PassengerManifestSummary.empty();

    // If backend omitted pending_cash_total, derive canonical outstanding cash
    // strictly from non-no-show uncollected cash passengers in this stop manifest.
    if (summaryMap != null && !summaryMap.containsKey('pending_cash_total')) {
      double fallbackTotal = 0.0;
      for (final p in parsedPassengers) {
        if (p.boardingStatus != 'no_show' &&
            p.payment.isCash &&
            !p.payment.cashCollected &&
            p.payment.amountDue > 0) {
          fallbackTotal += p.payment.amountDue;
        }
      }
      summary = PassengerManifestSummary(
        totalPassengers: summary.totalPassengers,
        expectedBoarding: summary.expectedBoarding,
        actualBoarded: summary.actualBoarded,
        boardedCount: summary.boardedCount,
        noShowCount: summary.noShowCount,
        pendingCount: summary.pendingCount,
        expectedAlighting: summary.expectedAlighting,
        actualAlighted: summary.actualAlighted,
        alightingPendingCount: summary.alightingPendingCount,
        uncollectedCashCount: summary.uncollectedCashCount,
        pendingCashTotal: double.parse(fallbackTotal.toStringAsFixed(2)),
        currency: summary.currency,
        workflowStep: summary.workflowStep,
        canBulkAlight: summary.canBulkAlight,
        canDepartStation: summary.canDepartStation,
      );
    }

    return PassengerManifest(
      success: json['success'] == true,
      stop: json['stop'] != null && json['stop'] is Map<String, dynamic>
          ? StationStopInfo.fromJson(json['stop'])
          : null,
      summary: summary,
      alightingPassengers: parsedAlighting,
      passengers: parsedPassengers,
    );
  }
}

class StationStopInfo {
  final int id;
  final String name;
  final String state; // 'current_arrived' | 'next_stop'
  final int waitMinutes;

  StationStopInfo({
    required this.id,
    required this.name,
    required this.state,
    required this.waitMinutes,
  });

  factory StationStopInfo.fromJson(Map<String, dynamic> json) {
    return StationStopInfo(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      name: json['name']?.toString() ?? '',
      state: json['state']?.toString() ?? '',
      waitMinutes: json['wait_minutes'] is int
          ? json['wait_minutes']
          : int.tryParse(json['wait_minutes']?.toString() ?? '5') ?? 5,
    );
  }
}

class PassengerManifestSummary {
  final int totalPassengers;
  final int expectedBoarding;
  final int actualBoarded;
  final int boardedCount;
  final int noShowCount;
  final int pendingCount;
  final int expectedAlighting;
  final int actualAlighted;
  final int alightingPendingCount;
  final int uncollectedCashCount;
  final double pendingCashTotal;
  final String currency;
  final String workflowStep; // 'alighting' | 'boarding' | 'depart'
  final bool canBulkAlight;
  final bool canDepartStation;

  PassengerManifestSummary({
    required this.totalPassengers,
    int? expectedBoarding,
    int? actualBoarded,
    required this.boardedCount,
    required this.noShowCount,
    required this.pendingCount,
    this.expectedAlighting = 0,
    this.actualAlighted = 0,
    this.alightingPendingCount = 0,
    required this.uncollectedCashCount,
    this.pendingCashTotal = 0.0,
    this.currency = 'ج.م',
    String? workflowStep,
    bool? canBulkAlight,
    required this.canDepartStation,
  })  : expectedBoarding = expectedBoarding ?? totalPassengers,
        actualBoarded = actualBoarded ?? boardedCount,
        workflowStep = workflowStep ??
            (alightingPendingCount > 0
                ? 'alighting'
                : ((pendingCount > 0 || uncollectedCashCount > 0)
                    ? 'boarding'
                    : 'depart')),
        canBulkAlight = canBulkAlight ?? (alightingPendingCount > 0);

  factory PassengerManifestSummary.empty() {
    return PassengerManifestSummary(
      totalPassengers: 0,
      expectedBoarding: 0,
      actualBoarded: 0,
      boardedCount: 0,
      noShowCount: 0,
      pendingCount: 0,
      expectedAlighting: 0,
      actualAlighted: 0,
      alightingPendingCount: 0,
      uncollectedCashCount: 0,
      pendingCashTotal: 0.0,
      currency: 'ج.م',
      workflowStep: 'depart',
      canBulkAlight: false,
      canDepartStation: true,
    );
  }

  static int _parseInt(dynamic v) =>
      v is int ? v : (int.tryParse(v?.toString() ?? '0') ?? 0);

  factory PassengerManifestSummary.fromJson(Map<String, dynamic> json) {
    final rawTotal = json['pending_cash_total'];
    final double parsedCashTotal = rawTotal is num
        ? rawTotal.toDouble()
        : (double.tryParse(rawTotal?.toString() ?? '0') ?? 0.0);

    final totalPassengers = _parseInt(json['total_passengers']);
    final boardedCount = _parseInt(json['boarded_count']);
    final expectedBoarding = json.containsKey('expected_boarding')
        ? _parseInt(json['expected_boarding'])
        : totalPassengers;
    final actualBoarded = json.containsKey('actual_boarded')
        ? _parseInt(json['actual_boarded'])
        : boardedCount;
    final noShowCount = _parseInt(json['no_show_count']);
    final pendingCount = _parseInt(json['pending_count']);
    final expectedAlighting = _parseInt(json['expected_alighting']);
    final actualAlighted = _parseInt(json['actual_alighted']);
    final alightingPendingCount = _parseInt(json['alighting_pending_count']);
    final uncollectedCashCount = _parseInt(json['uncollected_cash_count']);

    final rawStep = json['workflow_step']?.toString().trim();
    final derivedStep = (rawStep != null && rawStep.isNotEmpty)
        ? rawStep
        : (alightingPendingCount > 0
            ? 'alighting'
            : ((pendingCount > 0 || uncollectedCashCount > 0)
                ? 'boarding'
                : 'depart'));

    return PassengerManifestSummary(
      totalPassengers: totalPassengers,
      expectedBoarding: expectedBoarding,
      actualBoarded: actualBoarded,
      boardedCount: boardedCount,
      noShowCount: noShowCount,
      pendingCount: pendingCount,
      expectedAlighting: expectedAlighting,
      actualAlighted: actualAlighted,
      alightingPendingCount: alightingPendingCount,
      uncollectedCashCount: uncollectedCashCount,
      pendingCashTotal: parsedCashTotal < 0 ? 0.0 : parsedCashTotal,
      currency: (json['currency']?.toString().trim().isNotEmpty ?? false)
          ? json['currency'].toString().trim()
          : 'ج.م',
      workflowStep: derivedStep,
      canBulkAlight: json.containsKey('can_bulk_alight')
          ? (json['can_bulk_alight'] == true)
          : (alightingPendingCount > 0),
      canDepartStation: json['can_depart_station'] == true && alightingPendingCount == 0,
    );
  }
}

class AlightingPassengerItem {
  final int reservationId;
  final String? ticketNumber;
  // terms section 2: 'adult' | 'child' (2-11, own seat); null for older bookings
  final String? passengerType;
  // children under 2 riding on this passenger's lap
  final int infantCount;
  final String? pickupStopName;
  final String? destinationStopName;
  final CustomerInfo customer;
  final String boardingStatus;
  final String alightingStatus; // 'pending' | 'alighted'
  final bool canMarkAlighted;
  final PaymentSemanticInfo payment;

  AlightingPassengerItem({
    required this.reservationId,
    this.ticketNumber,
    this.passengerType,
    this.infantCount = 0,
    this.pickupStopName,
    this.destinationStopName,
    required this.customer,
    required this.boardingStatus,
    required this.alightingStatus,
    required this.canMarkAlighted,
    required this.payment,
  });

  bool get isChild => passengerType == 'child';

  factory AlightingPassengerItem.fromJson(Map<String, dynamic> json) {
    final alightingStatus = json['alighting_status']?.toString() ?? 'pending';
    return AlightingPassengerItem(
      reservationId: json['reservation_id'] is int
          ? json['reservation_id']
          : int.tryParse(json['reservation_id']?.toString() ?? '0') ?? 0,
      ticketNumber: json['ticket_number']?.toString(),
      passengerType: json['passenger_type']?.toString(),
      infantCount: int.tryParse(json['infant_count']?.toString() ?? '') ?? 0,
      pickupStopName: json['pickup_stop_name']?.toString() ??
          (json['pickup_stop'] is Map ? json['pickup_stop']['name']?.toString() : null),
      destinationStopName: json['destination_stop_name']?.toString() ??
          (json['destination_stop'] is Map ? json['destination_stop']['name']?.toString() : null),
      customer: json['customer'] != null && json['customer'] is Map<String, dynamic>
          ? CustomerInfo.fromJson(json['customer'])
          : CustomerInfo.empty(),
      boardingStatus: json['boarding_status']?.toString() ?? 'boarded',
      alightingStatus: alightingStatus,
      canMarkAlighted: json.containsKey('can_mark_alighted')
          ? (json['can_mark_alighted'] == true)
          : (alightingStatus != 'alighted'),
      payment: json['payment'] != null && json['payment'] is Map<String, dynamic>
          ? PaymentSemanticInfo.fromJson(json['payment'])
          : PaymentSemanticInfo.empty(),
    );
  }
}

class PassengerManifestItem {
  final int reservationId;
  final String? ticketNumber;
  // terms section 2: 'adult' | 'child' (2-11, own seat); null for older bookings
  final String? passengerType;
  // children under 2 riding on this passenger's lap
  final int infantCount;
  final String? pickupStopName;
  final String? destinationStopName;
  final CustomerInfo customer;
  final String boardingStatus; // 'pending' | 'boarded' | 'no_show'
  final String? boardedAt;
  final String? noShowAvailableAt;
  final NoShowInfo? noShowInfo;
  final PaymentSemanticInfo payment;
  final PassengerActionsInfo actions;

  PassengerManifestItem({
    required this.reservationId,
    this.ticketNumber,
    this.passengerType,
    this.infantCount = 0,
    this.pickupStopName,
    this.destinationStopName,
    required this.customer,
    required this.boardingStatus,
    this.boardedAt,
    this.noShowAvailableAt,
    this.noShowInfo,
    required this.payment,
    required this.actions,
  });

  DateTime? get noShowAvailableAtDateTime {
    if (noShowAvailableAt == null || noShowAvailableAt!.trim().isEmpty) {
      return null;
    }
    return DateTime.tryParse(noShowAvailableAt!.trim());
  }

  bool get isChild => passengerType == 'child';

  factory PassengerManifestItem.fromJson(Map<String, dynamic> json) {
    return PassengerManifestItem(
      reservationId: json['reservation_id'] is int
          ? json['reservation_id']
          : int.tryParse(json['reservation_id']?.toString() ?? '0') ?? 0,
      ticketNumber: json['ticket_number']?.toString(),
      passengerType: json['passenger_type']?.toString(),
      infantCount: int.tryParse(json['infant_count']?.toString() ?? '') ?? 0,
      pickupStopName: json['pickup_stop_name']?.toString() ?? (json['pickup_stop'] is Map ? json['pickup_stop']['name']?.toString() : null),
      destinationStopName: json['destination_stop_name']?.toString() ?? (json['destination_stop'] is Map ? json['destination_stop']['name']?.toString() : null),
      customer: json['customer'] != null && json['customer'] is Map<String, dynamic>
          ? CustomerInfo.fromJson(json['customer'])
          : CustomerInfo.empty(),
      boardingStatus: json['boarding_status']?.toString() ?? 'pending',
      boardedAt: json['boarded_at']?.toString(),
      noShowAvailableAt: json['no_show_available_at']?.toString(),
      noShowInfo: json['no_show_info'] != null && json['no_show_info'] is Map<String, dynamic>
          ? NoShowInfo.fromJson(json['no_show_info'])
          : null,
      payment: json['payment'] != null && json['payment'] is Map<String, dynamic>
          ? PaymentSemanticInfo.fromJson(json['payment'])
          : PaymentSemanticInfo.empty(),
      actions: json['actions'] != null && json['actions'] is Map<String, dynamic>
          ? PassengerActionsInfo.fromJson(json['actions'])
          : PassengerActionsInfo.empty(),
    );
  }
}

class CustomerInfo {
  final int id;
  final String name;
  final String? phoneNumber;
  final String? avatarUrl;

  CustomerInfo({
    required this.id,
    required this.name,
    this.phoneNumber,
    this.avatarUrl,
  });

  factory CustomerInfo.empty() {
    return CustomerInfo(id: 0, name: '');
  }

  factory CustomerInfo.fromJson(Map<String, dynamic> json) {
    return CustomerInfo(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      name: json['name']?.toString() ?? '',
      phoneNumber: json['phone_number']?.toString(),
      avatarUrl: json['avatar_url']?.toString(),
    );
  }
}

class NoShowInfo {
  final String? reasonCode;
  final String? reasonText;
  final String? noShowAt;
  final int? driverId;

  NoShowInfo({
    this.reasonCode,
    this.reasonText,
    this.noShowAt,
    this.driverId,
  });

  factory NoShowInfo.fromJson(Map<String, dynamic> json) {
    return NoShowInfo(
      reasonCode: json['reason_code']?.toString(),
      reasonText: json['reason_text']?.toString(),
      noShowAt: json['no_show_at']?.toString(),
      driverId: json['driver_id'] is int ? json['driver_id'] : int.tryParse(json['driver_id']?.toString() ?? ''),
    );
  }
}

class PaymentSemanticInfo {
  final int? methodCode;
  final String type; // 'cash' | 'wallet' | 'subscription' | 'card' | 'online'
  final String label;
  final bool isPaid;
  final bool isCash;
  final double amountDue;
  final double tripPrice;
  final double cashCollectedAmount;
  final String currency;
  final bool cashCollected;

  PaymentSemanticInfo({
    this.methodCode,
    required this.type,
    required this.label,
    required this.isPaid,
    required this.isCash,
    required this.amountDue,
    this.tripPrice = 0.0,
    this.cashCollectedAmount = 0.0,
    this.currency = 'ج.م',
    required this.cashCollected,
  });

  factory PaymentSemanticInfo.empty() {
    return PaymentSemanticInfo(
      methodCode: null,
      type: 'online',
      label: 'مدفوع إلكترونيًا',
      isPaid: true,
      isCash: false,
      amountDue: 0.0,
      tripPrice: 0.0,
      cashCollectedAmount: 0.0,
      currency: 'ج.م',
      cashCollected: false,
    );
  }

  factory PaymentSemanticInfo.fromJson(Map<String, dynamic> json) {
    final numRaw = json['amount_due'];
    final double amount = (numRaw is num) ? numRaw.toDouble() : double.tryParse(numRaw?.toString() ?? '0') ?? 0.0;
    final priceRaw = json['trip_price'];
    final double tripPrice = (priceRaw is num) ? priceRaw.toDouble() : double.tryParse(priceRaw?.toString() ?? '0') ?? amount;
    final collectedRaw = json['cash_collected_amount'] ?? json['paid_price'] ?? json['amount_due'];
    final double cashCollectedAmount = (collectedRaw is num)
        ? collectedRaw.toDouble()
        : double.tryParse(collectedRaw?.toString() ?? '0') ?? amount;
    final int? methodCode = json['method_code'] != null
        ? int.tryParse(json['method_code'].toString())
        : (json['payment_method'] != null ? int.tryParse(json['payment_method'].toString()) : null);

    return PaymentSemanticInfo(
      methodCode: methodCode,
      type: json['type']?.toString() ?? 'online',
      label: json['label']?.toString() ?? '',
      isPaid: json['is_paid'] == true,
      isCash: json['is_cash'] == true,
      amountDue: amount,
      tripPrice: tripPrice,
      cashCollectedAmount: cashCollectedAmount,
      currency: (json['currency']?.toString().trim().isNotEmpty ?? false)
          ? json['currency'].toString().trim()
          : 'ج.م',
      cashCollected: json['cash_collected'] == true,
    );
  }
}

class PassengerActionsInfo {
  final bool canMarkBoarded;
  final bool canMarkNoShow;
  final bool canCollectCash;

  PassengerActionsInfo({
    required this.canMarkBoarded,
    required this.canMarkNoShow,
    required this.canCollectCash,
  });

  factory PassengerActionsInfo.empty() {
    return PassengerActionsInfo(
      canMarkBoarded: false,
      canMarkNoShow: false,
      canCollectCash: false,
    );
  }

  factory PassengerActionsInfo.fromJson(Map<String, dynamic> json) {
    return PassengerActionsInfo(
      canMarkBoarded: json['can_mark_boarded'] == true,
      canMarkNoShow: json['can_mark_no_show'] == true,
      canCollectCash: json['can_collect_cash'] == true,
    );
  }
}
