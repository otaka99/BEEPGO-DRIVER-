import 'package:beepgo_driver/utils/log.dart';
import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_driver/gui/design/bg_design.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:flutter/foundation.dart';
import 'package:fluttertoast/fluttertoast.dart';

import 'package:beepgo_driver/gui/languages/l10n/app_localizations.dart';
import 'package:beepgo_driver/main.dart';
import 'package:beepgo_driver/services/app_cache_service.dart';
import 'package:beepgo_driver/services/service_locator.dart';
import 'package:beepgo_driver/utils/app_theme.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import '../../connection/utils.dart';
import 'wallet_screen.dart';
import 'terms_conditions_screen.dart';
import 'change_password_screen.dart';
import '../widgets/working_status_sheet.dart';
import '../widgets/driver_navy_header.dart';
import 'my_data_screen.dart';
import 'faq_screen.dart';
import 'complaints_and_reports_screen.dart';
import 'help_support_screen.dart';
import 'trip_history_screen.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../utils/config.dart';
import '../../utils/map_auto_hide_prefs.dart';

class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});

  @override
  MoreScreenState createState() => MoreScreenState();
}

class MoreScreenState extends State<MoreScreen> {
  bool isLoading = true;
  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();
  final AppCacheService _cacheService = AppCacheService();
  int? _cacheSizeBytes;

