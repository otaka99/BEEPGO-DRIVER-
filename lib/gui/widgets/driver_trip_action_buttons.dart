import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../model/trip.dart';
import '../../utils/time_utils.dart';
import '../../utils/navigation_launcher_helper.dart';
import '../../utils/trip_start_button_resolver.dart';

enum DriverActionState {
  navigation,
  startMoving,
  lateStartRequest,
  lateStartExpired,
  disabledBeforeWindow,
}

class DriverTripActionButtons extends StatefulWidget {
  final Trip trip;
  final String tripStatus;
  final VoidCallback onStartTrip;
  final VoidCallback onEnterNavigation;
  final VoidCallback onViewMap;
  final VoidCallback onLateStartRequested;
  final VoidCallback? onOpenGoogleMaps;
  final VoidCallback? onNavigateToFirstStop;

  const DriverTripActionButtons({
    super.key,
    required this.trip,
    required this.tripStatus,
    required this.onStartTrip,
    required this.onEnterNavigation,
    required this.onViewMap,
    required this.onLateStartRequested,
    this.onOpenGoogleMaps,
    this.onNavigateToFirstStop,
  });

  @override
  State<DriverTripActionButtons> createState() => _DriverTripActionButtonsState();
}

class _DriverTripActionButtonsState extends State<DriverTripActionButtons> {
  Timer? _timer;
  DriverActionState _actionState = DriverActionState.disabledBeforeWindow;
  String _countdownText = "";
  int _movementWindowMinutes = 30;

