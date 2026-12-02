class DriverWalletSummary {
  final int? walletId;
  final double? balance;
  final double? totalEarnings;
  final double? totalCashCollected;
  final double? totalPaid;
  final double? totalPending;
  final String? currency;
  final String? preferredPaymentMethod;

  DriverWalletSummary({
    this.walletId,
    this.balance,
    this.totalEarnings,
    this.totalCashCollected,
    this.totalPaid,
    this.totalPending,
    this.currency,
    this.preferredPaymentMethod,
  });

  factory DriverWalletSummary.fromJson(Map<String, dynamic> json) {
    return DriverWalletSummary(
      walletId: json['wallet_id'] != null ? int.tryParse(json['wallet_id'].toString()) : null,
      balance: json['current_balance'] != null 
          ? double.tryParse(json['current_balance'].toString()) 
          : (json['wallet_balance'] != null ? double.tryParse(json['wallet_balance'].toString()) : 0.0),
      totalEarnings: json['total_earned'] != null ? double.tryParse(json['total_earned'].toString()) : 0.0,
      totalPaid: json['total_withdrawn'] != null ? double.tryParse(json['total_withdrawn'].toString()) : 0.0,
      totalCashCollected: json['total_cash_collected'] != null ? double.tryParse(json['total_cash_collected'].toString()) : 0.0,
      totalPending: json['total_pending'] != null ? double.tryParse(json['total_pending'].toString()) : 0.0,
      currency: json['currency'] ?? json['currency_code'] ?? 'EGP',
      preferredPaymentMethod: json['preferred_payment_method']?.toString(),
    );
  }
}
