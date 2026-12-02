enum ServiceType { towing, repairCenter, spareParts }

String serviceTypeToString(ServiceType type) {
  switch (type) {
    case ServiceType.towing:
      return 'towing';
    case ServiceType.repairCenter:
      return 'repair_center';
    case ServiceType.spareParts:
      return 'spare_parts';
  }
}

ServiceType stringToServiceType(String str) {
  switch (str) {
    case 'towing':
      return ServiceType.towing;
    case 'repair_center':
      return ServiceType.repairCenter;
    case 'spare_parts':
      return ServiceType.spareParts;
    default:
      return ServiceType.towing;
  }
}

class ServiceItem {
  final int id;
  final ServiceType serviceType;
  final String title;
  final String description;
  final String? imageUrl;
  final String? phone;
  final String? whatsapp;
  final String? location;
  final String? workingHours;
  final double? rating;
  final bool isActive;
  final bool isComingSoon;

  ServiceItem({
    required this.id,
    required this.serviceType,
    required this.title,
    required this.description,
    this.imageUrl,
    this.phone,
    this.whatsapp,
    this.location,
    this.workingHours,
    this.rating,
    this.isActive = true,
    this.isComingSoon = false,
  });

  factory ServiceItem.fromJson(Map<String, dynamic> json) {
    return ServiceItem(
      id: json['id'] as int,
      serviceType: stringToServiceType(json['service_type'] as String),
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      imageUrl: json['image'],
      phone: json['phone'],
      whatsapp: json['whatsapp'],
      location: json['location'] ?? json['address'],
      workingHours: json['working_hours'],
      rating: (json['rating'] != null) ? double.tryParse(json['rating'].toString()) : null,
      isActive: json['is_active'] ?? true,
      isComingSoon: json['is_coming_soon'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'service_type': serviceTypeToString(serviceType),
      'title': title,
      'description': description,
      'image': imageUrl,
      'phone': phone,
      'whatsapp': whatsapp,
      'location': location,
      'working_hours': workingHours,
      'rating': rating,
      'is_active': isActive,
      'is_coming_soon': isComingSoon,
    };
  }

  static List<ServiceItem> get dummyServices => [
    // Towing Services
    ServiceItem(
      id: 1,
      serviceType: ServiceType.towing,
      title: "ونش إنقاذ سريع",
      description: "خدمة إنقاذ سريعة على مدار 24 ساعة للسيارات المعطلة والحوادث.",
      imageUrl: "https://images.unsplash.com/photo-1563720223185-11003d516935?w=400",
      phone: "055 123 4567",
      location: "الرياض - طريق الملك فهد",
    ),
    ServiceItem(
      id: 2,
      serviceType: ServiceType.towing,
      title: "ونش الطريق الذهبي",
      description: "نقل آمن وسريع للمركبة إلى وجهتك في أي وقت.",
      imageUrl: "https://images.unsplash.com/photo-1619642751034-765dfdf7c58e?w=400",
      phone: "050 987 6543",
      location: "جدة - طريق الحرمين",
    ),
    ServiceItem(
      id: 3,
      serviceType: ServiceType.towing,
      title: "ونش النجدة الفورية",
      description: "إنقاذ سريع واستجابة فورية لسحب وتأمين السيارات.",
      imageUrl: "https://images.unsplash.com/photo-1601584115197-04ecc0da31d7?w=400",
      phone: "054 111 2222",
      location: "الدمام - طريق الملك فهد",
    ),
    ServiceItem(
      id: 4,
      serviceType: ServiceType.towing,
      title: "ونش الأمان السريع",
      description: "سحب آمن وسرعة استجابة على مدار الساعة مع فريق محترف.",
      imageUrl: "https://images.unsplash.com/photo-1586864387967-d02ef85d93e8?w=400",
      phone: "056 333 4444",
      location: "مكة - العزيزية",
    ),

    // Repair Centers
    ServiceItem(
      id: 5,
      serviceType: ServiceType.repairCenter,
      title: "مركز صيانة النخبة",
      description: "إصلاح وصيانة جميع أنواع السيارات بأحدث الأجهزة وفريق فني متخصص لضمان أفضل جودة لمستويات الأمان.",
      imageUrl: "https://images.unsplash.com/photo-1486006920555-c77dce18193b?w=800",
      phone: "011 234 5678",
      whatsapp: "011 234 5678",
      location: "الجيزة - شارع البحر الأعظم أمام محطة التعاون",
      workingHours: "يومياً 8:00 ص - 10:00 م\nالجمعة حتى 8:00 م",
      rating: 4.6,
    ),
  ];
}
