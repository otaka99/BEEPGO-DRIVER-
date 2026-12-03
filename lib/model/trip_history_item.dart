class TripHistoryRoute {
  final int? id;
  final String? name;

  TripHistoryRoute({this.id, this.name});

  factory TripHistoryRoute.fromJson(Map<String, dynamic> json) {
    return TripHistoryRoute(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? ''),
      name: json['name']?.toString(),
    );
  }
}

class TripHistoryBus {
  final int? id;
  final String? license;
  final String? plateNumber;

  TripHistoryBus({this.id, this.license, this.plateNumber});

  factory TripHistoryBus.fromJson(Map<String, dynamic> json) {
    return TripHistoryBus(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? ''),
      license: json['license']?.toString() ?? json['plate_number']?.toString(),
      plateNumber: json['plate_number']?.toString() ?? json['license']?.toString(),
    );
  }

  String get displayLicense => license ?? plateNumber ?? '--';
}

class TripHistoryItem {
  final int? plannedTripId;
  final String? plannedDate;
  final String? scheduledStartTime;
  final String? movementStartedAt;
  final String? startedAt;
  final String? endedAt;
  final String? cancelledAt;
  final String? cancellationType;
  final String? cancellationTypeLabel;
  final String? cancellationReason;
  final TripHistoryRoute? route;
  final TripHistoryBus? bus;
  final int? reservationsCount;
  final double? revenue;

  TripHistoryItem({
    this.plannedTripId,
    this.plannedDate,
    this.scheduledStartTime,
    this.movementStartedAt,
    this.startedAt,
    this.endedAt,
    this.cancelledAt,
    this.cancellationType,
    this.cancellationTypeLabel,
    this.cancellationReason,
    this.route,
    this.bus,
    this.reservationsCount,
    this.revenue,
  });

  factory TripHistoryItem.fromJson(Map<String, dynamic> json) {
    return TripHistoryItem(
      plannedTripId: json['planned_trip_id'] is int
          ? json['planned_trip_id']
          : int.tryParse(json['planned_trip_id']?.toString() ?? ''),
      plannedDate: json['planned_date']?.toString(),
      scheduledStartTime: json['scheduled_start_time']?.toString() ?? json['planned_time']?.toString(),
      movementStartedAt: json['movement_started_at']?.toString(),
      startedAt: json['started_at']?.toString(),
      endedAt: json['ended_at']?.toString(),
      cancelledAt: json['cancelled_at']?.toString(),
      cancellationType: json['cancellation_type']?.toString(),
      cancellationTypeLabel: json['cancellation_type_label']?.toString(),
      cancellationReason: json['cancellation_reason']?.toString(),
      route: json['route'] != null && json['route'] is Map
          ? TripHistoryRoute.fromJson(Map<String, dynamic>.from(json['route']))
          : null,
      bus: json['bus'] != null && json['bus'] is Map
          ? TripHistoryBus.fromJson(Map<String, dynamic>.from(json['bus']))
          : null,
      reservationsCount: json['reservations_count'] is int
          ? json['reservations_count']
          : int.tryParse(json['reservations_count']?.toString() ?? '') ??
            (json['reserved_seats'] is int
                ? json['reserved_seats']
                : int.tryParse(json['reserved_seats']?.toString() ?? '0') ?? 0),
      revenue: json['revenue'] != null
          ? double.tryParse(json['revenue'].toString())
          : (json['total_revenue'] != null
              ? double.tryParse(json['total_revenue'].toString())
              : (json['earnings'] != null
                  ? double.tryParse(json['earnings'].toString())
                  : (json['driver_share'] != null
                      ? double.tryParse(json['driver_share'].toString())
                      : null))),
    );
  }

  String get formattedCancellationType {
    if (cancellationType == 'driver_no_start') {
      return 'ألغيت بسبب عدم بدء الرحلة';
    } else if (cancellationType == 'emergency') {
      return 'ألغيت بسبب حالة طارئة';
    } else if (cancellationType != null && cancellationType!.isNotEmpty) {
      if (cancellationTypeLabel != null && cancellationTypeLabel!.isNotEmpty) {
        return cancellationTypeLabel!;
      }
      return cancellationType!;
    }
    return 'ملغاة';
  }
}

class TripHistoryResponse {
  final List<TripHistoryItem> history;
  final int total;
  final int currentPage;
  final int lastPage;

  TripHistoryResponse({
    required this.history,
    this.total = 0,
    this.currentPage = 1,
    this.lastPage = 1,
  });

  factory TripHistoryResponse.fromJson(Map<String, dynamic> json) {
    List<TripHistoryItem> list = [];
    if (json['history'] != null && json['history'] is List) {
      list = (json['history'] as List)
          .map((i) => TripHistoryItem.fromJson(Map<String, dynamic>.from(i)))
          .toList();
    }
    return TripHistoryResponse(
      history: list,
      total: json['total'] is int ? json['total'] : (int.tryParse(json['total']?.toString() ?? '0') ?? list.length),
      currentPage: json['current_page'] is int ? json['current_page'] : (int.tryParse(json['current_page']?.toString() ?? '1') ?? 1),
      lastPage: json['last_page'] is int ? json['last_page'] : (int.tryParse(json['last_page']?.toString() ?? '1') ?? 1),
    );
  }
}
