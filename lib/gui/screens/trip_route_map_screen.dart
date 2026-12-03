import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../model/trip.dart';
import '../../model/trip_details.dart';

class TripRouteMapScreen extends StatefulWidget {
  final Trip trip;

  const TripRouteMapScreen({
    super.key,
    required this.trip,
  });

  @override
  State<TripRouteMapScreen> createState() => _TripRouteMapScreenState();
}

class _TripRouteMapScreenState extends State<TripRouteMapScreen> {
  final Completer<GoogleMapController> _controllerCompleter = Completer();
  Position? _driverPosition;
  Set<Polyline> _polylines = {};
  Set<Marker> _markers = {};
  bool _boundsAdjusted = false;

  @override
  void initState() {
    super.initState();
    _buildMapData();
    _fetchDriverPosition();
  }

  Future<void> _fetchDriverPosition() async {
    try {
      final pos = await Geolocator.getLastKnownPosition();
      if (pos != null && mounted) {
        setState(() {
          _driverPosition = pos;
          _buildMapData();
        });
      }
      final currentPos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 4),
      );
      if (mounted) {
        setState(() {
          _driverPosition = currentPos;
          _buildMapData();
        });
      }
    } catch (_) {
      // Driver GPS position is optional for preview
    }
  }

  void _buildMapData() {
    final polylines = <Polyline>{};
    final markers = <Marker>{};
    final List<LatLng> allPoints = [];

    // 1. Build Polylines from officialRoutePath or stop points
    final rawPath = widget.trip.officialRoutePath;
    if (rawPath != null && rawPath.isNotEmpty) {
      final pathPoints = rawPath.map((p) => LatLng(p.lat, p.lng)).toList();
      allPoints.addAll(pathPoints);
      polylines.add(
        Polyline(
          polylineId: const PolylineId('official_trip_route'),
          color: const Color(0xFF0052FF),
          width: 5,
          points: pathPoints,
        ),
      );
    }

    // 2. Build Stop Markers
    final stops = widget.trip.plannedTripDetail;
    if (stops != null && stops.isNotEmpty) {
      final stopPoints = <LatLng>[];
      int nextStopIndex = -1;

      for (int i = 0; i < stops.length; i++) {
        final detail = stops[i];
        if (detail is TripDetails &&
            detail.actualTimeStamp == null &&
            !detail.isSkipped &&
            nextStopIndex == -1) {
          nextStopIndex = i;
        }
      }
      if (nextStopIndex == -1) nextStopIndex = 0;

      for (int i = 0; i < stops.length; i++) {
        final detail = stops[i];
        if (detail is TripDetails && detail.stop != null) {
          final lat = double.tryParse(detail.stop!.lat ?? '');
          final lng = double.tryParse(detail.stop!.lng ?? '');
          if (lat != null && lng != null) {
            final latLng = LatLng(lat, lng);
            stopPoints.add(latLng);
            allPoints.add(latLng);

            final isNextStop = (i == nextStopIndex);
            final isFirst = (i == 0);
            final isLast = (i == stops.length - 1);
            final isSkipped = detail.isSkipped;
            final isVisited = (detail.actualTimeStamp != null && !isSkipped);

            final markerHue = isSkipped
                ? BitmapDescriptor.hueYellow
                : (isVisited
                    ? BitmapDescriptor.hueGreen
                    : (isNextStop
                        ? BitmapDescriptor.hueOrange
                        : (isFirst
                            ? BitmapDescriptor.hueBlue
                            : (isLast ? BitmapDescriptor.hueRed : BitmapDescriptor.hueViolet))));

            markers.add(
              Marker(
                markerId: MarkerId('stop_${detail.stop!.id}_$i'),
                position: latLng,
                icon: BitmapDescriptor.defaultMarkerWithHue(markerHue),
                infoWindow: InfoWindow(
                  title: "${i + 1}. ${detail.stop!.name ?? ''}",
                  snippet: isSkipped
                      ? "تم التخطي (تعذر الوصول)"
                      : (isVisited
                          ? "تمت الزيارة"
                          : (isNextStop ? "المحطة التالية المتوقعة" : (detail.plannedTimeStamp ?? ''))),
                ),
              ),
            );
          }
        }
      }

      // If officialRoutePath was absent, connect stops with polyline
      if (polylines.isEmpty && stopPoints.length >= 2) {
        polylines.add(
          Polyline(
            polylineId: const PolylineId('stops_direct_route'),
            color: const Color(0xFF0052FF),
            width: 4,
            points: stopPoints,
          ),
        );
      }
    }

    // 3. Driver current location marker if available
    if (_driverPosition != null) {
      final driverLatLng = LatLng(_driverPosition!.latitude, _driverPosition!.longitude);
      allPoints.add(driverLatLng);
      markers.add(
        Marker(
          markerId: const MarkerId('driver_current_pos'),
          position: driverLatLng,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueCyan),
          infoWindow: const InfoWindow(
            title: "موقع السائق الحالي",
          ),
          zIndex: 99,
        ),
      );
    }

    setState(() {
      _polylines = polylines;
      _markers = markers;
    });

    if (!_boundsAdjusted && allPoints.isNotEmpty) {
      _adjustCamera(allPoints);
    }
  }

  Future<void> _adjustCamera(List<LatLng> points) async {
    if (points.isEmpty) return;
    try {
      final controller = await _controllerCompleter.future;
      double minLat = points.first.latitude;
      double maxLat = points.first.latitude;
      double minLng = points.first.longitude;
      double maxLng = points.first.longitude;

      for (final p in points) {
        if (p.latitude < minLat) minLat = p.latitude;
        if (p.latitude > maxLat) maxLat = p.latitude;
        if (p.longitude < minLng) minLng = p.longitude;
        if (p.longitude > maxLng) maxLng = p.longitude;
      }

      final bounds = LatLngBounds(
        southwest: LatLng(minLat, minLng),
        northeast: LatLng(maxLat, maxLng),
      );

      _boundsAdjusted = true;
      await controller.animateCamera(CameraUpdate.newLatLngBounds(bounds, 60));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final localeStr = Localizations.localeOf(context).languageCode;
    final isArabic = localeStr == 'ar';

    final stops = widget.trip.plannedTripDetail;
    final startName = (stops != null && stops.isNotEmpty) ? stops.first.stop?.name ?? "--" : "--";
    final endName = (stops != null && stops.isNotEmpty) ? stops.last.stop?.name ?? "--" : "--";
    final stopsCount = stops?.length ?? 0;

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0.5,
          centerTitle: true,
          leading: IconButton(
            icon: Icon(
              isArabic ? Icons.arrow_forward_ios_rounded : Icons.arrow_back_ios_new_rounded,
              color: const Color(0xFF082C69),
              size: 20.w,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            isArabic ? "خريطة مسار الرحلة" : "Route Map Preview",
            style: TextStyle(
              color: const Color(0xFF082C69),
              fontWeight: FontWeight.bold,
              fontSize: 17.sp,
              fontFamily: 'Cairo',
            ),
          ),
        ),
        body: Stack(
          children: [
            GoogleMap(
              initialCameraPosition: const CameraPosition(
                target: LatLng(30.0444, 31.2357), // Cairo fallback
                zoom: 12,
              ),
              polylines: _polylines,
              markers: _markers,
              myLocationEnabled: true,
              myLocationButtonEnabled: true,
              mapToolbarEnabled: false,
              zoomControlsEnabled: false,
              onMapCreated: (controller) {
                if (!_controllerCompleter.isCompleted) {
                  _controllerCompleter.complete(controller);
                }
                _buildMapData();
              },
            ),

            // Route Summary Bottom Card (Route preview only)
            Positioned(
              bottom: 16.h,
              left: 16.w,
              right: 16.w,
              child: SafeArea(
                child: Container(
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16.r),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.12),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.alt_route_rounded, color: const Color(0xFF0052FF), size: 20.sp),
                              SizedBox(width: 8.w),
                              Text(
                                isArabic ? "مسار الرحلة" : "Trip Route",
                                style: TextStyle(
                                  color: const Color(0xFF082C69),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15.sp,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(8.r),
                            ),
                            child: Text(
                              "$stopsCount ${isArabic ? "محطات" : "stops"}",
                              style: TextStyle(
                                color: const Color(0xFF0052FF),
                                fontSize: 12.sp,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 10.h),
                      Divider(color: const Color(0xFFE2E8F0), height: 1.h),
                      SizedBox(height: 10.h),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isArabic ? "نقطة البداية" : "Start",
                                  style: TextStyle(color: const Color(0xFF64748B), fontSize: 11.sp, fontFamily: 'Cairo'),
                                ),
                                Text(
                                  startName,
                                  style: TextStyle(
                                    color: const Color(0xFF082C69),
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'Cairo',
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 10.w),
                            child: Icon(
                              isArabic ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                              color: const Color(0xFFF5A114),
                              size: 18.sp,
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  isArabic ? "الوجهة" : "Destination",
                                  style: TextStyle(color: const Color(0xFF64748B), fontSize: 11.sp, fontFamily: 'Cairo'),
                                ),
                                Text(
                                  endName,
                                  style: TextStyle(
                                    color: const Color(0xFF082C69),
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'Cairo',
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
