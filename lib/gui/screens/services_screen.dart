import 'package:flutter/material.dart';
import 'package:beepgo_driver/gui/design/bg_design.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geolocator/geolocator.dart';
import '../../utils/app_theme.dart';
import '../../model/service_item.dart';
import '../../model/driver_service_item.dart';
import '../../view_models/this_application_view_model.dart';
import '../widgets/beepgo_header.dart';
import '../../services/service_location_manager.dart';
import '../languages/language_constants.dart';

class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key});

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  final TextEditingController _searchController = TextEditingController();
  ServiceType selectedType = ServiceType.towing;
  String searchQuery = '';

  Position? _currentPosition;
  bool _isFetchingLocation = false;
  bool _isEnrichingServices = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initServicesAndLocation();
    });
  }

  Future<void> _initServicesAndLocation() async {
    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    await Future.wait([
      vm.getTowingServicesEndpoint(),
      vm.getRepairCentersEndpoint(),
    ]);
    await _obtainDriverPosition();
    _enrichAllServices();
  }

  Future<void> _obtainDriverPosition() async {
    if (!mounted) return;
    setState(() {
      _isFetchingLocation = true;
    });

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) setState(() => _isFetchingLocation = false);
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (mounted) setState(() => _isFetchingLocation = false);
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        if (mounted) setState(() => _isFetchingLocation = false);
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 8),
      );

      if (mounted) {
        setState(() {
          _currentPosition = position;
          _isFetchingLocation = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isFetchingLocation = false);
    }
  }

  void _enrichAllServices() {
    if (_isEnrichingServices) return;
    _isEnrichingServices = true;

    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    final allItems = [...vm.towingServices, ...vm.repairCenters];

    for (var item in allItems) {
      _enrichSingleItem(item);
    }
    _isEnrichingServices = false;
  }

  Future<void> _enrichSingleItem(DriverServiceItem item) async {
    if (item.latitude == null || item.longitude == null) return;
    if (!mounted) return;

    final lang = Localizations.localeOf(context).languageCode;

    // 1. Automatic Reverse Geocoding
    if (item.resolvedAddress == null && !item.isAddressLoading) {
      item.isAddressLoading = true;
      final addr = await ServiceLocationManager().getAddressFromCoordinates(
        item.latitude!,
        item.longitude!,
        lang: lang,
      );
      item.isAddressLoading = false;
      if (addr != null && addr.isNotEmpty) {
        item.resolvedAddress = addr;
      } else {
        item.addressFailed = true;
      }
      if (mounted) setState(() {});
    }

    // 2. Real Road Distance & ETA
    if (_currentPosition != null && item.roadDistanceText == null && !item.isRouteLoading) {
      item.isRouteLoading = true;
      final route = await ServiceLocationManager().getRouteInfo(
        originLat: _currentPosition!.latitude,
        originLng: _currentPosition!.longitude,
        destLat: item.latitude!,
        destLng: item.longitude!,
        lang: lang,
      );
      item.isRouteLoading = false;
      if (route != null) {
        item.roadDistanceText = route.distanceText;
        item.etaText = route.etaText;
        item.roadDistanceMeters = route.distanceMeters;
        item.etaDurationSeconds = route.durationSeconds;
      } else {
        item.routeFailed = true;
      }
      if (mounted) setState(() {});
    }
  }

  double _getDistanceInMeters(DriverServiceItem item) {
    return item.roadDistanceMeters ?? double.infinity;
  }

  String _getResolvedAddressText(DriverServiceItem item) {
    final loc = translation(context);
    if (item.resolvedAddress != null && item.resolvedAddress!.isNotEmpty) {
      return item.resolvedAddress!;
    }
    if (item.isAddressLoading) {
      return loc?.calculatingAddress ?? "جاري تحديد العنوان...";
    }
    if (item.address != null && item.address!.isNotEmpty) {
      return item.address!;
    }
    return loc?.unableToDetermineAddress ?? "تعذر تحديد العنوان حالياً";
  }

  String _getRoadDistanceText(DriverServiceItem item) {
    final loc = translation(context);
    if (item.roadDistanceText != null && item.roadDistanceText!.isNotEmpty) {
      return item.roadDistanceText!;
    }
    if (item.isRouteLoading) {
      return loc?.calculatingDistance ?? "جاري حساب المسافة...";
    }
    return loc?.unableToCalculateRoute ?? "تعذر حساب مسافة الطريق حالياً";
  }

  String _getEtaText(DriverServiceItem item) {
    final loc = translation(context);
    if (item.etaText != null && item.etaText!.isNotEmpty) {
      return item.etaText!;
    }
    if (item.isRouteLoading) {
      return loc?.calculatingEta ?? "جاري حساب الوصول...";
    }
    return loc?.unableToCalculateRoute ?? "تعذر حساب مسافة الطريق حالياً";
  }

  Future<void> _makeCall(String phone) async {
    String cleanPhone = phone.replaceAll(RegExp(r'[^\d+]'), '');
    final Uri url = Uri.parse('tel:$cleanPhone');
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        _showToast("تعذر فتح الرابط");
      }
    } catch (e) {
      _showToast("تعذر فتح الرابط");
    }
  }

  Future<void> _openWhatsApp(String phone) async {
    String cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    final Uri url = Uri.parse('https://wa.me/$cleanPhone');
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        _showToast("تعذر فتح الرابط");
      }
    } catch (e) {
      _showToast("تعذر فتح الرابط");
    }
  }

  Future<void> _openMap(DriverServiceItem item) async {
    if (item.locationUrl != null && item.locationUrl!.isNotEmpty) {
      final Uri url = Uri.parse(item.locationUrl!);
      try {
        if (await canLaunchUrl(url)) {
          await launchUrl(url, mode: LaunchMode.externalApplication);
        } else {
          _showToast("تعذر فتح الرابط");
        }
      } catch (e) {
        _showToast("تعذر فتح الرابط");
      }
    } else if (item.latitude != null && item.longitude != null) {
      final Uri url = Uri.parse('https://www.google.com/maps/search/?api=1&query=${item.latitude},${item.longitude}');
      try {
        if (await canLaunchUrl(url)) {
          await launchUrl(url, mode: LaunchMode.externalApplication);
        } else {
          _showToast("تعذر فتح الرابط");
        }
      } catch (e) {
        _showToast("تعذر فتح الرابط");
      }
    } else {
      _showToast("الموقع غير متوفر");
    }
  }

  void _showToast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontFamily: 'Cairo')),
        backgroundColor: Colors.redAccent,
      ),
    );
  }

  void _showDetailsDialog(DriverServiceItem item) {
    final resolvedAddr = _getResolvedAddressText(item);

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: EdgeInsets.all(20.w),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 50.w,
                      height: 5.h,
                      decoration: BoxDecoration(
                        color: AppTheme.normalGrey.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  SizedBox(height: 20.h),
                  Text(
                    item.title,
                    style: TextStyle(
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.beepgoDarkNavy,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  SizedBox(height: 10.h),
                  Text(
                    item.description,
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: AppTheme.normalGrey,
                      height: 1.5,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  SizedBox(height: 20.h),
                  _buildDetailRow(Icons.location_on_outlined, "الموقع", resolvedAddr),
                  const Divider(),
                  if (item.roadDistanceText != null || item.isRouteLoading) ...[
                    _buildDetailRow(Icons.directions_car_outlined, "مسافة الطريق", _getRoadDistanceText(item)),
                    const Divider(),
                    _buildDetailRow(Icons.access_time_outlined, "وقت الوصول المتوقع", _getEtaText(item)),
                    const Divider(),
                  ],
                  if (item.phone != null && item.phone!.isNotEmpty) ...[
                    _buildDetailRow(Icons.phone_outlined, "الهاتف", item.phone!),
                    const Divider(),
                  ],
                  if (item.workingHours != null && item.workingHours!.isNotEmpty) ...[
                    _buildDetailRow(Icons.schedule_outlined, "ساعات العمل", item.workingHours!),
                    const Divider(),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(IconData icon, String title, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppTheme.beepgoDarkNavy),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11.sp,
                    color: AppTheme.normalGrey,
                    fontFamily: 'Cairo',
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.beepgoDarkNavy,
                    fontFamily: 'Cairo',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = Provider.of<ThisApplicationViewModel>(context);

    // Filter towing
    final filteredTowingList = vm.towingServices.where((item) {
      return item.title.toLowerCase().contains(searchQuery.toLowerCase()) ||
          item.description.toLowerCase().contains(searchQuery.toLowerCase());
    }).toList();

    // Filter repair
    final filteredRepairList = vm.repairCenters.where((item) {
      return item.title.toLowerCase().contains(searchQuery.toLowerCase()) ||
          item.description.toLowerCase().contains(searchQuery.toLowerCase());
    }).toList();

    // Automatically sort by proximity if driver position is available
    if (_currentPosition != null) {
      filteredTowingList.sort((a, b) => _getDistanceInMeters(a).compareTo(_getDistanceInMeters(b)));
      filteredRepairList.sort((a, b) => _getDistanceInMeters(a).compareTo(_getDistanceInMeters(b)));
    }

    // Trigger location enrichment whenever items are available
    _enrichAllServices();

    return Scaffold(
      backgroundColor: AppTheme.beepgoBackground,
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Standard App Header matching the rest of the app
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
                child: BeepgoHeader(vm: vm),
              ),

              // Page Title & Description
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "الخدمات",
                      style: TextStyle(
                        color: AppTheme.beepgoDarkNavy,
                        fontSize: 22.sp,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      "كل ما تحتاجه أثناء الطريق",
                      style: TextStyle(
                        color: AppTheme.normalGrey,
                        fontSize: 13.sp,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
              ),

              // Full Width Search Bar (without nearest filter button)
              _buildSearchBar(),

              // Distributed Category Tabs
              _buildCategoriesRow(),

              // Services List / Grid
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async {
                    await _initServicesAndLocation();
                  },
                  child: selectedType == ServiceType.spareParts
                      ? _buildEmptyOrComingSoonState()
                      : selectedType == ServiceType.towing
                          ? _buildTowingSection(vm, filteredTowingList)
                          : _buildRepairCenterSection(vm, filteredRepairList),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: TextField(
          controller: _searchController,
          onChanged: (value) {
            setState(() {
              searchQuery = value;
            });
          },
          textAlign: TextAlign.right,
          decoration: InputDecoration(
            hintText: "ابحث عن خدمة أو مركز...",
            hintStyle: TextStyle(
              color: AppTheme.normalGrey.withOpacity(0.5),
              fontSize: 13.sp,
              fontFamily: 'Cairo',
            ),
            prefixIcon: const Icon(Icons.search, color: AppTheme.normalGrey),
            suffixIcon: _isFetchingLocation
                ? Padding(
                    padding: EdgeInsets.all(12.w),
                    child: SizedBox(
                      width: 16.w,
                      height: 16.w,
                      child: const CircularProgressIndicator(strokeWidth: 2, color: AppTheme.beepgoAccentYellow),
                    ),
                  )
                : null,
            border: InputBorder.none,
            contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoriesRow() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      child: Row(
        children: [
          Expanded(
            child: _buildCategoryCard(
              type: ServiceType.towing,
              title: "خدمات أوناش\nالسيارات",
              icon: Icons.local_shipping_outlined,
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: _buildCategoryCard(
              type: ServiceType.repairCenter,
              title: "خدمات مراكز\nالإصلاح",
              icon: Icons.home_repair_service_outlined,
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: _buildCategoryCard(
              type: ServiceType.spareParts,
              title: "خدمات قطع\nالغيار",
              icon: Icons.settings_outlined,
              isComingSoon: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryCard({
    required ServiceType type,
    required String title,
    required IconData icon,
    bool isComingSoon = false,
  }) {
    final isActive = selectedType == type;

    Color cardBgColor = Colors.white;
    Color borderColor = Colors.transparent;
    Color iconColor = AppTheme.beepgoDarkNavy;
    Color textColor = AppTheme.beepgoDarkNavy;

    if (isComingSoon) {
      cardBgColor = const Color(0xFFF8FAFC);
      iconColor = AppTheme.normalGrey.withOpacity(0.4);
      textColor = AppTheme.normalGrey.withOpacity(0.6);
    } else if (isActive) {
      borderColor = const Color(0xFFFF9F1C);
      iconColor = const Color(0xFFFF9F1C);
    }

    return GestureDetector(
      onTap: () {
        setState(() {
          selectedType = type;
        });
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            height: 100.h,
            decoration: BoxDecoration(
              color: cardBgColor,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(
                color: borderColor,
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 4.w),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: iconColor, size: 28.w),
                  SizedBox(height: 8.h),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 11.sp,
                      height: 1.3,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (isActive)
            Positioned(
              top: 6.h,
              left: 6.w,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  color: Color(0xFFFF9F1C),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check,
                  color: Colors.white,
                  size: 10,
                ),
              ),
            ),
          if (isComingSoon)
            Positioned(
              top: -6.h,
              right: 6.w,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                decoration: BoxDecoration(
                  color: const Color(0xFF94A3B8),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Text(
                  "قريباً",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 8.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTowingSection(ThisApplicationViewModel vm, List<DriverServiceItem> filteredTowingList) {
    if (vm.towingServicesLoadingState.inLoading()) {
      return const Center(
        child: CircularProgressIndicator(
          color: AppTheme.beepgoAccentYellow,
        ),
      );
    }
    if (vm.towingServicesLoadingState.loadError != null) {
      return _buildEmptyOrComingSoonState(
        customTitle: "تعذر تحميل الخدمات، حاول مرة أخرى",
        customDesc: "تأكد من الاتصال بالشبكة وحاول مجدداً",
      );
    }
    if (filteredTowingList.isEmpty) {
      return _buildEmptyOrComingSoonState(
        customTitle: "لا توجد خدمات أوناش حالياً",
        customDesc: "يرجى التحقق لاحقاً من توفر الخدمات",
      );
    }
    return _buildTowingGrid(filteredTowingList);
  }

  Widget _buildRepairCenterSection(ThisApplicationViewModel vm, List<DriverServiceItem> filteredRepairList) {
    if (vm.repairCentersLoadingState.inLoading()) {
      return const Center(
        child: CircularProgressIndicator(
          color: AppTheme.beepgoAccentYellow,
        ),
      );
    }
    if (vm.repairCentersLoadingState.loadError != null) {
      return _buildEmptyOrComingSoonState(
        customTitle: "تعذر تحميل الخدمات، حاول مرة أخرى",
        customDesc: "تأكد من الاتصال بالشبكة وحاول مجدداً",
      );
    }
    if (filteredRepairList.isEmpty) {
      return _buildEmptyOrComingSoonState(
        customTitle: "لا توجد مراكز إصلاح حالياً",
        customDesc: "يرجى التحقق لاحقاً من توفر الخدمات",
      );
    }
    return ListView.builder(
      itemCount: filteredRepairList.length,
      physics: const BouncingScrollPhysics(),
      itemBuilder: (context, index) {
        return _buildRepairCenterCard(filteredRepairList[index]);
      },
    );
  }

  Widget _buildTowingGrid(List<DriverServiceItem> items) {
    return GridView.builder(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      itemCount: items.length,
      physics: const BouncingScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12.w,
        mainAxisSpacing: 12.h,
        childAspectRatio: 0.50,
      ),
      itemBuilder: (context, index) {
        return _buildTowingCard(items[index]);
      },
    );
  }

  Widget _buildTowingCard(DriverServiceItem item) {
    final distanceStr = _getRoadDistanceText(item);
    final etaStr = _getEtaText(item);
    final addressStr = _getResolvedAddressText(item);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.vertical(top: Radius.circular(12.r)),
                child: _buildCardImage(item.imageUrl, Icons.local_shipping_outlined, height: 85.h),
              ),
              Positioned(
                top: 6.h,
                right: 6.w,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10.r),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 4,
                      )
                    ],
                  ),
                  child: Text(
                    distanceStr,
                    style: TextStyle(
                      color: const Color(0xFFFF9F1C),
                      fontSize: 9.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ),
            ],
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 8.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.beepgoDarkNavy,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    item.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.normalGrey,
                      fontSize: 9.sp,
                      height: 1.3,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    onTap: () => _openMap(item),
                    child: Row(
                      children: [
                        const Icon(Icons.location_on_outlined, color: AppTheme.beepgoDarkNavy, size: 12),
                        SizedBox(width: 4.w),
                        Expanded(
                          child: Text(
                            addressStr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppTheme.beepgoDarkNavy,
                              fontSize: 9.sp,
                              fontFamily: 'Cairo',
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 3.h),
                  Row(
                    children: [
                      const Icon(Icons.access_time_outlined, color: Color(0xFFFF9F1C), size: 12),
                      SizedBox(width: 4.w),
                      Expanded(
                        child: Text(
                          etaStr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: const Color(0xFFFF9F1C),
                            fontSize: 9.sp,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 3.h),
                  Row(
                    children: [
                      const Icon(Icons.phone_outlined, color: AppTheme.normalGrey, size: 12),
                      SizedBox(width: 4.w),
                      Text(
                        item.phone ?? '',
                        style: TextStyle(
                          color: AppTheme.normalGrey,
                          fontSize: 9.sp,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8.h),
                  SizedBox(
                    width: double.infinity,
                    height: 32.h,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF9F1C),
                        foregroundColor: const Color(0xFF060B1E),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        padding: EdgeInsets.zero,
                      ),
                      onPressed: item.phone != null && item.phone!.isNotEmpty ? () => _makeCall(item.phone!) : null,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.phone_in_talk_outlined, size: 12),
                          SizedBox(width: 4.w),
                          Text(
                            "اتصال الآن",
                            style: TextStyle(
                              fontSize: 10.sp,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRepairCenterCard(DriverServiceItem item) {
    final distanceStr = _getRoadDistanceText(item);
    final etaStr = _getEtaText(item);
    final addressStr = _getResolvedAddressText(item);

    return Container(
      margin: EdgeInsets.only(bottom: 16.h, left: 16.w, right: 16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              _buildCardImage(item.imageUrl, Icons.home_repair_service_outlined, height: 160.h),
              Positioned(
                top: 12.h,
                right: 12.w,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20.r),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 4,
                      )
                    ],
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.near_me, color: Color(0xFFFF9F1C), size: 14),
                      SizedBox(width: 4.w),
                      Text(
                        distanceStr,
                        style: TextStyle(
                          color: const Color(0xFFFF9F1C),
                          fontSize: 11.sp,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 12.h,
                left: 12.w,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20.r),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 4,
                      )
                    ],
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.access_time, color: Color(0xFFFF9F1C), size: 14),
                      SizedBox(width: 4.w),
                      Text(
                        etaStr,
                        style: TextStyle(
                          color: AppTheme.beepgoDarkNavy,
                          fontSize: 10.sp,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Text(
                            item.title,
                            style: TextStyle(
                              color: AppTheme.beepgoDarkNavy,
                              fontSize: 16.sp,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Cairo',
                            ),
                          ),
                          SizedBox(width: 6.w),
                          const Icon(Icons.verified, color: Colors.blue, size: 18),
                        ],
                      ),
                    ),
                    if (item.rating != null)
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF08A),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.star, color: Colors.amber, size: 14),
                            SizedBox(width: 4.w),
                            Text(
                              item.rating.toString(),
                              style: TextStyle(
                                color: AppTheme.beepgoDarkNavy,
                                fontSize: 11.sp,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 8.h),
                Text(
                  item.description,
                  style: TextStyle(
                    color: AppTheme.normalGrey,
                    fontSize: 12.sp,
                    height: 1.4,
                    fontFamily: 'Cairo',
                  ),
                ),
                SizedBox(height: 16.h),

                Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _buildGridInfoItem(
                            icon: Icons.location_on_outlined,
                            label: "الموقع (عنوان)",
                            value: addressStr,
                            onTap: () => _openMap(item),
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: _buildGridInfoItem(
                            icon: Icons.access_time_outlined,
                            label: "وقت الوصول المتوقع",
                            value: etaStr,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8.h),
                    Row(
                      children: [
                        Expanded(
                          child: _buildGridInfoItem(
                            icon: Icons.phone_outlined,
                            label: "رقم الهاتف",
                            value: item.phone ?? "غير متوفر",
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: _buildGridInfoItem(
                            icon: Icons.chat_bubble_outline_rounded,
                            label: "واتساب",
                            value: item.whatsapp ?? "غير متوفر",
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                SizedBox(height: 20.h),

                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFF9F1C),
                          foregroundColor: const Color(0xFF060B1E),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          elevation: 0,
                        ),
                        onPressed: item.phone != null && item.phone!.isNotEmpty ? () => _makeCall(item.phone!) : null,
                        icon: const Icon(Icons.phone_outlined, size: 18),
                        label: Text(
                          "اتصال",
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFE8F8F0),
                          foregroundColor: const Color(0xFF00C853),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          elevation: 0,
                        ),
                        onPressed: item.whatsapp != null && item.whatsapp!.isNotEmpty ? () => _openWhatsApp(item.whatsapp!) : null,
                        icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                        label: Text(
                          "واتساب",
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      flex: 3,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                          foregroundColor: AppTheme.beepgoDarkNavy,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                        ),
                        onPressed: () {
                          _showDetailsDialog(item);
                        },
                        icon: const BgListChevron(color: BgColors.navy, size: 16),
                        label: Text(
                          "عرض التفاصيل",
                          style: TextStyle(
                            fontSize: 11.sp,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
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
    );
  }

  Widget _buildGridInfoItem({
    required IconData icon,
    required String label,
    required String value,
    VoidCallback? onTap,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: const Color(0xFFF1F5F9)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10.r),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppTheme.beepgoDarkNavy, size: 16.w),
              SizedBox(width: 8.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: AppTheme.normalGrey,
                        fontSize: 9.sp,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      value,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppTheme.beepgoDarkNavy,
                        fontSize: 9.sp,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                        decoration: onTap != null ? TextDecoration.underline : TextDecoration.none,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardImage(String? imageUrl, IconData fallbackIcon, {required double height}) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Color(0xFFF1F5F9),
      ),
      child: ClipRRect(
        child: imageUrl != null && imageUrl.isNotEmpty
            ? Image.network(
                imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return _buildPlaceholder(fallbackIcon);
                },
              )
            : _buildPlaceholder(fallbackIcon),
      ),
    );
  }

  Widget _buildPlaceholder(IconData icon) {
    return Center(
      child: Icon(
        icon,
        size: 40.w,
        color: AppTheme.beepgoDarkNavy.withOpacity(0.3),
      ),
    );
  }

  Widget _buildEmptyOrComingSoonState({String? customTitle, String? customDesc}) {
    final isSpareParts = selectedType == ServiceType.spareParts;

    String titleText = customTitle ?? (isSpareParts ? "خدمات قطع الغيار قريباً" : "لا توجد نتائج بحث مطابقة");
    String descText = customDesc ?? (isSpareParts ? "سيتم إضافة هذه الخدمة لاحقاً" : "يرجى تجربة كلمات بحث أخرى أو التحقق من الكتابة");
    IconData icon = isSpareParts ? Icons.settings_outlined : Icons.search_off_outlined;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 32.w, vertical: 64.h),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: EdgeInsets.all(24.w),
              decoration: const BoxDecoration(
                color: Color(0xFFE2E8F0),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 64.w,
                color: AppTheme.normalGrey.withOpacity(0.5),
              ),
            ),
            SizedBox(height: 24.h),
            Text(
              titleText,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.beepgoDarkNavy,
                fontSize: 18.sp,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              descText,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.normalGrey,
                fontSize: 14.sp,
                height: 1.4,
                fontFamily: 'Cairo',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
