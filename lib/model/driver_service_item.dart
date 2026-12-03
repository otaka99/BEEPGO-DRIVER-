class DriverServiceItem {
  final int id;
  final String serviceType;
  final String title;
  final String description;
  final String? imageUrl;
  final String? phone;
  final String? whatsapp;
  final String? address;
  final String? locationUrl;
  final double? latitude;
  final double? longitude;
  final String? workingHours;
  final double? rating;

  // Runtime / UI fields for Phase 5 (Address resolution, Road Distance, ETA)
  String? resolvedAddress;
  String? roadDistanceText;
  String? etaText;
  double? roadDistanceMeters;
  double? etaDurationSeconds;
  bool isAddressLoading = false;
  bool isRouteLoading = false;
  bool addressFailed = false;
  bool routeFailed = false;

  DriverServiceItem({
    required this.id,
    required this.serviceType,
    required this.title,
    required this.description,
    this.imageUrl,
    this.phone,
    this.whatsapp,
    this.address,
    this.locationUrl,
    this.latitude,
    this.longitude,
    this.workingHours,
    this.rating,
    this.resolvedAddress,
    this.roadDistanceText,
    this.etaText,
    this.roadDistanceMeters,
    this.etaDurationSeconds,
    this.isAddressLoading = false,
    this.isRouteLoading = false,
    this.addressFailed = false,
    this.routeFailed = false,
  });

  factory DriverServiceItem.fromJson(Map<String, dynamic> json) {
    double? parsedRating;
    if (json['rating'] != null) {
      parsedRating = double.tryParse(json['rating'].toString());
    }

    double? parsedLat;
    if (json['latitude'] != null) {
      parsedLat = double.tryParse(json['latitude'].toString());
    }

    double? parsedLng;
    if (json['longitude'] != null) {
      parsedLng = double.tryParse(json['longitude'].toString());
    }

    String? rawImage = json['image_url']?.toString() ?? json['image']?.toString();
    String? parsedImageUrl;
    if (rawImage != null && rawImage.isNotEmpty && rawImage != 'null') {
      if (rawImage.startsWith('http://') || rawImage.startsWith('https://')) {
        if (rawImage.contains('/backend/storage/')) {
          parsedImageUrl = rawImage.replaceFirst('/backend/storage/', '/storage/');
        } else {
          parsedImageUrl = rawImage;
        }
      } else {
        String clean = rawImage.trim();
        if (clean.startsWith('/backend/storage/')) {
          clean = clean.substring(16);
        } else if (clean.startsWith('backend/storage/')) {
          clean = clean.substring(15);
        } else if (clean.startsWith('/storage/')) {
          clean = clean.substring(8);
        } else if (clean.startsWith('storage/')) {
          clean = clean.substring(7);
        }
        if (clean.startsWith('/')) {
          clean = clean.substring(1);
        }
        parsedImageUrl = 'https://beepgo.net/storage/$clean';
      }
    }

    return DriverServiceItem(
      id: json['id'] != null ? int.tryParse(json['id'].toString()) ?? 0 : 0,
      serviceType: json['service_type']?.toString() ?? json['serviceType']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      imageUrl: parsedImageUrl,
      phone: json['phone']?.toString(),
      whatsapp: json['whatsapp']?.toString(),
      address: json['address']?.toString() ?? json['location']?.toString(),
      locationUrl: json['location_url']?.toString() ?? json['locationUrl']?.toString(),
      latitude: parsedLat,
      longitude: parsedLng,
      workingHours: json['working_hours']?.toString() ?? json['workingHours']?.toString(),
      rating: parsedRating,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'service_type': serviceType,
      'title': title,
      'description': description,
      'image_url': imageUrl,
      'phone': phone,
      'whatsapp': whatsapp,
      'address': address,
      'location_url': locationUrl,
      'latitude': latitude,
      'longitude': longitude,
      'working_hours': workingHours,
      'rating': rating,
    };
  }
}