  @override
  void initState() {
    super.initState();
    _evaluateState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) _evaluateState();
    });
  }

  @override
  void didUpdateWidget(covariant DriverTripActionButtons oldWidget) {
    super.didUpdateWidget(oldWidget);
    _evaluateState();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _evaluateState() {
    final now = TimeUtils.egyptNow();
    final resolved = TripStartButtonResolver.resolve(
      trip: widget.trip,
      now: now,
      tripStatus: widget.tripStatus,
      isArabic: true,
    );

    DriverActionState nextState;
    switch (resolved.kind) {
      case ResolvedStartButtonKind.navigation:
        nextState = DriverActionState.navigation;
        break;
      case ResolvedStartButtonKind.startMoving:
        nextState = DriverActionState.startMoving;
        break;
      case ResolvedStartButtonKind.lateStartRequest:
      case ResolvedStartButtonKind.lateStartPending:
        nextState = DriverActionState.lateStartRequest;
        break;
      case ResolvedStartButtonKind.lateStartExpired:
        nextState = DriverActionState.lateStartExpired;
        break;
      case ResolvedStartButtonKind.disabledBeforeWindow:
        nextState = DriverActionState.disabledBeforeWindow;
        break;
    }

    setState(() {
      _actionState = nextState;
      _countdownText = resolved.subtitle;
      _movementWindowMinutes = resolved.movementWindowMinutes;
    });
  }

  @override
  Widget build(BuildContext context) {
    final localeStr = Localizations.localeOf(context).languageCode;
    final isArabic = localeStr == 'ar';
    final showPreTripStartNav = _actionState != DriverActionState.navigation &&
        widget.onNavigateToFirstStop != null &&
        NavigationLauncherHelper.canLaunchPreTripToFirstStop(widget.trip);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. Primary Action Button
        _buildPrimaryButton(isArabic),

        // 1b. Pre-Trip Navigation to Starting Stop (D-36)
        if (showPreTripStartNav) ...[
          SizedBox(height: 10.h),
          _buildPreTripNavigateButton(isArabic),
        ],

        SizedBox(height: 10.h),

        // 2. Secondary Button: "عرض الخريطة"
        _buildSecondaryMapButton(isArabic),
      ],
    );
  }

  Widget _buildPreTripNavigateButton(bool isArabic) {
    return SizedBox(
      width: double.infinity,
      height: 48.h,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          backgroundColor: const Color(0xFFF0FDF4),
          side: const BorderSide(color: Color(0xFF16A34A), width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14.r),
          ),
          padding: EdgeInsets.symmetric(horizontal: 16.w),
        ),
        onPressed: widget.onNavigateToFirstStop,
        icon: Icon(Icons.directions_rounded, size: 19.w, color: const Color(0xFF15803D)),
        label: Text(
          isArabic ? "روح لنقطة البداية" : "Navigate to Starting Stop",
          style: TextStyle(
            color: const Color(0xFF15803D),
            fontSize: 15.sp,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
        ),
      ),
    );
  }

  Widget _buildPrimaryButton(bool isArabic) {
    switch (_actionState) {
      case DriverActionState.navigation:
        return Column(
          children: [
            SizedBox(
              width: double.infinity,
              height: 50.h,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF5A114),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14.r),
                  ),
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                ),
                onPressed: widget.onEnterNavigation,
                icon: Icon(Icons.navigation_rounded, size: 20.w, color: Colors.white),
                label: Text(
                  isArabic ? "الملاحة داخل التطبيق" : "In-App Navigation",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ),
            if (widget.onOpenGoogleMaps != null) ...[
              SizedBox(height: 8.h),
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: const Color(0xFFF0FDF4),
                    side: const BorderSide(color: Color(0xFF16A34A), width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14.r),
                    ),
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                  ),
                  onPressed: widget.onOpenGoogleMaps,
                  icon: Icon(Icons.near_me_rounded, size: 18.w, color: const Color(0xFF16A34A)),
                  label: Text(
                    isArabic ? "فتح في Google Maps" : "Open in Google Maps",
                    style: TextStyle(
                      color: const Color(0xFF16A34A),
                      fontSize: 15.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ),
            ],
          ],
        );

      case DriverActionState.startMoving:
        return SizedBox(
          width: double.infinity,
          height: 50.h,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF5A114),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14.r),
              ),
              padding: EdgeInsets.symmetric(horizontal: 16.w),
            ),
            onPressed: widget.onStartTrip,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  isArabic ? "بدء التحرك" : "Start Moving",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
                SizedBox(width: 8.w),
                Icon(
                  isArabic ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                  size: 20.w,
                  color: Colors.white,
                ),
              ],
            ),
          ),
        );

      case DriverActionState.lateStartRequest:
        final isPending = _countdownText == "قيد المراجعة";
        final isRejected = _countdownText == "مرفوض";
        return SizedBox(
          width: double.infinity,
          height: 50.h,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: isPending
                  ? const Color(0xFF94A3B8)
                  : (isRejected ? const Color(0xFFDC2626) : const Color(0xFFEA580C)),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14.r),
              ),
              padding: EdgeInsets.symmetric(horizontal: 16.w),
            ),
            onPressed: isPending ? null : widget.onLateStartRequested,
            icon: Icon(
              isRejected ? Icons.error_outline_rounded : Icons.warning_amber_rounded,
              size: 20.w,
              color: Colors.white,
            ),
            label: Text(
              isPending
                  ? (isArabic ? "طلب بدء متأخر (قيد المراجعة)" : "Late Start Request (Pending)")
                  : (isRejected
                      ? (isArabic ? "تم الرفض - إعادة طلب بدء متأخر" : "Rejected - Retry Late Start")
                      : (isArabic ? "طلب بدء متأخر" : "Request Late Start")),
              style: TextStyle(
                color: Colors.white,
                fontSize: 15.sp,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
            ),
          ),
        );

      case DriverActionState.lateStartExpired:
        return SizedBox(
          width: double.infinity,
          height: 50.h,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE2E8F0),
              foregroundColor: const Color(0xFF94A3B8),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14.r),
              ),
              padding: EdgeInsets.symmetric(horizontal: 16.w),
            ),
            onPressed: null,
            icon: Icon(Icons.timer_off_outlined, size: 18.w, color: const Color(0xFF94A3B8)),
            label: Text(
              isArabic ? "انتهت مهلة طلب البدء المتأخر" : "Late start window closed",
              style: TextStyle(
                color: const Color(0xFF64748B),
                fontSize: 14.sp,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
            ),
          ),
        );

      case DriverActionState.disabledBeforeWindow:
        return SizedBox(
          width: double.infinity,
          height: 50.h,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE2E8F0),
              foregroundColor: const Color(0xFF94A3B8),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14.r),
              ),
              padding: EdgeInsets.symmetric(horizontal: 16.w),
            ),
            onPressed: null,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock_clock_rounded, size: 18.w, color: const Color(0xFF94A3B8)),
                SizedBox(width: 8.w),
                Flexible(child: Text(
                  _countdownText.isNotEmpty
                      ? (isArabic ? "متاح للبدء بعد $_countdownText" : "Available in $_countdownText")
                      : (isArabic
                          ? "متاح قبل الرحلة بـ $_movementWindowMinutes دقيقة"
                          : "Available ${_movementWindowMinutes}m before trip"),
                  style: TextStyle(
                    color: const Color(0xFF64748B),
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                )),
              ],
            ),
          ),
        );
    }
  }

  Widget _buildSecondaryMapButton(bool isArabic) {
    return SizedBox(
      width: double.infinity,
      height: 48.h,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          side: const BorderSide(color: Color(0xFF082C69), width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14.r),
          ),
          padding: EdgeInsets.symmetric(horizontal: 16.w),
        ),
        onPressed: widget.onViewMap,
        icon: Icon(Icons.map_outlined, size: 18.w, color: const Color(0xFF082C69)),
        label: Text(
          isArabic ? "عرض الخريطة" : "View Map",
          style: TextStyle(
            color: const Color(0xFF082C69),
            fontSize: 15.sp,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
        ),
      ),
    );
  }
}
