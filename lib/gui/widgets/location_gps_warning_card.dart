import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../../gui/languages/l10n/app_localizations.dart';
import '../../view_models/this_application_view_model.dart';

class LocationGpsWarningCard extends StatelessWidget {
  const LocationGpsWarningCard({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<ThisApplicationViewModel>(
      builder: (context, vm, child) {
        if (!vm.isGpsBlocked) {
          return const SizedBox.shrink();
        }

        final loc = AppLocalizations.of(context);
        final bool isServiceDisabled = !vm.isLocationServiceEnabled;

        final titleText = loc?.locationRequiredForTrip ??
            (isServiceDisabled ? "خدمة الموقع معطلة" : "تشغيل الموقع مطلوب لاستمرار الرحلة");
        final descText = loc?.locationRequiredForTripDesc ??
            "يجب تشغيل الموقع للحفاظ على تتبع الرحلة بشكل صحيح.";

        return Container(
          width: double.infinity,
          margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1010), // Dark warning red accent background
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: Colors.redAccent.shade400,
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.redAccent.withOpacity(0.2),
                blurRadius: 10,
                offset: const Offset(0, 4),
              )
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(8.w),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.shade400.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.location_off_rounded,
                      color: Colors.redAccent.shade400,
                      size: 24.w,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Text(
                      titleText,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.refresh_rounded, color: Colors.white70, size: 20.w),
                    tooltip: loc?.retryButton ?? "إعادة المحاولة",
                    onPressed: () {
                      vm.checkLocationAndPermissionStatus(requestIfDenied: true);
                    },
                  )
                ],
              ),
              SizedBox(height: 8.h),
              Text(
                descText,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.85),
                  fontSize: 12.sp,
                  height: 1.4,
                  fontFamily: 'Cairo',
                ),
              ),
              SizedBox(height: 14.h),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent.shade400,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(vertical: 10.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                      ),
                      onPressed: () async {
                        if (isServiceDisabled) {
                          await Geolocator.openLocationSettings();
                        } else {
                          await Geolocator.openAppSettings();
                        }
                        vm.checkLocationAndPermissionStatus(requestIfDenied: true);
                      },
                      icon: Icon(
                        isServiceDisabled ? Icons.location_on : Icons.settings,
                        size: 16.w,
                      ),
                      label: Text(
                        isServiceDisabled
                            ? (loc?.enableLocation ?? "تشغيل الموقع")
                            : (loc?.openSettings ?? "فتح الإعدادات"),
                        style: TextStyle(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  ),
                  if (isServiceDisabled) ...[
                    SizedBox(width: 10.w),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(color: Colors.white.withOpacity(0.4)),
                          padding: EdgeInsets.symmetric(vertical: 10.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                        ),
                        onPressed: () async {
                          await Geolocator.openAppSettings();
                          vm.checkLocationAndPermissionStatus(requestIfDenied: true);
                        },
                        icon: Icon(Icons.settings, size: 16.w, color: Colors.white),
                        label: Text(
                          loc?.openSettings ?? "فتح الإعدادات",
                          style: TextStyle(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
