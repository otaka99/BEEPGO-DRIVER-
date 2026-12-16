import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_driver/model/trip.dart';
import 'package:beepgo_driver/utils/time_utils.dart';
import 'package:beepgo_driver/utils/trip_start_button_resolver.dart';

enum TripActionType {
  startMoving,
  lateStartRequest,
  navigation,
  disabled,
}

class TripActionCountdownButton extends StatefulWidget {
  final Trip trip;
  final String status;
  final VoidCallback? onPressed;
  final VoidCallback? onLateStartRequested;

  const TripActionCountdownButton({
    super.key,
    required this.trip,
    required this.status,
    this.onPressed,
    this.onLateStartRequested,
  });

  @override
  State<TripActionCountdownButton> createState() => _TripActionCountdownButtonState();
}

class _TripActionCountdownButtonState extends State<TripActionCountdownButton> {
  Timer? _timer;
  String _countdownText = "";
  bool _isEnabled = false;
  String _buttonLabel = "";
  Color _themeColor = const Color(0xFF0052FF);
  TripActionType _actionType = TripActionType.disabled;

  @override
  void initState() {
    super.initState();
    _updateButtonState();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        _updateButtonState();
      }
    });
  }

  @override
  void didUpdateWidget(covariant TripActionCountdownButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateButtonState();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _updateButtonState() {
    final now = TimeUtils.egyptNow();

    final isMovementStarted = widget.trip.movementStartedAt != null ||
        widget.trip.startedAt != null ||
        widget.status == 'moving_to_stop';

    // 1. AFTER START MOVEMENT -> BUTTON BECOMES NAVIGATION [ الملاحة ]
    if (isMovementStarted) {
      setState(() {
        _actionType = TripActionType.navigation;
        _isEnabled = widget.onPressed != null;
        _buttonLabel = "الملاحة";
        _themeColor = const Color(0xFF00C853);

        if (widget.trip.firstStopArrivalDeadline != null) {
          final diff = widget.trip.firstStopArrivalDeadline!.difference(now);
          if (diff.isNegative) {
            _countdownText = "00:00";
          } else {
            final mins = diff.inMinutes.toString().padLeft(2, '0');
            final secs = (diff.inSeconds % 60).toString().padLeft(2, '0');
            _countdownText = "$mins:$secs";
          }
        } else {
          _countdownText = "نشطة";
        }
      });
      return;
    }

    // 2. BEFORE MOVEMENT START -> DP-2 AUTHORITATIVE RESOLVER (WITH 30-MIN LEGACY FALLBACK)
    final resolved = TripStartButtonResolver.resolve(
      trip: widget.trip,
      now: now,
      tripStatus: widget.status,
      isArabic: true,
    );

    setState(() {
      switch (resolved.kind) {
        case ResolvedStartButtonKind.startMoving:
          _actionType = TripActionType.startMoving;
          _isEnabled = widget.onPressed != null;
          _buttonLabel = resolved.label;
          _countdownText = resolved.subtitle;
          _themeColor = const Color(0xFF0052FF);
          break;
        case ResolvedStartButtonKind.lateStartPending:
          _actionType = TripActionType.disabled;
          _isEnabled = false;
          _buttonLabel = "طلب بدء متأخر";
          _countdownText = "قيد المراجعة";
          _themeColor = Colors.orange;
          break;
        case ResolvedStartButtonKind.lateStartExpired:
          _actionType = TripActionType.disabled;
          _isEnabled = false;
          _buttonLabel = "انتهت مهلة طلب البدء المتأخر";
          _countdownText = "";
          _themeColor = const Color(0xFF94A3B8);
          break;
        case ResolvedStartButtonKind.lateStartRequest:
          _actionType = TripActionType.lateStartRequest;
          _isEnabled = widget.onLateStartRequested != null;
          _buttonLabel = "طلب بدء متأخر";
          _countdownText = resolved.isRejectedRetry ? "تم الرفض" : "الوقت مضى";
          _themeColor = resolved.isRejectedRetry ? Colors.red : const Color(0xFFFF9F1C);
          break;
        case ResolvedStartButtonKind.disabledBeforeWindow:
          _actionType = TripActionType.disabled;
          _isEnabled = false;
          _buttonLabel = "بدء التحرك";
          _countdownText = resolved.subtitle.isNotEmpty
              ? "متاح بعد ${resolved.subtitle}"
              : "متاح قبل الرحلة بـ ${resolved.movementWindowMinutes} دقيقة";
          _themeColor = const Color(0xFF94A3B8);
          break;
        case ResolvedStartButtonKind.navigation:
          _actionType = TripActionType.navigation;
          _isEnabled = widget.onPressed != null;
          _buttonLabel = "الملاحة";
          _countdownText = "نشطة";
          _themeColor = const Color(0xFF00C853);
          break;
      }
    });
  }

  void _handleButtonPress() {
    switch (_actionType) {
      case TripActionType.startMoving:
        widget.onPressed?.call();
        break;
      case TripActionType.lateStartRequest:
        widget.onLateStartRequested?.call();
        break;
      case TripActionType.navigation:
        widget.onPressed?.call();
        break;
      case TripActionType.disabled:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final dividerColor = _isEnabled ? Colors.white.withOpacity(0.3) : const Color(0xFFCBD5E1);
    final textThemeColor = _isEnabled ? Colors.white : const Color(0xFF94A3B8);
    final timerThemeColor = _isEnabled ? const Color(0xFFFFD166) : const Color(0xFF94A3B8);

    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: _isEnabled ? _themeColor : const Color(0xFFF1F5F9),
        disabledBackgroundColor: const Color(0xFFF1F5F9),
        minimumSize: Size(double.infinity, 50.h),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.r),
        ),
        elevation: 0,
        padding: EdgeInsets.symmetric(horizontal: 12.w),
      ),
      onPressed: _isEnabled ? _handleButtonPress : null,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Container(
                alignment: Alignment.center,
                child: Text(
                  _buttonLabel,
                  style: TextStyle(
                    color: textThemeColor,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ),
            if (_countdownText.isNotEmpty) ...[
              Container(
                width: 1.w,
                height: 24.h,
                color: dividerColor,
              ),
              Expanded(
                flex: 2,
                child: Container(
                  alignment: Alignment.center,
                  child: Text(
                    _countdownText,
                    style: TextStyle(
                      color: timerThemeColor,
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
