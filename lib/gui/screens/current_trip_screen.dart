import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import 'package:beepgo_driver/services/service_locator.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:beepgo_driver/model/trip.dart';
import 'package:beepgo_driver/connection/all_apis.dart';
import 'package:beepgo_driver/model/emergency_reason.dart';
import '../languages/l10n/app_localizations.dart';
import '../widgets/beepgo_internal_navigation_widget.dart';
import '../widgets/station_passengers_widget.dart';
import '../widgets/location_gps_warning_card.dart';
import '../widgets/driver_trip_main_route_card.dart';
import '../widgets/driver_trip_secondary_info_cards.dart';
import '../widgets/driver_route_timeline_widget.dart';
import '../widgets/driver_trip_action_buttons.dart';
import '../widgets/driver_diagnostics_status_bar.dart';
import 'trip_route_map_screen.dart';
import '../../utils/navigation_launcher_helper.dart';

class CurrentTripScreen extends StatefulWidget {
  final Trip? selectedTrip;
  final bool initialNavigationActive;

  const CurrentTripScreen({
    super.key,
    this.selectedTrip,
    this.initialNavigationActive = false,
  });

  @override
  CurrentTripScreenState createState() => CurrentTripScreenState();
}

class CurrentTripScreenState extends State<CurrentTripScreen> with WidgetsBindingObserver {
  final GlobalKey _passengersSectionKey = GlobalKey();
  bool isTripLoaded = false;
  late bool _isInternalNavigationActive;
  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

  Timer? _pollingTimer;
  bool _isPollingFetching = false;
  bool _hasShownApprovedPendingEndMsg = false;
  bool _hasShownRejectedMsg = false;
  bool _hasShownApprovedEndedMsg = false;

