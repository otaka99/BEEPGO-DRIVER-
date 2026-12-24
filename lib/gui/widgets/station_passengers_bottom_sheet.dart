import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:beepgo_driver/model/passenger_manifest.dart';
import 'package:beepgo_driver/utils/app_theme.dart';
import 'package:beepgo_driver/utils/station_workflow_helper.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'station_passengers_widget.dart';

/// D-26 Interactive draggable/expandable/collapsible Bottom Sheet overlay
/// hosted above the live navigation map without tearing down the navigation session.
class StationPassengersBottomSheet extends StatefulWidget {
  final int plannedTripId;
  final String stopName;
  final bool isFinalStop;
  final int waitingSecondsLeft;
  final bool? canDepartOverride;
  final List<Map<String, dynamic>> departBlockers;
  final bool isDeparting;
  final bool isExplicitDeparture;
  final VoidCallback? onContinueTrip;
  final VoidCallback? onEndTrip;
  final VoidCallback? onCollapseDismiss;
  final bool initiallyExpanded;

  const StationPassengersBottomSheet({
    super.key,
    required this.plannedTripId,
    required this.stopName,
    this.isFinalStop = false,
    this.waitingSecondsLeft = 0,
    this.canDepartOverride,
    this.departBlockers = const [],
    this.isDeparting = false,
    this.isExplicitDeparture = false,
    this.onContinueTrip,
    this.onEndTrip,
    this.onCollapseDismiss,
    this.initiallyExpanded = false,
  });

  @override
  State<StationPassengersBottomSheet> createState() =>
      _StationPassengersBottomSheetState();
}

