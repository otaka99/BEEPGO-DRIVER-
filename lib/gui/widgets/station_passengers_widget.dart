import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:beepgo_driver/utils/app_theme.dart';
import 'package:beepgo_driver/utils/station_workflow_helper.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:beepgo_driver/model/passenger_manifest.dart';
import '../languages/l10n/app_localizations.dart';
import 'no_show_bottom_sheet.dart';

class StationPassengersWidget extends StatelessWidget {
  final int plannedTripId;
  final bool compactHeader;
  final VoidCallback? onContinueTrip;
  final String? continueButtonLabel;
  final bool? canDepartOverride;
  final List<Map<String, dynamic>> departBlockers;
  final int waitWindowSecondsRemaining;
  final bool isDeparting;

  const StationPassengersWidget({
    super.key,
    required this.plannedTripId,
    this.compactHeader = false,
    this.onContinueTrip,
    this.continueButtonLabel,
    this.canDepartOverride,
    this.departBlockers = const [],
    this.waitWindowSecondsRemaining = 0,
    this.isDeparting = false,
  });

  @override
  Widget build(BuildContext context) {
    final vm = Provider.of<ThisApplicationViewModel>(context);
    final l10n = AppLocalizations.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final manifest = vm.activeManifest;

    if (vm.manifestLoadingState.inLoading() && manifest == null) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(20.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            const CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(AppTheme.beepgoDarkNavy),
            ),
            SizedBox(height: 12.h),
            Text(
              isArabic ? "جاري تحميل ركاب المحطة..." : "Loading station passengers...",
              style: TextStyle(
                color: AppTheme.normalGrey,
                fontSize: 13.sp,
                fontFamily: 'Cairo',
              ),
            ),
          ],
        ),
      );
    }

    if (vm.manifestLoadingState.loadError != null && manifest == null) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            Icon(Icons.wifi_off_rounded, color: AppTheme.normalGrey, size: 32.sp),
            SizedBox(height: 8.h),
            Text(
              vm.manifestLoadingState.error ?? (isArabic ? "تعذر تحميل بيان ركاب المحطة" : "Could not load station passengers"),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.beepgoDarkNavy,
                fontSize: 13.sp,
                fontFamily: 'Cairo',
              ),
            ),
            SizedBox(height: 12.h),
            OutlinedButton.icon(
              onPressed: () => vm.fetchPassengerManifest(plannedTripId),
              icon: const Icon(Icons.refresh, size: 16),
              label: Text(isArabic ? "إعادة المحاولة" : "Retry", style: const TextStyle(fontFamily: 'Cairo')),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.beepgoDarkNavy,
                side: const BorderSide(color: AppTheme.beepgoDarkNavy, width: 1.5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
              ),
            ),
          ],
        ),
      );
    }

    if (manifest == null) {
      return const SizedBox.shrink();
    }

    final stopName = manifest.stop?.name ?? '';
    final summary = manifest.summary;
    final alightingPassengers = manifest.alightingPassengers;
    final passengers = manifest.passengers;
    final activeStep = resolveStationWorkflowStep(summary);
    final bool hasAlightingStep =
        alightingPassengers.isNotEmpty || summary.expectedAlighting > 0;
    final bool hasBoardingStep =
        passengers.isNotEmpty || summary.expectedBoarding > 0;
    final bool alightingCompleted = summary.alightingPendingCount == 0 && hasAlightingStep;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: EdgeInsets.all(16.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header Summary Row
          if (!compactHeader) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n?.stationPassengers ?? (isArabic ? 'ركاب المحطة' : 'Station Passengers'),
                        style: TextStyle(
                          color: AppTheme.beepgoDarkNavy,
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                      if (stopName.isNotEmpty) ...[
                        SizedBox(height: 2.h),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.location_on_outlined, size: 14.sp, color: const Color(0xFFF5A114)),
                            SizedBox(width: 4.w),
                            Flexible(
                              child: Text(
                                stopName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: const Color(0xFFF5A114),
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => vm.fetchPassengerManifest(plannedTripId, force: true),
                  icon: const Icon(Icons.refresh, color: AppTheme.beepgoDarkNavy, size: 20),
                  tooltip: isArabic ? "تحديث" : "Refresh",
                ),
              ],
            ),
            SizedBox(height: 10.h),
          ],

          // 2. Canonical D-09 Expected vs Actual Counts Summary Card
          _buildCanonicalCountsCard(summary, isArabic),
          SizedBox(height: 10.h),

          // 3. D-25 Stepper Indicator (Alighting -> Boarding -> Depart)
          _buildWorkflowStepsHeader(
            activeStep: activeStep,
            hasAlightingStep: hasAlightingStep,
            hasBoardingStep: hasBoardingStep,
            isArabic: isArabic,
          ),
          SizedBox(height: 12.h),

          // 4. Status Summary Badges Row
          Wrap(
            spacing: 8.w,
            runSpacing: 6.h,
            children: [
              _buildSummaryBadge(
                label: "${summary.pendingCount} ${l10n?.pending ?? (isArabic ? 'معلق' : 'Pending')}",
                bgColor: const Color(0xFFFFF4E5),
                textColor: const Color(0xFFF5A114),
              ),
              _buildSummaryBadge(
                label: "${summary.boardedCount} ${l10n?.boarded ?? (isArabic ? 'صعد' : 'Boarded')}",
                bgColor: const Color(0xFFE8F8F0),
                textColor: const Color(0xFF16A34A),
              ),
              _buildSummaryBadge(
                label: "${summary.noShowCount} ${l10n?.noShow ?? (isArabic ? 'لم يحضر' : 'No-Show')}",
                bgColor: const Color(0xFFFEF2F2),
                textColor: const Color(0xFFDC2626),
              ),
              if (summary.uncollectedCashCount > 0)
                _buildSummaryBadge(
                  label: isArabic
                      ? "${summary.uncollectedCashCount} تحصيل نقدي معلق"
                      : "${summary.uncollectedCashCount} Cash Due",
                  bgColor: const Color(0xFFFFF4E5),
                  textColor: const Color(0xFFF5A114),
                ),
            ],
          ),
          if (summary.pendingCashTotal > 0) ...[
            SizedBox(height: 10.h),
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF4E5),
                borderRadius: BorderRadius.circular(10.r),
                border: Border.all(color: const Color(0xFFF5A114).withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  Icon(Icons.payments_outlined, color: const Color(0xFFF5A114), size: 18.sp),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      formatStationPendingCashBanner(
                        summary.pendingCashTotal,
                        currency: summary.currency,
                      ),
                      style: TextStyle(
                        color: const Color(0xFF082C69),
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          SizedBox(height: 14.h),

          // 5. STEP 1 — ALIGHTING SECTION (D-25: skipped automatically if 0 alighting)
          if (hasAlightingStep) ...[
            _buildAlightingSection(
              context: context,
              vm: vm,
              manifest: manifest,
              alightingPassengers: alightingPassengers,
              summary: summary,
              isCompleted: alightingCompleted,
              isArabic: isArabic,
            ),
            SizedBox(height: 14.h),
          ],

          // 6. STEP 2 — BOARDING SECTION (auto-skipped if 0 boarding when alighting exists)
          if (hasBoardingStep || !hasAlightingStep) ...[
            if (activeStep == StationWorkflowStep.alighting && passengers.isNotEmpty)
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.lock_clock_outlined, color: const Color(0xFF64748B), size: 18.sp),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Text(
                        isArabic
                            ? "الخطوة ٢: ركاب الصعود (${passengers.length}) — يرجى تأكيد نزول الركاب أولاً"
                            : "Step 2: Boarding Passengers (${passengers.length}) — Complete alighting first",
                        style: TextStyle(
                          color: const Color(0xFF475569),
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else if (passengers.isNotEmpty || !hasAlightingStep)
              _buildBoardingSection(
                context: context,
                vm: vm,
                passengers: passengers,
                isArabic: isArabic,
              ),
          ],

          // 7. STEP 3 — Station Departure / Blocker Status Banner (D-18, D-25 & DP-1)
          SizedBox(height: 14.h),
          _buildStationDepartureStatusBanner(summary, isArabic),
          if (onContinueTrip != null) ...[
            SizedBox(height: 12.h),
            Builder(
              builder: (_) {
                final bool effectiveCanDepart = canDepartOverride ?? summary.canDepartStation;
                final bool buttonEnabled = effectiveCanDepart && !isDeparting;
                return SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    key: const ValueKey('station_depart_btn'),
                    onPressed: buttonEnabled ? onContinueTrip : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.gold,
                      disabledBackgroundColor: const Color(0xFFE2E8F0),
                      padding: EdgeInsets.symmetric(vertical: 13.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14.r),
                      ),
                      elevation: 0,
                    ),
                    icon: isDeparting
                        ? SizedBox(
                            width: 16.sp,
                            height: 16.sp,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            effectiveCanDepart ? Icons.arrow_forward_rounded : Icons.lock_outline_rounded,
                            color: effectiveCanDepart ? Colors.white : const Color(0xFF64748B),
                            size: 18.sp,
                          ),
                    label: Text(
                      continueButtonLabel ??
                          (isArabic ? "تأكيد المغادرة" : "Confirm Departure"),
                      style: TextStyle(
                        color: effectiveCanDepart ? Colors.white : const Color(0xFF64748B),
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCanonicalCountsCard(PassengerManifestSummary summary, bool isArabic) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.login_rounded, size: 15.sp, color: const Color(0xFF16A34A)),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  formatBoardingCountsSummary(summary, isArabic: isArabic),
                  style: TextStyle(
                    color: AppTheme.beepgoDarkNavy,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 4.h),
          Row(
            children: [
              Icon(Icons.logout_rounded, size: 15.sp, color: AppTheme.beepgoDarkNavy),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  formatAlightingCountsSummary(summary, isArabic: isArabic),
                  style: TextStyle(
                    color: AppTheme.beepgoDarkNavy,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWorkflowStepsHeader({
    required StationWorkflowStep activeStep,
    required bool hasAlightingStep,
    required bool hasBoardingStep,
    required bool isArabic,
  }) {
    final steps = <Widget>[];
    if (hasAlightingStep) {
      final bool isActive = activeStep == StationWorkflowStep.alighting;
      final bool isDone = activeStep != StationWorkflowStep.alighting;
      steps.add(_buildStepChip(
        label: isArabic ? '١ النزول' : '1 Alight',
        isActive: isActive,
        isDone: isDone,
      ));
    }
    if (hasBoardingStep || !hasAlightingStep) {
      final bool isActive = activeStep == StationWorkflowStep.boarding;
      final bool isDone = activeStep == StationWorkflowStep.depart;
      final prefix = hasAlightingStep ? (isArabic ? '٢ ' : '2 ') : (isArabic ? '١ ' : '1 ');
      steps.add(_buildStepChip(
        label: '$prefix${isArabic ? 'الصعود' : 'Board'}',
        isActive: isActive,
        isDone: isDone,
      ));
    }
    final departNum = (hasAlightingStep && (hasBoardingStep || !hasAlightingStep))
        ? (isArabic ? '٣ ' : '3 ')
        : (isArabic ? '٢ ' : '2 ');
    steps.add(_buildStepChip(
      label: '$departNum${isArabic ? 'المغادرة' : 'Depart'}',
      isActive: activeStep == StationWorkflowStep.depart,
      isDone: false,
    ));

    return Wrap(
      spacing: 6.w,
      runSpacing: 6.h,
      children: steps,
    );
  }

  Widget _buildStepChip({
    required String label,
    required bool isActive,
    required bool isDone,
  }) {
    final Color bg = isActive
        ? AppTheme.beepgoDarkNavy
        : (isDone ? const Color(0xFFE8F8F0) : const Color(0xFFF1F5F9));
    final Color fg = isActive
        ? Colors.white
        : (isDone ? const Color(0xFF16A34A) : const Color(0xFF64748B));

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isDone) ...[
            Icon(Icons.check_circle, size: 13.sp, color: fg),
            SizedBox(width: 4.w),
          ],
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 11.sp,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlightingSection({
    required BuildContext context,
    required ThisApplicationViewModel vm,
    required PassengerManifest manifest,
    required List<AlightingPassengerItem> alightingPassengers,
    required PassengerManifestSummary summary,
    required bool isCompleted,
    required bool isArabic,
  }) {
    final stopId = manifest.stop?.id ?? 0;
    final bulkKey = '$plannedTripId:$stopId';
    final isBulkLoading = vm.bulkAlightingStopKeys.contains(bulkKey);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(
          color: isCompleted ? const Color(0xFF16A34A).withValues(alpha: 0.4) : AppTheme.beepgoDarkNavy.withValues(alpha: 0.25),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14.r),
        child: Container(
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(
                color: isCompleted ? const Color(0xFF16A34A) : AppTheme.beepgoDarkNavy,
                width: 4.w,
              ),
            ),
          ),
          padding: EdgeInsets.all(14.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(6.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF1F6),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Icon(
                      Icons.directions_walk_rounded,
                      color: AppTheme.beepgoDarkNavy,
                      size: 18.sp,
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      isArabic ? "ركاب النزول أولاً" : "Alighting Passengers First",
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
                  if (summary.canBulkAlight && stopId > 0) ...[
                    SizedBox(width: 8.w),
                    TextButton(
                      onPressed: isBulkLoading
                          ? null
                          : () => vm.bulkMarkPassengersAlighted(plannedTripId, stopId),
                      style: TextButton.styleFrom(
                        backgroundColor: const Color(0xFFEEF1F6),
                        foregroundColor: AppTheme.beepgoDarkNavy,
                        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
                      ),
                      child: isBulkLoading
                          ? SizedBox(
                              width: 14.w,
                              height: 14.w,
                              child: const CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              isArabic ? "تم نزول الكل" : "Alight All",
                              style: TextStyle(
                                fontSize: 11.5.sp,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo',
                              ),
                            ),
                    ),
                  ],
                ],
              ),
              SizedBox(height: 10.h),
              if (alightingPassengers.isEmpty)
                Text(
                  isArabic
                      ? "تم التعامل مع جميع ركاب النزول في هذه المحطة (${summary.actualAlighted}/${summary.expectedAlighting})"
                      : "All alighting passengers handled (${summary.actualAlighted}/${summary.expectedAlighting})",
                  style: TextStyle(
                    color: const Color(0xFF475569),
                    fontSize: 12.sp,
                    fontFamily: 'Cairo',
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: alightingPassengers.length,
                  separatorBuilder: (_, __) => SizedBox(height: 8.h),
                  itemBuilder: (ctx, idx) {
                    final item = alightingPassengers[idx];
                    return _buildAlightingItem(vm, item, isArabic);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAlightingItem(
    ThisApplicationViewModel vm,
    AlightingPassengerItem item,
    bool isArabic,
  ) {
    final isItemLoading = vm.passengerActionLoadingIds.contains(item.reservationId);
    final isAlighted = item.alightingStatus == 'alighted';
    final customerName = item.customer.name.isNotEmpty
        ? item.customer.name
        : (isArabic ? "راكب" : "Passenger");

    return Container(
      padding: EdgeInsets.all(10.w),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16.r,
            backgroundColor: AppTheme.beepgoDarkNavy.withValues(alpha: 0.08),
            child: Icon(Icons.person_outline_rounded, size: 18.sp, color: AppTheme.beepgoDarkNavy),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  customerName,
                  style: TextStyle(
                    color: AppTheme.beepgoDarkNavy,
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
                if (item.ticketNumber != null && item.ticketNumber!.isNotEmpty)
                  Text(
                    "#${item.ticketNumber}",
                    style: TextStyle(
                      color: const Color(0xFF64748B),
                      fontSize: 11.sp,
                      fontFamily: 'Cairo',
                    ),
                  ),
                if (item.isChild || item.infantCount > 0) ...[
                  SizedBox(height: 4.h),
                  Wrap(
                    spacing: 6.w,
                    runSpacing: 4.h,
                    children: _buildRiderBadges(item.isChild, item.infantCount, isArabic),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(width: 8.w),
          if (isItemLoading)
            SizedBox(
              width: 24.w,
              height: 24.w,
              child: const CircularProgressIndicator(strokeWidth: 2),
            )
          else if (isAlighted)
            Container(
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F8F0),
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_circle, color: const Color(0xFF16A34A), size: 15.sp),
                  SizedBox(width: 4.w),
                  Text(
                    isArabic ? "تم النزول" : "Alighted",
                    style: TextStyle(
                      color: const Color(0xFF16A34A),
                      fontSize: 11.5.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ],
              ),
            )
          else
            ElevatedButton(
              onPressed: () => vm.markPassengerAlighted(item.reservationId, plannedTripId),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.gold,
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                elevation: 0,
              ),
              child: Text(
                isArabic ? "تم النزول" : "Confirm Alight",
                style: TextStyle(
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBoardingSection({
    required BuildContext context,
    required ThisApplicationViewModel vm,
    required List<PassengerManifestItem> passengers,
    required bool isArabic,
  }) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14.r),
        child: Container(
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(
                color: const Color(0xFF16A34A),
                width: 4.w,
              ),
            ),
          ),
          padding: EdgeInsets.all(14.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Boarding Header
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(6.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F8F0),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Icon(
                      Icons.person_add_alt_1_rounded,
                      color: const Color(0xFF16A34A),
                      size: 18.sp,
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      isArabic ? "ركاب الصعود" : "Boarding Passengers",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: const Color(0xFF16A34A),
                        fontSize: 15.sp,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F8F0),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Text(
                      "${passengers.length} ${isArabic ? "ركاب" : "passengers"}",
                      style: TextStyle(
                        color: const Color(0xFF16A34A),
                        fontSize: 11.sp,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 12.h),

              if (passengers.isEmpty)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 16.h),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(
                          Icons.check_circle_outline_rounded,
                          size: 32.sp,
                          color: const Color(0xFF16A34A).withValues(alpha: 0.6),
                        ),
                        SizedBox(height: 6.h),
                        Text(
                          isArabic
                              ? "لا يوجد ركاب صعود في هذه المحطة"
                              : "No boarding passengers at this stop",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppTheme.beepgoDarkNavy,
                            fontSize: 13.sp,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: passengers.length,
                  separatorBuilder: (ctx, idx) => SizedBox(height: 10.h),
                  itemBuilder: (ctx, idx) {
                    final passengerItem = passengers[idx];
                    return _buildPassengerItem(context, vm, passengerItem, isArabic);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStationDepartureStatusBanner(PassengerManifestSummary summary, bool isArabic) {
    final blocker = StationBlockerSummary.fromManifestSummary(summary);
    final bool effectiveCanDepart = canDepartOverride ?? summary.canDepartStation;
    final bool hasServerBlockers = departBlockers.isNotEmpty;

    if (!blocker.isStopBlocker && effectiveCanDepart && !hasServerBlockers) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: const Color(0xFFE8F8F0),
          borderRadius: BorderRadius.circular(10.r),
          border: Border.all(color: const Color(0xFF16A34A).withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(Icons.check_circle_outline_rounded, color: const Color(0xFF16A34A), size: 18.sp),
            SizedBox(width: 8.w),
            Expanded(
              child: Text(
                isArabic
                    ? "تم استكمال متطلبات هذه المحطة ويمكنك تأكيد المغادرة للمحطة التالية"
                    : "Station requirements completed. Ready to depart.",
                style: TextStyle(
                  color: const Color(0xFF16A34A),
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
          ],
        ),
      );
    }

    final displayReasons = <StationBlockerReason>[...blocker.reasons];
    if (displayReasons.isEmpty && hasServerBlockers) {
      for (final b in departBlockers) {
        final code = b['code']?.toString() ?? 'STOP_DEPART_BLOCKED';
        final msg = b['message']?.toString() ??
            (code == 'STOP_WAIT_WINDOW_ACTIVE'
                ? 'انتظر انتهاء مهلة المحطة قبل المغادرة'
                : 'يرجى استكمال متطلبات المحطة قبل المغادرة');
        displayReasons.add(StationBlockerReason(code: code, message: msg));
      }
    } else if (displayReasons.isEmpty && !effectiveCanDepart && waitWindowSecondsRemaining > 0) {
      final mins = (waitWindowSecondsRemaining ~/ 60).toString().padLeft(2, '0');
      final secs = (waitWindowSecondsRemaining % 60).toString().padLeft(2, '0');
      displayReasons.add(
        StationBlockerReason(
          code: 'STOP_WAIT_WINDOW_ACTIVE',
          message: isArabic
              ? 'متبقي $mins:$secs من مهلة انتظار المحطة'
              : 'Wait window active ($mins:$secs remaining)',
        ),
      );
    }

    final hasCashBlocker = blocker.hasCashCollectionPending;
    final Color accentColor = hasCashBlocker ? const Color(0xFFDC2626) : const Color(0xFFF5A114);
    final Color bgColor = hasCashBlocker ? const Color(0xFFFEF2F2) : const Color(0xFFFFF4E5);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: accentColor.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: displayReasons.map((reason) {
          final isCash = reason.code == StationBlockerSummary.codeCashCollectionPending;
          return Padding(
            padding: EdgeInsets.symmetric(vertical: 2.h),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isCash ? Icons.payments_outlined : Icons.warning_amber_rounded,
                  color: accentColor,
                  size: 18.sp,
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    reason.message,
                    style: TextStyle(
                      color: AppTheme.beepgoDarkNavy,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSummaryBadge({
    required String label,
    required Color bgColor,
    required Color textColor,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontSize: 12.sp,
          fontWeight: FontWeight.bold,
          fontFamily: 'Cairo',
        ),
      ),
    );
  }

  Widget _buildPassengerItem(
    BuildContext context,
    ThisApplicationViewModel vm,
    PassengerManifestItem item,
    bool isArabic,
  ) {
    final isItemLoading = vm.passengerActionLoadingIds.contains(item.reservationId);
    final status = item.boardingStatus;
    final customerName = item.customer.name.isNotEmpty ? item.customer.name : (isArabic ? "راكب" : "Passenger");

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Avatar
              CircleAvatar(
                radius: 18.r,
                backgroundColor: AppTheme.beepgoDarkNavy.withValues(alpha: 0.08),
                backgroundImage: (item.customer.avatarUrl != null && item.customer.avatarUrl!.isNotEmpty)
                    ? CachedNetworkImageProvider(item.customer.avatarUrl!)
                    : null,
                child: (item.customer.avatarUrl == null || item.customer.avatarUrl!.isEmpty)
                    ? Icon(Icons.person_rounded, size: 20.sp, color: AppTheme.beepgoDarkNavy)
                    : null,
              ),
              SizedBox(width: 10.w),

              // Customer Name + Metadata Row
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customerName,
                      style: TextStyle(
                        color: AppTheme.beepgoDarkNavy,
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    if (item.pickupStopName != null || item.destinationStopName != null) ...[
                      SizedBox(height: 2.h),
                      Text(
                        "${item.pickupStopName ?? '—'} → ${item.destinationStopName ?? '—'}",
                        style: TextStyle(
                          color: const Color(0xFF64748B),
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.w500,
                          fontFamily: 'Cairo',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    SizedBox(height: 4.h),
                    Wrap(
                      spacing: 6.w,
                      runSpacing: 4.h,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        // Ticket Number (Real data only)
                        if (item.ticketNumber != null && item.ticketNumber!.isNotEmpty)
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE2E8F0),
                              borderRadius: BorderRadius.circular(6.r),
                            ),
                            child: Text(
                              "#${item.ticketNumber}",
                              style: TextStyle(
                                color: const Color(0xFF475569),
                                fontSize: 11.sp,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),

                        _buildPaymentBadge(item.payment, isArabic),
                        ..._buildRiderBadges(item.isChild, item.infantCount, isArabic),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),

              // Trailing Status / Action Control
              if (isItemLoading)
                SizedBox(
                  width: 26.w,
                  height: 26.w,
                  child: const CircularProgressIndicator(
                    strokeWidth: 2.2,
                    valueColor: AlwaysStoppedAnimation<Color>(AppTheme.beepgoDarkNavy),
                  ),
                )
              else if (status == 'boarded' || status == 'dropped_off')
                Container(
                  width: 28.w,
                  height: 28.w,
                  decoration: const BoxDecoration(
                    color: Color(0xFF16A34A),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_rounded, color: Colors.white, size: 18),
                )
              else if (status == 'no_show')
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(6.r),
                  ),
                  child: Text(
                    item.noShowInfo?.reasonCode == 'customer_not_present'
                        ? (isArabic ? 'لم يحضر' : 'Absent')
                        : const {'animal', 'extra_passenger', 'excess_baggage', 'payment_refused'}.contains(item.noShowInfo?.reasonCode)
                            ? (isArabic ? 'رفض الصعود' : 'Boarding refused')
                            : (isArabic ? 'لم يصعد' : 'Did not board'),
                    style: TextStyle(
                      color: const Color(0xFFDC2626),
                      fontSize: 11.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                )
              else ...[
                // Pending State: Checkbox to board + No-Show button
                InkWell(
                  onTap: () {
                    vm.markPassengerBoarded(item.reservationId, plannedTripId);
                  },
                  borderRadius: BorderRadius.circular(14.r),
                  child: Container(
                    width: 28.w,
                    height: 28.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFF94A3B8), width: 2),
                      color: Colors.white,
                    ),
                  ),
                ),
                if (item.actions.canMarkNoShow) ...[
                  SizedBox(width: 8.w),
                  InkWell(
                    onTap: () async {
                      final result = await NoShowBottomSheet.show(
                        context,
                        passengerName: customerName,
                        noShowAvailableAt: item.noShowAvailableAtDateTime,
                      );
                      if (result != null) {
                        vm.markPassengerNoShow(
                          item.reservationId,
                          plannedTripId,
                          result['reason_code']!,
                          result['reason_text'],
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(6.r),
                    child: Padding(
                      padding: EdgeInsets.all(4.w),
                      child: Icon(
                        Icons.person_off_outlined,
                        color: const Color(0xFFDC2626),
                        size: 20.sp,
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),

          // No-show reason label (D-29)
          if (status == 'no_show' && item.noShowInfo != null) ...[
            Builder(
              builder: (_) {
                final reasonDisplay =
                    resolveNoShowReasonDisplay(item.noShowInfo, isArabic: isArabic);
                if (reasonDisplay.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: EdgeInsets.only(top: 6.h),
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Text(
                      isArabic ? "السبب: $reasonDisplay" : "Reason: $reasonDisplay",
                      style: TextStyle(
                        color: const Color(0xFFDC2626),
                        fontSize: 11.5.sp,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                );
              },
            ),
          ],

          // Real Cash Collection Action (if canCollectCash and not already collected / no_show)
          if (item.actions.canCollectCash && !item.payment.cashCollected && status != 'no_show') ...[
            SizedBox(height: 10.h),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isItemLoading
                    ? null
                    : () {
                        vm.collectPassengerCash(item.reservationId, plannedTripId);
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.gold,
                  disabledBackgroundColor: const Color(0xFF94A3B8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                  padding: EdgeInsets.symmetric(vertical: 8.h),
                  elevation: 0,
                ),
                icon: const Icon(Icons.point_of_sale_outlined, color: Colors.white, size: 16),
                label: Text(
                  isArabic
                      ? "${status == 'pending' ? 'تأكيد الصعود والتحصيل' : 'تأكيد التحصيل'} (${formatStationAmount(item.payment.amountDue, currency: item.payment.currency)})"
                      : "${status == 'pending' ? 'Confirm boarding and collection' : 'Confirm Collection'} (${item.payment.amountDue.toStringAsFixed(0)} EGP)",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Terms section 2 (children): a child (2-11) on this seat, and/or under-2s on the passenger's lap.
  List<Widget> _buildRiderBadges(bool isChild, int infantCount, bool isArabic) {
    Widget badge(IconData icon, String label, Color bg, Color fg) => Container(
          padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(6.r),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 12.sp, color: fg),
              SizedBox(width: 3.w),
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: 11.sp,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Cairo',
                ),
              ),
            ],
          ),
        );

    return [
      if (isChild)
        badge(
          Icons.child_care_rounded,
          isArabic ? "طفل (2–11 سنة)" : "Child (2–11)",
          const Color(0xFFEEF1F6),
          const Color(0xFF082C69),
        ),
      if (infantCount > 0)
        badge(
          Icons.baby_changing_station_rounded,
          isArabic
              ? (infantCount == 1 ? "معه رضيع على الحجر" : "معه $infantCount رضّع على الحجر")
              : (infantCount == 1 ? "Infant on lap" : "$infantCount infants on lap"),
          const Color(0xFFFFF4E5),
          const Color(0xFF082C69),
        ),
    ];
  }

  Widget _buildPaymentBadge(PaymentSemanticInfo payment, bool isArabic) {
    final methodCode = payment.methodCode;
    final type = payment.type.toLowerCase();

    final String label = isArabic
        ? formatPaymentBadgeLabel(payment)
        : ((payment.isCash || methodCode == 1 || type == 'cash')
            ? (payment.cashCollected
                ? "Cash Collected"
                : "Cash — ${payment.amountDue.toStringAsFixed(0)} EGP")
            : (methodCode == 0 || type == 'wallet'
                ? "Wallet"
                : (methodCode == 2 || type == 'subscription'
                    ? "Subscription"
                    : "Paid Online")));

    final Color bg;
    final Color fg;

    if (payment.isCash || methodCode == 1 || type == 'cash') {
      if (payment.cashCollected) {
        bg = const Color(0xFFE8F8F0);
        fg = const Color(0xFF16A34A);
      } else {
        bg = AppTheme.gold;
        fg = Colors.white;
      }
    } else if (methodCode == 0 || type == 'wallet') {
      bg = const Color(0xFFEEF1F6);
      fg = const Color(0xFF082C69);
    } else if (methodCode == 2 || type == 'subscription') {
      bg = const Color(0xFFEEF1F6);
      fg = const Color(0xFF082C69);
    } else {
      bg = const Color(0xFFEEF1F6);
      fg = const Color(0xFF082C69);
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 11.sp,
          fontWeight: FontWeight.bold,
          fontFamily: 'Cairo',
        ),
      ),
    );
  }
}
