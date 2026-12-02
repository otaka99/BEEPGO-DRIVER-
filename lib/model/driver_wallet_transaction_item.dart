class DriverWalletTransactionItem {
  final int? id;
  final String type;
  final double? amount;
  final String direction;
  final String status;
  final String description;
  final int? tripId;
  final String? createdAt;

  DriverWalletTransactionItem({
    this.id,
    this.type = '',
    this.amount,
    this.direction = '',
    this.status = '',
    this.description = '',
    this.tripId,
    this.createdAt,
  });

  factory DriverWalletTransactionItem.fromJson(Map<String, dynamic> json) {
    double? parsedAmount;
    if (json['amount'] != null) {
      parsedAmount = double.tryParse(json['amount'].toString());
    }
    return DriverWalletTransactionItem(
      id: json['id'] != null ? int.tryParse(json['id'].toString()) : null,
      type: json['type']?.toString() ?? '',
      amount: parsedAmount,
      direction: json['direction']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      tripId: json['trip_id'] != null 
          ? int.tryParse(json['trip_id'].toString()) 
          : (json['planned_trip_id'] != null ? int.tryParse(json['planned_trip_id'].toString()) : null),
      createdAt: json['created_at']?.toString(),
    );
  }
}
