class EmergencyReason {
  String? key;
  String? labelAr;
  String? labelEn;

  EmergencyReason({
    this.key,
    this.labelAr,
    this.labelEn,
  });

  String get displayName {
    if (labelAr != null && labelAr!.trim().isNotEmpty) {
      return labelAr!;
    }
    if (labelEn != null && labelEn!.trim().isNotEmpty) {
      return labelEn!;
    }
    return key ?? '';
  }

  factory EmergencyReason.fromJson(dynamic json) {
    if (json == null || json is! Map) {
      return EmergencyReason();
    }

    return EmergencyReason(
      key: json['key']?.toString() ??
          json['id']?.toString() ??
          json['reason']?.toString() ??
          json['code']?.toString(),
      labelAr: json['label_ar']?.toString() ??
          json['labelAr']?.toString() ??
          json['name_ar']?.toString() ??
          json['label']?.toString() ??
          json['name']?.toString() ??
          json['title']?.toString(),
      labelEn: json['label_en']?.toString() ??
          json['labelEn']?.toString() ??
          json['name_en']?.toString() ??
          json['title_en']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'key': key,
      'label_ar': labelAr,
      'label_en': labelEn,
    };
  }
}
