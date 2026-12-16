import 'package:beepgo_driver/utils/log.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;
import '../utils/config.dart';

class RouteResult {
  final double distanceMeters;
  final double durationSeconds;
  final String distanceText;
  final String etaText;

  RouteResult({
    required this.distanceMeters,
    required this.durationSeconds,
    required this.distanceText,
    required this.etaText,
  });
}

class CachedRouteEntry {
  final RouteResult routeResult;
  final DateTime timestamp;

  CachedRouteEntry({
    required this.routeResult,
    required this.timestamp,
  });

  bool isExpired(Duration ttl) {
    return DateTime.now().difference(timestamp) > ttl;
  }
}

class ServiceLocationManager {
  static final ServiceLocationManager _instance = ServiceLocationManager._internal();
  factory ServiceLocationManager() => _instance;
  ServiceLocationManager._internal();

  // Address Cache & In-flight Deduplication
  final Map<String, String> _addressCache = {};
  final Map<String, Future<String?>> _inFlightAddressRequests = {};

  // Route Cache & In-flight Deduplication
  final Map<String, CachedRouteEntry> _routeCache = {};
  final Map<String, Future<RouteResult?>> _inFlightRouteRequests = {};

  static const Duration _routeCacheTtl = Duration(minutes: 15);

  /// Key generator for address caching
  String _addressKey(double lat, double lng) {
    return "${lat.toStringAsFixed(4)},${lng.toStringAsFixed(4)}";
  }

  /// Key generator for route caching
  String _routeKey(double origLat, double origLng, double destLat, double destLng) {
    return "${origLat.toStringAsFixed(4)},${origLng.toStringAsFixed(4)}->${destLat.toStringAsFixed(4)},${destLng.toStringAsFixed(4)}";
  }

  /// Resolve coordinates into human-readable address with caching & deduplication
  Future<String?> getAddressFromCoordinates(double lat, double lng, {String lang = 'ar'}) async {
    final key = _addressKey(lat, lng);

    if (_addressCache.containsKey(key)) {
      return _addressCache[key];
    }

    if (_inFlightAddressRequests.containsKey(key)) {
      return await _inFlightAddressRequests[key];
    }

    final future = _fetchAddress(lat, lng, lang, key);
    _inFlightAddressRequests[key] = future;

    try {
      final result = await future;
      return result;
    } finally {
      _inFlightAddressRequests.remove(key);
    }
  }

  Future<String?> _fetchAddress(double lat, double lng, String lang, String key) async {
    try {
      try {
        await setLocaleIdentifier(lang);
      } catch (_) {}
      List<Placemark> placemarks = await placemarkFromCoordinates(
        lat,
        lng,
      ).timeout(const Duration(seconds: 8));

      if (placemarks.isNotEmpty) {
        Placemark place = placemarks.first;
        List<String> parts = [];

        if (place.subLocality != null && place.subLocality!.isNotEmpty) {
          parts.add(place.subLocality!);
        } else if (place.locality != null && place.locality!.isNotEmpty) {
          parts.add(place.locality!);
        }

        if (place.subAdministrativeArea != null && place.subAdministrativeArea!.isNotEmpty) {
          if (!parts.contains(place.subAdministrativeArea)) {
            parts.add(place.subAdministrativeArea!);
          }
        } else if (place.administrativeArea != null && place.administrativeArea!.isNotEmpty) {
          if (!parts.contains(place.administrativeArea)) {
            parts.add(place.administrativeArea!);
          }
        }

        if (parts.isEmpty && place.street != null && place.street!.isNotEmpty) {
          parts.add(place.street!);
        }

        String resolved = parts.join('، ');
        if (resolved.isNotEmpty) {
          _addressCache[key] = resolved;
          return resolved;
        }
      }
    } catch (e) {
      if (kDebugMode) {
        logDebug("[ServiceLocationManager] Reverse geocoding error: $e");
      }
    }
    return null;
  }

  /// Calculate real road distance and ETA using Google Directions API
  Future<RouteResult?> getRouteInfo({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
    String lang = 'ar',
  }) async {
    final key = _routeKey(originLat, originLng, destLat, destLng);

    if (_routeCache.containsKey(key)) {
      final cached = _routeCache[key]!;
      if (!cached.isExpired(_routeCacheTtl)) {
        return cached.routeResult;
      } else {
        _routeCache.remove(key);
      }
    }

    if (_inFlightRouteRequests.containsKey(key)) {
      return await _inFlightRouteRequests[key];
    }

    final future = _fetchRouteFromGoogle(originLat, originLng, destLat, destLng, lang, key);
    _inFlightRouteRequests[key] = future;

    try {
      final result = await future;
      return result;
    } finally {
      _inFlightRouteRequests.remove(key);
    }
  }

  Future<RouteResult?> _fetchRouteFromGoogle(
    double originLat,
    double originLng,
    double destLat,
    double destLng,
    String lang,
    String key,
  ) async {
    try {
      final apiKey = Config.googleApikey;
      if (apiKey.isEmpty) {
        return null;
      }

      final url = Uri.parse(
        'https://maps.googleapis.com/maps/api/directions/json'
        '?origin=$originLat,$originLng'
        '&destination=$destLat,$destLng'
        '&key=$apiKey'
        '&language=$lang',
      );

      final response = await http.get(url).timeout(Duration(seconds: Config.timeOut));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'OK' && (data['routes'] as List).isNotEmpty) {
          final leg = data['routes'][0]['legs'][0];
          final distanceMeters = (leg['distance']['value'] as num).toDouble();
          final durationSeconds = (leg['duration']['value'] as num).toDouble();

          final distanceText = formatDistance(distanceMeters, lang: lang);
          final etaText = formatEta(durationSeconds, lang: lang);

          final result = RouteResult(
            distanceMeters: distanceMeters,
            durationSeconds: durationSeconds,
            distanceText: distanceText,
            etaText: etaText,
          );

          _routeCache[key] = CachedRouteEntry(
            routeResult: result,
            timestamp: DateTime.now(),
          );

          return result;
        }
      }
    } catch (e) {
      if (kDebugMode) {
        logDebug("[ServiceLocationManager] Google Directions API error: $e");
      }
    }
    return null;
  }

  /// Format distance meters into clean localized string (e.g. 7.4 كم / 7.4 km)
  String formatDistance(double meters, {String lang = 'ar'}) {
    double km = meters / 1000;
    String kmStr = km.toStringAsFixed(1);
    bool isArabic = lang == 'ar';
    return isArabic ? "$kmStr كم" : "$kmStr km";
  }

  /// Format duration seconds into clean localized ETA string (e.g. الوصول خلال 14 دقيقة / Arrival in 14 min)
  String formatEta(double seconds, {String lang = 'ar'}) {
    int totalMinutes = (seconds / 60).round();
    if (totalMinutes < 1) totalMinutes = 1;

    bool isArabic = lang == 'ar';

    if (totalMinutes < 60) {
      return isArabic
          ? "الوصول خلال $totalMinutes دقيقة"
          : "Arrival in $totalMinutes min";
    } else {
      int hours = totalMinutes ~/ 60;
      int mins = totalMinutes % 60;
      if (mins == 0) {
        return isArabic
            ? "الوصول خلال $hours ساعة"
            : "Arrival in ${hours}h";
      }
      return isArabic
          ? "الوصول خلال $hours ساعة و $mins دقيقة"
          : "Arrival in ${hours}h ${mins}m";
    }
  }

  /// Clear caches on pull-to-refresh or user action if explicitly required
  void clearCache() {
    _addressCache.clear();
    _routeCache.clear();
  }
}
