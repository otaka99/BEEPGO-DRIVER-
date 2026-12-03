
class Setting{
  String? currencyCode;
  bool? otpRequired;
  int? distanceToStopToMarkArrived;

    Setting({
    this.currencyCode,
    this.otpRequired,
    this.distanceToStopToMarkArrived,
    });

    Map<String, dynamic> toJson() {
        return {
            'currency_code': currencyCode,
          'otp_required': otpRequired,
          'distance_to_stop_to_mark_arrived': distanceToStopToMarkArrived
        };
    }

    static Setting fromJson(json) {
        return Setting(
            currencyCode: json['currency_code'],
          otpRequired: json['otp_required'] != null ? (json['otp_required'] == 1
              ? true
              : false) : false,
          distanceToStopToMarkArrived: json['distance_to_stop_to_mark_arrived'] != null ? int.tryParse(json['distance_to_stop_to_mark_arrived'].toString()) : null,
        );
    }

}