  @override
  void initState() {
    super.initState();
    MapAutoHidePrefs.load(); // shows the saved map hide time in the settings row
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshCacheSize();
      thisAppModel.isUserLoggedIn().then((_) {
        if (mounted) {
          setState(() {
            isLoading = false;
          });
        }
      });
    });
  }

  Future<void> _refreshCacheSize() async {
    final bytes = await _cacheService.sizeBytes();
    if (mounted) {
      setState(() {
        _cacheSizeBytes = bytes;
      });
    }
  }

  Future<void> _confirmAndClearCache(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          title: Text(
            "مسح الملفات المؤقتة",
            style: TextStyle(
              color: AppTheme.beepgoDarkNavy,
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
          ),
          content: Text(
            "هيتم مسح الصور والملفات المؤقتة فقط. بياناتك ورحلاتك مش هتتأثر.",
            style: TextStyle(
              color: BgColors.muted,
              fontSize: 14.sp,
              fontFamily: 'Cairo',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text(
                "إلغاء",
                style: TextStyle(color: BgColors.muted, fontFamily: 'Cairo'),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(
                "مسح",
                style: TextStyle(
                  color: BgColors.navy,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    final bytesBefore = await _cacheService.sizeBytes();
    await _cacheService.clear();
    final formatted = AppCacheService.formatBytes(bytesBefore);

    if (!mounted) return;
    await _refreshCacheSize();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          "تم مسح $formatted",
          style: const TextStyle(fontFamily: 'Cairo'),
        ),
      ),
    );
  }

  final ImagePicker _imagePicker = ImagePicker();

  void _changeProfilePicture(BuildContext context, ThisApplicationViewModel vm) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined, color: AppTheme.beepgoDarkNavy),
                title: const Text('الكاميرا', style: TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Cairo')),
                onTap: () async {
                  Navigator.pop(context);
                  var status = await Permission.camera.status;
                  if (!status.isGranted) {
                    await Permission.camera.request();
                  }
                  String? fileName = await _pickProfileImage(ImageSource.camera);
                  if (fileName != null) {
                    vm.uploadAvatarEndpoint(fileName);
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: AppTheme.beepgoDarkNavy),
                title: const Text('معرض الصور', style: TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Cairo')),
                onTap: () async {
                  Navigator.pop(context);
                  var status = Platform.isAndroid
                      ? await Permission.storage.status
                      : await Permission.photos.status;
                  if (!status.isGranted) {
                    if (Platform.isAndroid) {
                      await Permission.storage.request();
                    } else {
                      await Permission.photos.request();
                    }
                  }
                  String? fileName = await _pickProfileImage(ImageSource.gallery);
                  if (fileName != null) {
                    vm.uploadAvatarEndpoint(fileName);
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<String?> _pickProfileImage(ImageSource source) async {
    try {
      final pickedFile = await _imagePicker.pickImage(
        source: source,
        imageQuality: 50,
      );
      if (pickedFile == null) return null;

      String cow = await _createFolder('driver_documents');
      File file = File(pickedFile.path);
      String fileName = p.basename(file.path);
      File newImage = await file.copy('$cow/$fileName');
      return newImage.path;
    } catch (e) {
      if (kDebugMode) {
        logDebug("Error picking profile image: $e");
      }
      return null;
    }
  }

  Future<String> _createFolder(String cow) async {
    final dir = Directory('${(Platform.isAndroid
        ? await getExternalStorageDirectory()
        : await getApplicationSupportDirectory()
    )!
        .path}/$cow');
    var status = await Permission.storage.status;
    if (!status.isGranted) {
      await Permission.storage.request();
    }
    if ((await dir.exists())) {
      return dir.path;
    } else {
      dir.create();
      return dir.path;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: BgColors.bg,
        body: SafeArea(
              top: false,
              child: isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : Consumer<ThisApplicationViewModel>(
                      builder: (context, vm, child) {
                        return RefreshIndicator(
                          onRefresh: () async {
                            await vm.getDriverDataFromServer();
                          },
                          child: SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.only(bottom: 16.h),
                            child: Column(
                              children: [
                                // Navy header (same look as the other tabs and the customer app); the profile card overlaps it
                                DriverNavyHeader(
                                  bottomPadding: 44,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      DriverHeaderTopBar(
                                        actions: [
                                          BgStatusIndicator(
                                            isActive: vm.isDriverActive(),
                                            onDark: true,
                                            onTap: () {
                                            if (vm.isDriverActive()) {
                                              if (!vm.canGoInactive) {
                                                final msg = vm.inactiveBlockReason ??
                                                    "لا يمكنك تغيير حالتك إلى غير نشط لوجود رحلة مجدولة لك اليوم.";
                                                Fluttertoast.showToast(
                                                  msg: msg,
                                                  toastLength: Toast.LENGTH_LONG,
                                                  gravity: ToastGravity.BOTTOM,
                                                  backgroundColor: BgColors.navy,
                                                  textColor: Colors.white,
                                                );
                                                return;
                                              }
                                              showWorkingStatusBottomSheet(context, vm);
                                            } else {
                                              vm.updateDriverWorkingStatus('active', context: context);
                                            }
                                          },
                                          ),
                                        ],
                                      ),
                                      SizedBox(height: 14.h),
                                      const DriverHeaderTitle(title: "حسابي"),
                                    ],
                                  ),
                                ),
                                // the list is pulled up so the profile card overlaps the navy header
                                Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                                  child: Transform.translate(
                                    offset: Offset(0, -30.h),
                                    child: Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                // 1. Top Profile Card
                                _buildTopProfileCard(context, vm),

                                SizedBox(height: 14.h),

                                // 2. Working Status / Availability Card
                                _buildAvailabilityCard(context, vm),

                                SizedBox(height: 14.h),

                                // 3. Vehicle Summary Card
                                _buildVehicleSummaryCard(context, vm),

                                SizedBox(height: 16.h),

                                // Settings List Card
                                _buildSettingsListCard(context, vm),

                                SizedBox(height: 24.h),

                                // Logout Button
                                _buildLogoutButton(vm),

                                if (vm.isLoggedIn == true || vm.currentUser != null) ...[
                                  SizedBox(height: 12.h),
                                  _buildDeleteAccountButton(context, vm),
                                ],

                                SizedBox(height: 16.h),

                                // App Version Label (from installed package metadata)
                                Consumer<ThisApplicationViewModel>(
                                  builder: (context, vm, _) {
                                    final label = vm.appVersionLabel;
                                    if (label.isNotEmpty) {
                                      return Text(
                                        "الإصدار $label",
                                        style: TextStyle(
                                          color: AppTheme.normalGrey.withValues(alpha: 0.7),
                                          fontSize: 12.sp,
                                          fontFamily: 'Cairo',
                                        ),
                                      );
                                    }
                                    return FutureBuilder<PackageInfo>(
                                      future: PackageInfo.fromPlatform(),
                                      builder: (context, snapshot) {
                                        if (!snapshot.hasData) {
                                          return const SizedBox.shrink();
                                        }
                                        final formatted = ThisApplicationViewModel.formatAppVersionInfo(snapshot.data!);
                                        if (formatted.isEmpty) {
                                          return const SizedBox.shrink();
                                        }
                                        return Text(
                                          "الإصدار $formatted",
                                          style: TextStyle(
                                            color: AppTheme.normalGrey.withValues(alpha: 0.7),
                                            fontSize: 12.sp,
                                            fontFamily: 'Cairo',
                                          ),
                                        );
                                      },
                                    );
                                  },
                                ),
                                SizedBox(height: 24.h),
                              ],
                            ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
              ),
      ),
    );
  }

  Widget _buildTopProfileCard(BuildContext context, ThisApplicationViewModel vm) {
    final driverName = vm.currentUser?.name ?? 
        "${vm.driverData.firstName ?? 'أحمد'} ${vm.driverData.lastName ?? 'محمود'}";
    final driverPhone = vm.driverData.phoneNumber ?? "01012345678";
    final driverEmail = vm.driverData.email ?? "driver@beepgo.net";
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const MyDataScreen()),
        );
      },
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: Directionality(
          textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: Row(
            children: [
              // Avatar with camera icon tap handler
              GestureDetector(
                onTap: () {
                  if (!vm.uploadAvatarLoadingState.inLoading()) {
                    _changeProfilePicture(context, vm);
                  }
                },
                child: Stack(
                  children: [
                    vm.tempAvatarLocalPath != null
                        ? CircleAvatar(
                            radius: 30.r,
                            backgroundImage:
                                FileImage(File(vm.tempAvatarLocalPath!)),
                            backgroundColor: BgColors.bg,
                          )
                        : BgAvatar(
                            avatarUrl: (vm.currentUser?.avatar != null &&
                                    vm.currentUser!.avatar!.isNotEmpty)
                                ? "${Config.serverUrl}${vm.currentUser!.avatar!}"
                                : null,
                            name: driverName,
                            size: 60.r,
                          ),
                    if (vm.uploadAvatarLoadingState.inLoading())
                      Positioned.fill(
                        child: Container(
                          decoration: const BoxDecoration(
                            color: Colors.black38,
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          ),
                        ),
                      ),
                    if (!vm.uploadAvatarLoadingState.inLoading())
                      Positioned(
                        bottom: 0,
                        right: isArabic ? null : 0,
                        left: isArabic ? 0 : null,
                        child: Container(
                          width: 20.w,
                          height: 20.h,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppTheme.beepgoDarkNavy,
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                          child: const Icon(Icons.edit, color: Colors.white, size: 10),
                        ),
                      ),
                  ],
                ),
              ),

              SizedBox(width: 14.w),

              // Driver Name, Phone, Email
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      driverName,
                      style: TextStyle(
                        color: AppTheme.beepgoDarkNavy,
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 3.h),
                    Row(
                      children: [
                        const Icon(Icons.phone_outlined, color: AppTheme.normalGrey, size: 13),
                        SizedBox(width: 4.w),
                        Flexible(child: Text(
                          driverPhone,
                          style: TextStyle(
                            color: AppTheme.normalGrey,
                            fontSize: 12.sp,
                            fontFamily: 'Cairo',
                          ),
                        )),
                      ],
                    ),
                    SizedBox(height: 2.h),
                    Row(
                      children: [
                        const Icon(Icons.mail_outline, color: AppTheme.normalGrey, size: 13),
                        SizedBox(width: 4.w),
                        Expanded(
                          child: Text(
                            driverEmail,
                            style: TextStyle(
                              color: AppTheme.normalGrey,
                              fontSize: 12.sp,
                              fontFamily: 'Cairo',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Chevron indicator
              const BgListChevron(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvailabilityCard(BuildContext context, ThisApplicationViewModel vm) {
    final isWorkingActive = vm.isDriverActive();
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Directionality(
        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
        child: Row(
          children: [
            // Status Icon Container
            Container(
              padding: EdgeInsets.all(10.w),
              decoration: BoxDecoration(
                color: isWorkingActive ? const Color(0xFFE8F8F0) : const Color(0xFFF1F5F9),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.directions_car_outlined,
                color: isWorkingActive ? const Color(0xFF16A34A) : const Color(0xFF64748B),
                size: 22,
              ),
            ),
            SizedBox(width: 14.w),

            // Title & Subtitle
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isWorkingActive
                        ? (isArabic ? "متاح لاستقبال الرحلات" : "Available for Trips")
                        : (isArabic ? "غير متاح لاستقبال الرحلات" : "Unavailable for Trips"),
                    style: TextStyle(
                      color: AppTheme.beepgoDarkNavy,
                      fontSize: 14.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    isWorkingActive
                        ? (isArabic ? "حالتك الحالية: متاح" : "Current status: Available")
                        : (isArabic ? "حالتك الحالية: غير متاح" : "Current status: Unavailable"),
                    style: TextStyle(
                      color: isWorkingActive ? const Color(0xFF16A34A) : const Color(0xFF64748B),
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ],
              ),
            ),

            // Preserved CupertinoSwitch with exact logic
            CupertinoSwitch(
              value: isWorkingActive,
              activeTrackColor: const Color(0xFF16A34A),
              onChanged: (val) {
                if (!val) {
                  if (!vm.canGoInactive) {
                    String msg = vm.inactiveBlockReason ?? "لا يمكنك تغيير حالتك إلى غير نشط لوجود رحلة مجدولة لك اليوم.";
                    Fluttertoast.showToast(
                      msg: msg,
                      toastLength: Toast.LENGTH_LONG,
                      gravity: ToastGravity.BOTTOM,
                      backgroundColor: AppTheme.beepgoDarkNavy,
                      textColor: Colors.white,
                    );
                    return;
                  }
                  showWorkingStatusBottomSheet(context, vm);
                } else {
                  vm.updateDriverWorkingStatus('active', context: context);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  int? _resolveVehicleCapacity(ThisApplicationViewModel vm) {
    final busMap = vm.currentUser?.bus;
    if (busMap == null || busMap.isEmpty) return null;

    // 1. real bus seats_count
    var seats = busMap['seats_count'] ?? busMap['seatsCount'];
    if (seats != null) {
      int? val = int.tryParse(seats.toString());
      if (val != null) return val;
    }

    // 2. real bus capacity
    var cap = busMap['capacity'];
    if (cap != null) {
      int? val = int.tryParse(cap.toString());
      if (val != null) return val;
    }

    // 3. real vehicle_type.seats_count
    dynamic vtRaw = busMap['vehicle_type'] ?? busMap['vehicleType'];
    if (vtRaw != null && vtRaw is Map) {
      var vtSeats = vtRaw['seats_count'] ?? vtRaw['seatsCount'] ?? vtRaw['seats'];
      if (vtSeats != null) {
        int? val = int.tryParse(vtSeats.toString());
        if (val != null) return val;
      }
    }

    return null;
  }

  String? _selectVehicleAssetImage(ThisApplicationViewModel vm, String vehicleTypeName) {
    // Explicit rule: capacity <= 20 -> Microbus, capacity >= 21 -> Bus
    final capacity = _resolveVehicleCapacity(vm);
    if (capacity != null) {
      if (capacity <= 20) {
        return "assets/images/microbus.png";
      } else {
        return "assets/images/bus.png";
      }
    }

    // Fallback if all capacity fields are unavailable: real vehicle-type name
    final lower = vehicleTypeName.toLowerCase();
    if (lower.contains('ميكروباص') || lower.contains('microbus') || lower.contains('van')) {
      return "assets/images/microbus.png";
    }
    if (lower.contains('أتوبيس') || lower.contains('اتوبيس') || lower.contains('bus')) {
      return "assets/images/bus.png";
    }

    // If neither classification can be proven, do not guess
    return null;
  }

  Widget _buildVehicleSummaryCard(BuildContext context, ThisApplicationViewModel vm) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final hasAssignedBus = vm.isAssignedBus();
    final hasData = vm.hasVehicleData();

    String vehicleType = "";
    String plateNumber = "";

    if (hasAssignedBus) {
      vehicleType = vm.getDriverVehicleDisplayName(context);
      plateNumber = vm.getDriverVehiclePlate();
    } else if (hasData) {
      vehicleType = vm.getRegisteredVehicleType();
      plateNumber = vm.getRegisteredVehiclePlate();
    }

    if (!hasData) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.directions_bus_outlined, color: AppTheme.normalGrey.withValues(alpha: 0.4), size: 36),
              SizedBox(height: 8.h),
              Text(
                isArabic ? "لم يتم تعيين مركبة لك حتى الآن" : "No vehicle assigned yet",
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
      );
    }

    final vehicleAsset = _selectVehicleAssetImage(vm, vehicleType);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Directionality(
        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
        child: Row(
          children: [
            // Vehicle Image Container
            Container(
              width: 72.w,
              height: 72.h,
              padding: EdgeInsets.all(6.w),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: vehicleAsset != null
                  ? Image.asset(
                      vehicleAsset,
                      fit: BoxFit.contain,
                    )
                  : const Center(
                      child: Icon(
                        Icons.directions_bus_outlined,
                        color: Color(0xFF94A3B8),
                        size: 34,
                      ),
                    ),
            ),
            SizedBox(width: 14.w),

            // Vehicle Type & Plate Number
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isArabic ? "نوع المركبة" : "Vehicle Type",
                    style: TextStyle(
                      color: const Color(0xFF64748B),
                      fontSize: 11.sp,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    vehicleType.isNotEmpty ? vehicleType : "--",
                    style: TextStyle(
                      color: AppTheme.beepgoDarkNavy,
                      fontSize: 14.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: 8.h),
                  Row(
                    children: [
                      Text(
                        isArabic ? "رقم اللوحة:" : "Plate:",
                        style: TextStyle(
                          color: const Color(0xFF64748B),
                          fontSize: 11.sp,
                          fontFamily: 'Cairo',
                        ),
                      ),
                      SizedBox(width: 6.w),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 2.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6.r),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: Text(
                          plateNumber.isNotEmpty ? plateNumber : "--",
                          style: TextStyle(
                            color: AppTheme.beepgoDarkNavy,
                            fontSize: 13.sp,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsListCard(BuildContext context, ThisApplicationViewModel vm) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.01),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          children: [
            _buildSettingRow(
              icon: Icons.badge_outlined,
              title: "بياناتي",
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const MyDataScreen()),
                );
              },
            ),
            const Divider(color: Color(0xFFE2E8F0), thickness: 1, height: 1),
            _buildSettingRow(
              icon: Icons.history_outlined,
              title: "سجل الرحلات",
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const TripHistoryScreen()),
                );
              },
            ),
            const Divider(color: Color(0xFFE2E8F0), thickness: 1, height: 1),
            _buildSettingRow(
              icon: Icons.account_balance_wallet_outlined,
              title: "المحفظة",
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const WalletScreen()),
                );
              },
            ),
            const Divider(color: Color(0xFFE2E8F0), thickness: 1, height: 1),
            // how long the map waits before hiding its panels while driving
            ValueListenableBuilder<int>(
              valueListenable: MapAutoHidePrefs.seconds,
              builder: (context, secs, _) => ListTile(
                contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 2.h),
                leading: const Icon(Icons.map_outlined, color: AppTheme.beepgoDarkNavy),
                title: Text(
                  "إخفاء أزرار الخريطة",
                  style: TextStyle(
                    color: AppTheme.beepgoDarkNavy,
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Cairo',
                  ),
                ),
                subtitle: Text(
                  MapAutoHidePrefs.labelAr(secs),
                  style: TextStyle(color: AppTheme.normalGrey, fontSize: 12.sp, fontFamily: 'Cairo'),
                ),
                trailing: const BgListChevron(),
                onTap: () => _showMapAutoHideSheet(context, secs),
              ),
            ),
            const Divider(color: Color(0xFFE2E8F0), thickness: 1, height: 1),
            _buildSettingRow(
              icon: Icons.lock_outline,
              title: "تغيير كلمة المرور",
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const ChangePasswordScreen()),
                );
              },
            ),
            const Divider(color: Color(0xFFE2E8F0), thickness: 1, height: 1),
            Builder(
              builder: (context) {
                final hasRunningTrip = vm.myTrips.any(
                  (t) => t.startedAt != null && t.endedAt == null,
                );
                final subtitle = hasRunningTrip
                    ? "غير متاح أثناء الرحلة"
                    : (_cacheSizeBytes != null
                        ? AppCacheService.formatBytes(_cacheSizeBytes!)
                        : null);
                return _buildSettingRow(
                  icon: Icons.cleaning_services_outlined,
                  title: "مسح الملفات المؤقتة",
                  subtitle: subtitle,
                  enabled: !hasRunningTrip,
                  onTap: () => _confirmAndClearCache(context),
                );
              },
            ),
            const Divider(color: Color(0xFFE2E8F0), thickness: 1, height: 1),
            _buildSettingRow(
              icon: Icons.help_outline,
              title: "المساعدة والدعم",
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const HelpSupportScreen()),
                );
              },
            ),
            const Divider(color: Color(0xFFE2E8F0), thickness: 1, height: 1),
            _buildSettingRow(
              icon: Icons.report_problem_outlined,
              title: "الشكاوى والبلاغات",
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const ComplaintsAndReportsScreen()),
                );
              },
            ),
            const Divider(color: Color(0xFFE2E8F0), thickness: 1, height: 1),
            _buildSettingRow(
              icon: Icons.question_answer_outlined,
              title: "الأسئلة الشائعة",
              onTap: () {
                vm.getFaqEndpoint();
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const FaqScreen()),
                );
              },
            ),
            const Divider(color: Color(0xFFE2E8F0), thickness: 1, height: 1),
            _buildSettingRow(
              icon: Icons.description_outlined,
              title: "الشروط و الأحكام",
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const TermsConditionsScreen()),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showMapAutoHideSheet(BuildContext context, int current) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 8.h),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  "إخفاء أزرار الخريطة",
                  style: TextStyle(
                    color: AppTheme.beepgoDarkNavy,
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'Cairo',
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  "أثناء القيادة تختفي اللوحات من فوق الخريطة إذا لم تلمس الشاشة. المس الشاشة لإظهارها. زرّا الصوت وموقعي يبقيان ظاهرين دائماً.",
                  style: TextStyle(color: AppTheme.normalGrey, fontSize: 12.5.sp, fontFamily: 'Cairo', height: 1.5),
                ),
                SizedBox(height: 8.h),
                for (final option in MapAutoHidePrefs.options)
                  RadioListTile<int>(
                    value: option,
                    groupValue: current,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      option == MapAutoHidePrefs.defaultSeconds
                          ? "${MapAutoHidePrefs.labelAr(option)} (مقترح)"
                          : MapAutoHidePrefs.labelAr(option),
                      style: TextStyle(
                        color: AppTheme.beepgoDarkNavy,
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    onChanged: (v) {
                      if (v == null) return;
                      MapAutoHidePrefs.save(v);
                      Navigator.pop(ctx);
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSettingRow({
    required IconData icon,
    required String title,
    String? subtitle,
    bool enabled = true,
    required VoidCallback onTap,
  }) {
    final textColor = enabled ? AppTheme.beepgoDarkNavy : BgColors.muted2;
    return ListTile(
      contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 2.h),
      enabled: enabled,
      leading: Icon(icon, color: textColor),
      title: Text(
        title,
        style: TextStyle(
          color: textColor,
          fontSize: 15.sp,
          fontWeight: FontWeight.w600,
          fontFamily: 'Cairo',
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: TextStyle(
                color: BgColors.muted,
                fontSize: 12.sp,
                fontFamily: 'Cairo',
              ),
            )
          : null,
      trailing: const BgListChevron(),
      onTap: enabled ? onTap : null,
    );
  }

  Widget _buildLogoutButton(ThisApplicationViewModel vm) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        side: const BorderSide(color: Colors.redAccent, width: 1.5),
        minimumSize: Size(double.infinity, 50.h),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.r),
        ),
        backgroundColor: const Color(0xFFFFF5F5),
      ),
      onPressed: () {
        showAlertLogoutDialog(context, vm);
      },
      icon: const Icon(Icons.logout_outlined, color: Colors.redAccent, size: 20),
      label: Text(
        "تسجيل الخروج",
        style: TextStyle(
          color: Colors.redAccent,
          fontSize: 15.sp,
          fontWeight: FontWeight.bold,
          fontFamily: 'Cairo',
        ),
      ),
    );
  }

  Widget _buildDeleteAccountButton(
    BuildContext context,
    ThisApplicationViewModel vm,
  ) {
    final loc = AppLocalizations.of(context);
    return TextButton.icon(
      style: TextButton.styleFrom(
        minimumSize: Size(double.infinity, 48.h),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.r),
        ),
        foregroundColor: BgColors.danger,
      ),
      onPressed: () => _showDeleteAccountDialog(context, vm),
      icon: const Icon(Icons.delete_outline, color: BgColors.danger, size: 20),
      label: Text(
        loc?.deleteAccount ?? 'Delete account',
        style: TextStyle(
          color: BgColors.danger,
          fontSize: 14.sp,
          fontWeight: FontWeight.w700,
          fontFamily: 'Cairo',
        ),
      ),
    );
  }

  void _showDeleteAccountDialog(
    BuildContext context,
    ThisApplicationViewModel vm,
  ) {
    final loc = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    bool isDeleting = false;
    String? errorMessage;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16.r),
            ),
            title: Text(
              loc?.deleteAccount ?? 'Delete account',
              style: TextStyle(
                color: BgColors.danger,
                fontSize: 16.sp,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  loc?.deleteAccountWarning ??
                      'Your account and all associated data will be permanently deleted. This action cannot be undone.',
                  style: TextStyle(
                    color: BgColors.navy,
                    fontSize: 14.sp,
                    fontFamily: 'Cairo',
                  ),
                ),
                if (errorMessage != null && errorMessage!.isNotEmpty) ...[
                  SizedBox(height: 12.h),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(10.w),
                    decoration: BoxDecoration(
                      color: BgColors.dangerSoft,
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Text(
                      errorMessage!,
                      style: TextStyle(
                        color: BgColors.danger,
                        fontSize: 12.sp,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: isDeleting
                    ? null
                    : () => Navigator.of(dialogContext).pop(),
                child: Text(
                  loc?.cancel ?? 'Cancel',
                  style: const TextStyle(
                    color: BgColors.muted,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: BgColors.danger,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                ),
                onPressed: isDeleting
                    ? null
                    : () async {
                        setDialogState(() {
                          isDeleting = true;
                          errorMessage = null;
                        });
                        final ok = await vm.requestDeleteAccountEndpoint();
                        if (ok) {
                          Fluttertoast.showToast(
                            msg: loc?.deleteAccountSuccess ??
                                'Your account deletion request has been submitted. Your account will be permanently deleted within 3 days and you cannot sign in during that period.',
                            toastLength: Toast.LENGTH_LONG,
                            gravity: ToastGravity.BOTTOM,
                            backgroundColor: BgColors.navy,
                            textColor: Colors.white,
                          );
                          if (dialogContext.mounted) {
                            Navigator.of(dialogContext).pop();
                          }
                          navigator.pushAndRemoveUntil(
                            MaterialPageRoute(
                              builder: (context) => const MyHomePage(),
                            ),
                            (Route<dynamic> route) => false,
                          );
                        } else {
                          if (dialogContext.mounted) {
                            setDialogState(() {
                              isDeleting = false;
                              errorMessage =
                                  vm.requestDeleteAccountLoadingState.error ??
                                      loc?.deleteAccountFailed ??
                                      'Could not delete your account. Please try again.';
                            });
                          }
                        }
                      },
                child: isDeleting
                    ? SizedBox(
                        width: 18.w,
                        height: 18.w,
                        child: const CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        loc?.deleteAccountConfirm ?? 'Delete permanently',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