class _StationPassengersBottomSheetState
    extends State<StationPassengersBottomSheet> {
  static const double _collapsedSize = 0.28;
  static const double _mediumSize = 0.50;
  static const double _expandedSize = 0.86;

  final DraggableScrollableController _sheetController =
      DraggableScrollableController();
  bool _isExpanded = false;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.initiallyExpanded;
  }

  @override
  void dispose() {
    _sheetController.dispose();
    super.dispose();
  }

  void _toggleExpandCollapse() {
    final target = _isExpanded ? _collapsedSize : _expandedSize;
    if (_sheetController.isAttached) {
      _sheetController.animateTo(
        target,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
    setState(() {
      _isExpanded = !_isExpanded;
    });
  }

  void _expandToWork() {
    if (_sheetController.isAttached) {
      _sheetController.animateTo(
        _expandedSize,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
    setState(() {
      _isExpanded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = Provider.of<ThisApplicationViewModel>(context);
    final manifest = vm.activeManifest;
    final summary = manifest?.summary ?? PassengerManifestSummary.empty();
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final resolvedStopName = (manifest?.stop?.name.isNotEmpty ?? false)
        ? manifest!.stop!.name
        : widget.stopName;
    final step = resolveStationWorkflowStep(summary);

    final mins = (widget.waitingSecondsLeft ~/ 60).toString().padLeft(2, '0');
    final secs = (widget.waitingSecondsLeft % 60).toString().padLeft(2, '0');

    final double initialSize =
        widget.initiallyExpanded ? _expandedSize : _mediumSize;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: DraggableScrollableSheet(
        controller: _sheetController,
        initialChildSize: initialSize,
        minChildSize: _collapsedSize,
        maxChildSize: _expandedSize,
        snap: true,
        snapSizes: const [_collapsedSize, _mediumSize, _expandedSize],
        builder: (context, scrollController) {
          return Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 18,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.max,
              children: [
                // Persistent Draggable / Collapsed Summary Header
                GestureDetector(
                  onTap: _toggleExpandCollapse,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 8.h),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 44.w,
                            height: 4.h,
                            decoration: BoxDecoration(
                              color: const Color(0xFFCBD5E1),
                              borderRadius: BorderRadius.circular(2.r),
                            ),
                          ),
                        ),
                        SizedBox(height: 8.h),
                        Row(
                          children: [
                            Icon(
                              Icons.location_on_rounded,
                              color: const Color(0xFFF5A114),
                              size: 20.sp,
                            ),
                            SizedBox(width: 6.w),
                            Expanded(
                              child: Text(
                                resolvedStopName.isNotEmpty
                                    ? resolvedStopName
                                    : (isArabic ? 'المحطة الحالية' : 'Current Stop'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppTheme.beepgoDarkNavy,
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ),
                            if (!widget.isFinalStop &&
                                widget.waitingSecondsLeft > 0) ...[
                              Container(
                                padding: EdgeInsets.symmetric(
                                    horizontal: 8.w, vertical: 3.h),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF4E5),
                                  borderRadius: BorderRadius.circular(8.r),
                                  border: Border.all(
                                      color: const Color(0xFFF5A114)),
                                ),
                                child: Text(
                                  "$mins:$secs",
                                  style: TextStyle(
                                    color: const Color(0xFFF5A114),
                                    fontSize: 12.sp,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ),
                              SizedBox(width: 6.w),
                            ],
                            IconButton(
                              key: const ValueKey('sheet_expand_toggle'),
                              constraints: const BoxConstraints(),
                              padding: EdgeInsets.all(4.w),
                              onPressed: _toggleExpandCollapse,
                              icon: Icon(
                                _isExpanded
                                    ? Icons.keyboard_arrow_down_rounded
                                    : Icons.keyboard_arrow_up_rounded,
                                color: AppTheme.beepgoDarkNavy,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 6.h),
                        // Compact critical action/status bar always visible even when collapsed
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _collapsedStatusLine(step, summary, isArabic),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: const Color(0xFF475569),
                                  fontSize: 11.5.sp,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ),
                            SizedBox(width: 8.w),
                            _buildQuickCollapsedActionButton(
                              summary: summary,
                              isArabic: isArabic,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
                // Expandable Scrollable Station Workflow Content
                Expanded(
                  child: SingleChildScrollView(
                    controller: scrollController,
                    padding: EdgeInsets.fromLTRB(12.w, 10.h, 12.w, 18.h),
                    child: StationPassengersWidget(
                      plannedTripId: widget.plannedTripId,
                      compactHeader: true,
                      canDepartOverride: widget.isFinalStop ? null : widget.canDepartOverride,
                      departBlockers: widget.departBlockers,
                      waitWindowSecondsRemaining: widget.waitingSecondsLeft,
                      isDeparting: widget.isDeparting,
                      onContinueTrip: widget.isFinalStop
                          ? widget.onEndTrip
                          : widget.onContinueTrip,
                      continueButtonLabel: widget.isFinalStop
                          ? (isArabic ? 'إنهاء الرحلة' : 'End Trip')
                          : (widget.isExplicitDeparture
                              ? (isArabic ? 'تأكيد المغادرة' : 'Confirm Departure')
                              : (isArabic
                                  ? 'المتابعة للمحطة التالية'
                                  : 'Continue to Next Stop')),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _collapsedStatusLine(
    StationWorkflowStep step,
    PassengerManifestSummary summary,
    bool isArabic,
  ) {
    switch (step) {
      case StationWorkflowStep.alighting:
        return isArabic
            ? '١ النزول (${summary.actualAlighted}/${summary.expectedAlighting}) — متبقي ${summary.alightingPendingCount}'
            : '1 Alighting (${summary.actualAlighted}/${summary.expectedAlighting})';
      case StationWorkflowStep.boarding:
        return isArabic
            ? '٢ الصعود (ركب ${summary.actualBoarded}/${summary.expectedBoarding})'
            : '2 Boarding (${summary.actualBoarded}/${summary.expectedBoarding})';
      case StationWorkflowStep.depart:
        return isArabic
            ? '٣ جاهز للمغادرة (${summary.actualBoarded}/${summary.expectedBoarding})'
            : '3 Ready to depart';
    }
  }

  Widget _buildQuickCollapsedActionButton({
    required PassengerManifestSummary summary,
    required bool isArabic,
  }) {
    final bool effectiveCanDepart = widget.isFinalStop
        ? summary.canDepartStation
        : (widget.canDepartOverride ?? summary.canDepartStation);
    if (effectiveCanDepart) {
      final VoidCallback? action = widget.isDeparting
          ? null
          : (widget.isFinalStop ? widget.onEndTrip : widget.onContinueTrip);
      return ElevatedButton(
        key: const ValueKey('sheet_quick_depart_btn'),
        onPressed: action,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.gold,
          disabledBackgroundColor: AppTheme.gold.withValues(alpha: 0.55),
          foregroundColor: Colors.white,
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.r),
          ),
          elevation: 0,
        ),
        child: widget.isDeparting
            ? SizedBox(
                width: 14.w,
                height: 14.w,
                child: const CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(
                widget.isFinalStop
                    ? (isArabic ? 'إنهاء الرحلة' : 'End Trip')
                    : (widget.isExplicitDeparture
                        ? (isArabic ? 'تأكيد المغادرة' : 'Depart')
                        : (isArabic ? 'متابعة' : 'Continue')),
                style: TextStyle(
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo',
                ),
              ),
      );
    }

    return OutlinedButton(
      key: const ValueKey('sheet_quick_review_btn'),
      onPressed: _expandToWork,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppTheme.beepgoDarkNavy,
        side: const BorderSide(color: AppTheme.beepgoDarkNavy, width: 1.2),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.r),
        ),
      ),
      child: Text(
        isArabic ? 'عرض الركاب' : 'Passengers',
        style: TextStyle(
          fontSize: 11.5.sp,
          fontWeight: FontWeight.bold,
          fontFamily: 'Cairo',
        ),
      ),
    );
  }
}