  @override
  void initState() {
    super.initState();
    _isInternalNavigationActive = widget.initialNavigationActive;
    thisAppModel.setInternalNavigationActive(
      _isInternalNavigationActive,
      tripId: widget.selectedTrip?.id,
    );
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadTripDetails();
    });
  }

  @override
  void dispose() {
    thisAppModel.setInternalNavigationActive(false, fetchManifestIfLeaving: false);
    _stopPolling();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _stopPolling();
    } else if (state == AppLifecycleState.resumed) {
      _handleResumedApp();
    }
  }

  Future<void> _handleResumedApp() async {
    final targetTrip = _getCurrentTargetTrip();
    if (targetTrip?.id != null) {
      await _pollTripDetails();
    }
  }

  Trip? _getCurrentTargetTrip() {
    final tripId = widget.selectedTrip?.id ?? thisAppModel.plannedTrip?.id;
    if (tripId != null) {
      if (thisAppModel.plannedTrip != null && thisAppModel.plannedTrip!.id == tripId) {
        return thisAppModel.plannedTrip;
      }
      try {
        return thisAppModel.myTrips.firstWhere((t) => t.id == tripId);
      } catch (_) {
        return widget.selectedTrip;
      }
    }
    try {
      return thisAppModel.myTrips.firstWhere(
        (t) => t.startedAt != null && t.endedAt == null,
      );
    } catch (_) {
      return widget.selectedTrip;
    }
  }

  void _startPolling() {
    if (_pollingTimer != null && _pollingTimer!.isActive) return;
    _pollingTimer = Timer.periodic(const Duration(seconds: 15), (timer) {
      _pollTripDetails();
    });
  }

  void _stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  Future<void> _pollTripDetails() async {
    if (_isPollingFetching) return;
    final targetTrip = _getCurrentTargetTrip();
    if (targetTrip?.id == null) return;
    _isPollingFetching = true;
    try {
      final updatedTrip = await thisAppModel.fetchPlannedTripDetailsQuietly(targetTrip!.id!);
      if (mounted && updatedTrip != null) {
        _evaluateEmergencyState(updatedTrip);
      }
    } catch (_) {
      // Quietly ignore network polling errors
    } finally {
      _isPollingFetching = false;
    }
  }

  void _evaluateEmergencyState(Trip? trip) {
    if (trip == null) {
      _stopPolling();
      return;
    }

    final reqStatus = trip.emergencyRequest?.status;
    final bool isEnded = trip.endedAt != null;

    if (reqStatus == 'pending') {
      _hasShownRejectedMsg = false;
      _hasShownApprovedEndedMsg = false;
      _hasShownApprovedPendingEndMsg = false;
      _startPolling();
    } else if (reqStatus == 'approved') {
      if (!isEnded) {
        if (!_hasShownApprovedPendingEndMsg) {
          _hasShownApprovedPendingEndMsg = true;
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  "تمت الموافقة وجارٍ تحديث حالة الرحلة",
                  style: TextStyle(fontFamily: 'Cairo'),
                ),
                backgroundColor: Colors.orange,
              ),
            );
          }
        }
        _startPolling();
      } else {
        _stopPolling();
        if (!_hasShownApprovedEndedMsg) {
          _hasShownApprovedEndedMsg = true;
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  "تمت الموافقة على إنهاء الرحلة طارئًا",
                  style: TextStyle(fontFamily: 'Cairo'),
                ),
                backgroundColor: Colors.green,
              ),
            );
          }
          thisAppModel.getDriverTripsEndpoint();
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          }
        }
      }
    } else if (reqStatus == 'rejected') {
      _stopPolling();
      if (!_hasShownRejectedMsg) {
        _hasShownRejectedMsg = true;
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                "تم رفض طلب إنهاء الطوارئ",
                style: TextStyle(fontFamily: 'Cairo'),
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } else {
      _stopPolling();
    }
  }

  void _loadTripDetails() {
    Trip? targetTrip = _getCurrentTargetTrip();
    if (targetTrip != null) {
      thisAppModel.getPlannedTripDetailsEndpoint(targetTrip.id);
      setState(() {
        isTripLoaded = true;
      });
    } else {
      setState(() {
        isTripLoaded = false;
      });
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'moving_to_stop':
      case 'at_stop':
      case 'running':
        return const Color(0xFF16A34A);
      case 'completed':
        return const Color(0xFF64748B);
      case 'cancelled':
      case 'deleted':
        return const Color(0xFFEF4444);
      case 'ready_to_move':
      case 'scheduled':
      default:
        return const Color(0xFFF5A114);
    }
  }

  String _getStatusText(AppLocalizations? loc, String status, bool isArabic) {
    switch (status) {
      case 'moving_to_stop':
      case 'at_stop':
      case 'running':
        return loc?.running ?? (isArabic ? "جارية" : "Running");
      case 'completed':
        return loc?.completed ?? (isArabic ? "مكتملة" : "Completed");
      case 'cancelled':
      case 'deleted':
        return loc?.cancelled ?? (isArabic ? "ملغاة" : "Cancelled");
      case 'ready_to_move':
      case 'scheduled':
      default:
        return loc?.upcoming ?? (isArabic ? "قادمة" : "Upcoming");
    }
  }

  Future<bool> _ensurePermissionsBeforeStartTrip() async {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';

    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isArabic
                  ? 'يرجى تفعيل خدمة الموقع (GPS) أولاً لبدء الرحلة.'
                  : 'Please enable Location Services (GPS) first to start the trip.',
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
            backgroundColor: Colors.redAccent,
            action: SnackBarAction(
              label: isArabic ? 'الإعدادات' : 'Settings',
              textColor: Colors.white,
              onPressed: () {
                Geolocator.openLocationSettings();
              },
            ),
          ),
        );
      }
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isArabic
                  ? 'إذن الموقع مطلوب لبدء الرحلة ومشاركة موقع الحافلة.'
                  : 'Location permission is required to start the trip and share live bus location.',
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
            backgroundColor: Colors.redAccent,
            action: SnackBarAction(
              label: isArabic ? 'فتح الإعدادات' : 'Open Settings',
              textColor: Colors.white,
              onPressed: () {
                openAppSettings();
              },
            ),
          ),
        );
      }
      return false;
    }

    // Request Android 13+ notification permission (non-blocking if denied)
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final notifStatus = await Permission.notification.status;
        if (!notifStatus.isGranted) {
          await Permission.notification.request();
        }
      } catch (_) {}
    }

    return true;
  }

  Future<void> _handleStartTrip(Trip trip) async {
    final bool permissionsReady = await _ensurePermissionsBeforeStartTrip();
    if (!permissionsReady || !mounted) return;

    try {
      bool success = await thisAppModel.startTripRedesign(trip.id!);
      if (success) {
        thisAppModel.updateTripStatus(trip.id!, 'moving_to_stop');
        thisAppModel.setInternalNavigationActive(true, tripId: trip.id);
        setState(() {
          _isInternalNavigationActive = true;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                "تم بدء التحرك بنجاح وتفعيل الملاحة الداخلية",
                style: TextStyle(fontFamily: 'Cairo'),
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      if (e is ApiException) {
        if (e.code == 'DRIVER_ALREADY_ON_ACTIVE_TRIP') {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text(
                "لا يمكن بدء الرحلة",
                textAlign: TextAlign.right,
                style: TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Cairo'),
              ),
              content: const Text(
                "لديك رحلة أخرى قيد التنفيذ. يجب إنهاء الرحلة الحالية أولًا.",
                textAlign: TextAlign.right,
                style: TextStyle(fontFamily: 'Cairo'),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text("موافق", style: TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Cairo')),
                ),
              ],
            ),
          );
        } else if (e.code == 'DRIVER_DOCUMENTS_REJECTED') {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.message, style: const TextStyle(fontFamily: 'Cairo')),
              backgroundColor: Colors.red,
            ),
          );
          await thisAppModel.getDriverDataFromServer();
        } else {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text(
                "تنبيه",
                textAlign: TextAlign.right,
                style: TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Cairo'),
              ),
              content: Text(e.message, textAlign: TextAlign.right, style: const TextStyle(fontFamily: 'Cairo')),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text("موافق", style: TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Cairo')),
                ),
              ],
            ),
          );
        }
      } else {
        String msg = e.toString().replaceAll("Exception: ", "");
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg, style: const TextStyle(fontFamily: 'Cairo')),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _handleLateStartRequested(Trip trip) async {
    final res = await thisAppModel.sendLateStartRequest(trip.id!);
    if (mounted) {
      if (res['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "تم إرسال طلب البدء المتأخر بنجاح وقيد مراجعة الإدارة",
              style: TextStyle(fontFamily: 'Cairo'),
            ),
            backgroundColor: Colors.orange,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['message']?.toString() ?? "تعذر إرسال طلب البدء المتأخر",
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final localeStr = Localizations.localeOf(context).languageCode;
    final isArabic = localeStr == 'ar';
    final vm = Provider.of<ThisApplicationViewModel>(context);

    return PopScope(
      canPop: !_isInternalNavigationActive,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_isInternalNavigationActive) {
          setState(() {
            _isInternalNavigationActive = false;
          });
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _scrollToPassengersSection();
          });
        }
      },
      child: Stack(
        children: [
          Scaffold(
            backgroundColor: const Color(0xFFF8FAFC),
            appBar: AppBar(
              backgroundColor: Colors.white,
              elevation: 0,
              centerTitle: true,
              automaticallyImplyLeading: false,
              leading: IconButton(
                icon: Icon(
                  isArabic ? Icons.arrow_forward_ios_rounded : Icons.arrow_back_ios_new_rounded,
                  color: const Color(0xFF082C69),
                  size: 20.w,
                ),
                onPressed: () {
                  if (_isInternalNavigationActive) {
                    setState(() {
                      _isInternalNavigationActive = false;
                    });
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      _scrollToPassengersSection();
                    });
                  } else if (Navigator.canPop(context)) {
                    Navigator.pop(context);
                  }
                },
              ),
              title: Text(
                loc?.tripDetails ?? (isArabic ? "تفاصيل الرحلة" : "Trip Details"),
                style: TextStyle(
                  color: const Color(0xFF082C69),
                  fontWeight: FontWeight.bold,
                  fontSize: 18.sp,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
            body: SafeArea(
              child: Consumer<ThisApplicationViewModel>(
                builder: (context, vm, child) {
                  Trip? targetTrip;
                  final currentTripId = widget.selectedTrip?.id ?? vm.plannedTrip?.id;
                  if (currentTripId != null) {
                    if (vm.plannedTrip != null && vm.plannedTrip!.id == currentTripId) {
                      targetTrip = vm.plannedTrip;
                    } else {
                      try {
                        targetTrip = vm.myTrips.firstWhere((t) => t.id == currentTripId);
                      } catch (_) {
                        targetTrip = widget.selectedTrip;
                      }
                    }
                  } else {
                    try {
                      targetTrip = vm.myTrips.firstWhere(
                        (t) => t.startedAt != null && t.endedAt == null,
                      );
                    } catch (_) {
                      targetTrip = widget.selectedTrip;
                    }
                  }

                if (targetTrip != null) {
                  final activeTrip = targetTrip;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) {
                      _evaluateEmergencyState(activeTrip);
                    }
                  });
                }

                // Empty state if no trip
                if (targetTrip == null) {
                  return Center(
                    child: Padding(
                      padding: EdgeInsets.all(24.w),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.directions_bus_outlined,
                            size: 72.w,
                            color: const Color(0xFF94A3B8),
                          ),
                          SizedBox(height: 16.h),
                          Text(
                            isArabic ? "لا توجد رحلة محددة" : "No trip selected",
                            style: TextStyle(
                              color: const Color(0xFF082C69),
                              fontSize: 18.sp,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                // Loading state
                if (vm.plannedTripDetailsLoadingState.inLoading()) {
                  return const Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF082C69)),
                    ),
                  );
                }

                final currentStopIndex = vm.getTripCurrentStopIndex(targetTrip.id!);
                final stops = (vm.plannedTrip != null && vm.plannedTrip!.id == targetTrip.id)
                    ? vm.plannedTrip!.plannedTripDetail
                    : targetTrip.plannedTripDetail;
                final tripTime = stops != null && stops.isNotEmpty ? stops[0].plannedTimeStamp : null;
                final tripStatus = vm.getTripStatus(targetTrip.id!, targetTrip.plannedDate, tripTime);
                final statusColor = _getStatusColor(tripStatus);
                final statusLabel = _getStatusText(loc, tripStatus, isArabic);

                if (_isInternalNavigationActive) {
                  final int? activeTripId = targetTrip.id;
                  return BeepGoInternalNavigationWidget(
                    trip: targetTrip,
                    viewModel: vm,
                    onExitNavigation: () {
                      vm.setInternalNavigationActive(false, tripId: activeTripId);
                      setState(() {
                        _isInternalNavigationActive = false;
                      });
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        _scrollToPassengersSection();
                      });
                    },
                  );
                }

                return RefreshIndicator(
                  color: const Color(0xFF082C69),
                  onRefresh: () async {
                    _loadTripDetails();
                  },
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const LocationGpsWarningCard(),

                        DriverDiagnosticsStatusBar(
                          isConnected: vm.isNetworkConnected,
                          lastSyncAt: vm.latestSuccessfulSyncAt,
                          versionLabel: vm.appVersionLabel,
                        ),

                        // Emergency Pending Banner
                        if (targetTrip.emergencyRequest?.status == 'pending') ...[
                          Container(
                            width: double.infinity,
                            margin: EdgeInsets.only(bottom: 14.h),
                            padding: EdgeInsets.all(12.w),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEE2E2),
                              borderRadius: BorderRadius.circular(12.r),
                              border: Border.all(color: const Color(0xFFDC2626), width: 1.2),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.warning_amber_rounded, color: const Color(0xFFDC2626), size: 22.sp),
                                SizedBox(width: 10.w),
                                Expanded(
                                  child: Text(
                                    isArabic
                                        ? "تم إرسال طلب إنهاء طوارئ للإدارة وهو قيد المراجعة"
                                        : "Emergency end request is pending admin approval",
                                    style: TextStyle(
                                      color: const Color(0xFFDC2626),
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

                        // D-02: Final stop skipped -> awaiting Operations manual close/settlement
                        if (targetTrip.lifecycle?.isFinalStopSkippedReview == true) ...[
                          Container(
                            key: const ValueKey('final_stop_skipped_review_banner'),
                            width: double.infinity,
                            margin: EdgeInsets.only(bottom: 14.h),
                            padding: EdgeInsets.all(12.w),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(12.r),
                              border: Border.all(color: const Color(0xFFD97706), width: 1.2),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.alt_route, color: const Color(0xFFB45309), size: 22.sp),
                                SizedBox(width: 10.w),
                                Expanded(
                                  child: Text(
                                    isArabic
                                        ? "تم توثيق تعذر الوصول للمحطة الأخيرة. الرحلة بانتظار مراجعة وإغلاق فريق العمليات ولن يتم إنهاؤها تلقائياً."
                                        : "Final stop skip documented. Trip is awaiting Operations review and manual close.",
                                    style: TextStyle(
                                      color: const Color(0xFF92400E),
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

                        // 1. Main Route Card
                        DriverTripMainRouteCard(
                          trip: targetTrip,
                          status: tripStatus,
                          statusLabel: statusLabel,
                          statusColor: statusColor,
                        ),

                        SizedBox(height: 12.h),

                        // 2. Secondary Info Cards (Duration & Passengers)
                        DriverTripSecondaryInfoCards(
                          trip: targetTrip,
                        ),

                        SizedBox(height: 14.h),

                        // 3. Route Timeline Section
                        DriverRouteTimelineWidget(
                          trip: targetTrip,
                          currentStopIndex: currentStopIndex,
                          tripStatus: tripStatus,
                        ),

                        SizedBox(height: 18.h),

                        // 4. Primary Gold CTA Button & Secondary Map Button
                        DriverTripActionButtons(
                          trip: targetTrip,
                          tripStatus: tripStatus,
                          onStartTrip: () => _handleStartTrip(targetTrip!),
                          onEnterNavigation: () {
                            vm.setInternalNavigationActive(true, tripId: targetTrip!.id);
                            setState(() {
                              _isInternalNavigationActive = true;
                            });
                          },
                          onViewMap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => TripRouteMapScreen(trip: targetTrip!),
                              ),
                            );
                          },
                          onOpenGoogleMaps: () {
                            final nextStop = NavigationLauncherHelper.resolveNextStop(targetTrip!);
                            if (nextStop != null) {
                              NavigationLauncherHelper.launchGoogleMapsNavigation(
                                lat: nextStop.lat,
                                lng: nextStop.lng,
                                stopName: nextStop.stopName,
                              );
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text("تعذر تحديد إحداثيات المحطة القادمة", style: TextStyle(fontFamily: 'Cairo')),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          },
                          onNavigateToFirstStop: NavigationLauncherHelper.canLaunchPreTripToFirstStop(targetTrip)
                              ? () => NavigationLauncherHelper.launchPreTripToFirstStop(targetTrip!)
                              : null,
                          onLateStartRequested: () => _handleLateStartRequested(targetTrip!),
                        ),

                        SizedBox(height: 20.h),

                        // 5. Station Passengers Section
                        _buildPassengersSection(targetTrip, vm),

                        // 6. Emergency End Button (when trip is started and not ended)
                        if (targetTrip.startedAt != null && targetTrip.endedAt == null && !(targetTrip.cancelled ?? false)) ...[
                          SizedBox(height: 16.h),
                          _buildEmergencyEndButton(context, targetTrip, vm),
                        ],

                        SizedBox(height: 20.h),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        if (vm.isActionLoading)
          Positioned.fill(
            child: Container(
              color: Colors.black.withValues(alpha: 0.35),
              child: const Center(
                child: CircularProgressIndicator(color: Color(0xFFF5A114)),
              ),
            ),
          ),
      ],
    ),
  );
  }

  void _scrollToPassengersSection() {
    final ctx = _passengersSectionKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    }
  }

  Widget _buildPassengersSection(Trip trip, ThisApplicationViewModel vm) {
    if (trip.id == null) return const SizedBox.shrink();
    return KeyedSubtree(
      key: _passengersSectionKey,
      child: StationPassengersWidget(plannedTripId: trip.id!),
    );
  }

  Widget _buildEmergencyEndButton(BuildContext context, Trip trip, ThisApplicationViewModel vm) {
    final isPending = trip.emergencyRequest?.status == 'pending';

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: isPending ? Colors.grey : const Color(0xFFDC2626),
          foregroundColor: Colors.white,
          padding: EdgeInsets.symmetric(vertical: 14.h),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14.r),
          ),
          elevation: 0,
        ),
        onPressed: isPending
            ? null
            : () {
                _showEmergencyModal(context, trip, vm);
              },
        icon: const Icon(Icons.warning_amber_rounded, color: Colors.white),
        label: Text(
          isPending ? "طلب إنهاء طوارئ قيد المراجعة" : "إنهاء طوارئ",
          style: TextStyle(
            color: Colors.white,
            fontSize: 15.sp,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
        ),
      ),
    );
  }

  void _showEmergencyModal(BuildContext context, Trip trip, ThisApplicationViewModel vm) {
    if (trip.emergencyRequest?.status == 'pending') return;

    String? selectedReasonKey;
    final noteController = TextEditingController();

    final fallbackReasons = [
      EmergencyReason(key: 'vehicle_breakdown', labelAr: 'عطل في المركبة'),
      EmergencyReason(key: 'traffic_accident', labelAr: 'حادث مروري'),
      EmergencyReason(key: 'driver_fatigue_or_medical', labelAr: 'حالة صحية طارئة للسائق'),
      EmergencyReason(key: 'severe_weather_hazard', labelAr: 'ظروف جوية سيئة أو طريق مغلق'),
      EmergencyReason(key: 'passenger_security_or_medical', labelAr: 'حالة أمنية أو طبية لراكب'),
      EmergencyReason(key: 'other_critical_blocker', labelAr: 'سبب قاهر آخر'),
    ];

    final reasons = vm.emergencyReasons.isNotEmpty ? vm.emergencyReasons : fallbackReasons;
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalContext, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 16.w,
                right: 16.w,
                top: 16.h,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16.h,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "طلب إنهاء رحلة طارئ",
                          style: TextStyle(
                            color: const Color(0xFFDC2626),
                            fontSize: 16.sp,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const Divider(),
                    SizedBox(height: 10.h),
                    Text(
                      "يرجى تحديد سبب إنهاء الطوارئ:",
                      style: TextStyle(
                        color: const Color(0xFF082C69),
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    SizedBox(height: 10.h),
                    if (vm.emergencyReasonsLoadingState.inLoading() && vm.emergencyReasons.isEmpty)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(16.0),
                          child: CircularProgressIndicator(color: Color(0xFF082C69)),
                        ),
                      )
                    else
                      ...reasons.map((reason) {
                        final isSelected = selectedReasonKey == reason.key;
                        return InkWell(
                          onTap: () {
                            setModalState(() {
                              selectedReasonKey = reason.key;
                            });
                          },
                          child: Container(
                            margin: EdgeInsets.symmetric(vertical: 4.h),
                            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                            decoration: BoxDecoration(
                              color: isSelected ? const Color(0xFFFEE2E8) : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(10.r),
                              border: Border.all(
                                color: isSelected ? const Color(0xFFDC2626) : const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                                  color: isSelected ? const Color(0xFFDC2626) : const Color(0xFF94A3B8),
                                  size: 20.sp,
                                ),
                                SizedBox(width: 10.w),
                                Expanded(
                                  child: Text(
                                    reason.displayName,
                                    style: TextStyle(
                                      color: isSelected ? const Color(0xFFDC2626) : const Color(0xFF082C69),
                                      fontSize: 14.sp,
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    SizedBox(height: 16.h),
                    Text(
                      "ملاحظات إضافية (اختياري):",
                      style: TextStyle(
                        color: const Color(0xFF082C69),
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    SizedBox(height: 8.h),
                    TextField(
                      controller: noteController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: "اكتب أي تفاصيل أخرى هنا...",
                        hintStyle: TextStyle(fontSize: 12.sp, color: const Color(0xFF94A3B8)),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10.r),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                        contentPadding: EdgeInsets.all(12.w),
                      ),
                    ),
                    SizedBox(height: 20.h),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFDC2626),
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                        ),
                        onPressed: isSubmitting
                            ? null
                            : () async {
                                if (selectedReasonKey == null || selectedReasonKey!.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text("يرجى اختيار سبب إنهاء الطوارئ", style: TextStyle(fontFamily: 'Cairo')),
                                      backgroundColor: Colors.orange,
                                    ),
                                  );
                                  return;
                                }

                                setModalState(() {
                                  isSubmitting = true;
                                });

                                try {
                                  await vm.sendEmergencyEndRequestEndpoint(
                                    trip.id!,
                                    selectedReasonKey!,
                                    note: noteController.text,
                                  );

                                  if (ctx.mounted) {
                                    Navigator.pop(ctx);
                                  }

                                  vm.getPlannedTripDetailsEndpoint(trip.id!);
                                  vm.getDriverTripsEndpoint();

                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          "تم إرسال طلب إنهاء الطوارئ للإدارة للمراجعة",
                                          style: TextStyle(fontFamily: 'Cairo'),
                                        ),
                                        backgroundColor: Colors.green,
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  final errStr = e.toString();
                                  String displayMsg = "تعذر إرسال طلب إنهاء الطوارئ، حاول مرة أخرى";
                                  Color snackColor = Colors.red;

                                  if (errStr.contains("قيد المراجعة") ||
                                      errStr.contains("already") ||
                                      errStr.contains("pending") ||
                                      errStr.contains("بالفعل")) {
                                    displayMsg = "يوجد طلب إنهاء طوارئ قيد المراجعة بالفعل";
                                    snackColor = Colors.orange;
                                    if (ctx.mounted) {
                                      Navigator.pop(ctx);
                                    }
                                    vm.getPlannedTripDetailsEndpoint(trip.id!);
                                    vm.getDriverTripsEndpoint();
                                  }

                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(displayMsg, style: const TextStyle(fontFamily: 'Cairo')),
                                        backgroundColor: snackColor,
                                      ),
                                    );
                                  }
                                } finally {
                                  if (ctx.mounted) {
                                    setModalState(() {
                                      isSubmitting = false;
                                    });
                                  }
                                }
                              },
                        child: isSubmitting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : Text(
                                "إرسال طلب إنهاء الطوارئ",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
