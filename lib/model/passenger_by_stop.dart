class PassengerByStop {
  int? stopId;
  String? stopName;
  int? passengersCount;
  List<TripPassenger>? passengers;

  PassengerByStop({
    this.stopId,
    this.stopName,
    this.passengersCount,
    this.passengers,
  });

  factory PassengerByStop.fromJson(dynamic json) {
    if (json == null || json is! Map) {
      return PassengerByStop();
    }

    final rawPassengers = json['passengers'];
    List<TripPassenger>? parsedPassengers;
    if (rawPassengers != null && rawPassengers is List) {
      parsedPassengers = rawPassengers
          .map((p) => TripPassenger.fromJson(p))
          .toList();
    }

    int? count;
    if (json['passengers_count'] != null) {
      count = int.tryParse(json['passengers_count'].toString());
    } else if (json['passengersCount'] != null) {
      count = int.tryParse(json['passengersCount'].toString());
    } else if (parsedPassengers != null) {
      count = parsedPassengers.length;
    }

    int? parsedStopId;
    if (json['stop_id'] != null) {
      parsedStopId = int.tryParse(json['stop_id'].toString());
    } else if (json['stopId'] != null) {
      parsedStopId = int.tryParse(json['stopId'].toString());
    } else if (json['id'] != null) {
      parsedStopId = int.tryParse(json['id'].toString());
    }

    return PassengerByStop(
      stopId: parsedStopId,
      stopName: json['stop_name']?.toString() ??
          json['stopName']?.toString() ??
          json['name']?.toString(),
      passengersCount: count ?? 0,
      passengers: parsedPassengers ?? [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'stop_id': stopId,
      'stop_name': stopName,
      'passengers_count': passengersCount,
      'passengers': passengers?.map((p) => p.toJson()).toList(),
    };
  }
}

class TripPassenger {
  int? reservationId;
  String? passengerName;
  String? boardingStatus;
  String? boardedAt;

  TripPassenger({
    this.reservationId,
    this.passengerName,
    this.boardingStatus,
    this.boardedAt,
  });

  bool get isBoarded =>
      boardingStatus?.toLowerCase() == 'boarded' ||
      boardingStatus?.toLowerCase() == 'board';

  factory TripPassenger.fromJson(dynamic json) {
    if (json == null || json is! Map) {
      return TripPassenger();
    }

    int? parsedReservationId;
    if (json['reservation_id'] != null) {
      parsedReservationId = int.tryParse(json['reservation_id'].toString());
    } else if (json['reservationId'] != null) {
      parsedReservationId = int.tryParse(json['reservationId'].toString());
    } else if (json['id'] != null) {
      parsedReservationId = int.tryParse(json['id'].toString());
    }

    String? status = json['boarding_status']?.toString() ??
        json['boardingStatus']?.toString() ??
        json['status']?.toString();

    if ((status == null || status.isEmpty) && json['boarded'] == true) {
      status = 'boarded';
    }

    return TripPassenger(
      reservationId: parsedReservationId,
      passengerName: json['passenger_name']?.toString() ??
          json['passengerName']?.toString() ??
          json['name']?.toString() ??
          json['user_name']?.toString() ??
          json['userName']?.toString(),
      boardingStatus: status,
      boardedAt: json['boarded_at']?.toString() ?? json['boardedAt']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'reservation_id': reservationId,
      'passenger_name': passengerName,
      'boarding_status': boardingStatus,
      'boarded_at': boardedAt,
    };
  }
}
