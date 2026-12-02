class DriverPerformance {
  final double? ratingAverage;
  final int ratingsCount;
  final int completedTripsCount;
  final int lateTripsCount;
  final double? punctualityPercentage;
  final double? currentMonthDistanceKm;

  DriverPerformance({
    this.ratingAverage,
    required this.ratingsCount,
    required this.completedTripsCount,
    required this.lateTripsCount,
    this.punctualityPercentage,
    this.currentMonthDistanceKm,
  });

  factory DriverPerformance.fromJson(Map<String, dynamic> json) {
    return DriverPerformance(
      ratingAverage: json['rating_average'] != null ? (json['rating_average'] as num).toDouble() : null,
      ratingsCount: json['ratings_count'] != null ? (json['ratings_count'] as num).toInt() : 0,
      completedTripsCount: json['completed_trips_count'] != null ? (json['completed_trips_count'] as num).toInt() : 0,
      lateTripsCount: json['late_trips_count'] != null ? (json['late_trips_count'] as num).toInt() : 0,
      punctualityPercentage: json['punctuality_percentage'] != null ? (json['punctuality_percentage'] as num).toDouble() : null,
      currentMonthDistanceKm: json['current_month_distance_km'] != null
          ? (json['current_month_distance_km'] as num).toDouble()
          : (json['statistics'] != null && json['statistics']['current_month_distance_km'] != null
              ? (json['statistics']['current_month_distance_km'] as num).toDouble()
              : null),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'rating_average': ratingAverage,
      'ratings_count': ratingsCount,
      'completed_trips_count': completedTripsCount,
      'late_trips_count': lateTripsCount,
      'punctuality_percentage': punctualityPercentage,
      'current_month_distance_km': currentMonthDistanceKm,
    };
  }
}
