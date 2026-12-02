import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../model/trip_history_item.dart';
import '../../services/service_locator.dart';
import '../../utils/app_theme.dart';
import '../../view_models/this_application_view_model.dart';
import 'trip_time_line_screen.dart';

enum TripStatusFilter { all, completed, cancelled }

class TripHistoryScreen extends StatefulWidget {
  const TripHistoryScreen({super.key});

  @override
  State<TripHistoryScreen> createState() => _TripHistoryScreenState();
}

class _TripHistoryScreenState extends State<TripHistoryScreen> {
  bool _isLoading = true;
  String? _errorMessage;

  List<TripHistoryItem> _completedTrips = [];
  List<TripHistoryItem> _cancelledTrips = [];

  TripStatusFilter _selectedStatusFilter = TripStatusFilter.all;
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final vm = serviceLocator<ThisApplicationViewModel>();
    try {
      // Load wallet summary in parallel to ensure totalEarnings is fresh
      vm.getDriverWalletPaymentsEndpoint();

      // Fetch completed and cancelled trips
      final results = await Future.wait([
        vm.getTripHistoryEndpoint('completed'),
        vm.getTripHistoryEndpoint('cancelled'),
      ]);

      if (mounted) {
        setState(() {
          _completedTrips = results[0].history;
          _cancelledTrips = results[1].history;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll("Exception: ", "");
          _isLoading = false;
        });
      }
    }
  }

  List<TripHistoryItem> _getFilteredTrips() {
    List<TripHistoryItem> list = [];
    switch (_selectedStatusFilter) {
      case TripStatusFilter.all:
        list = [..._completedTrips, ..._cancelledTrips];
        break;
      case TripStatusFilter.completed:
        list = [..._completedTrips];
        break;
      case TripStatusFilter.cancelled:
        list = [..._cancelledTrips];
        break;
    }

    // Sort descending by planned date and ID
    list.sort((a, b) {
      final dateA = a.plannedDate ?? '';
      final dateB = b.plannedDate ?? '';
      final comp = dateB.compareTo(dateA);
      if (comp != 0) return comp;
      return (b.plannedTripId ?? 0).compareTo(a.plannedTripId ?? 0);
    });

    // Date filter
    if (_selectedDate != null) {
      final selectedDateStr = DateFormat('yyyy-MM-dd').format(_selectedDate!);
      list = list.where((item) {
        if (item.plannedDate == null) return false;
        return item.plannedDate!.startsWith(selectedDateStr);
      }).toList();
    }

    return list;
  }

  int _calculateTripsThisWeek() {
    final now = DateTime.now();
    final int weekday = now.weekday; // 1 = Monday ... 7 = Sunday
    // Starting Saturday as week start in Egypt / region
    final startOfWeek = DateTime(now.year, now.month, now.day).subtract(Duration(days: (weekday + 1) % 7));
    final endOfWeek = startOfWeek.add(const Duration(days: 7));

    int count = 0;
    for (var trip in _completedTrips) {
      if (trip.cancelledAt != null) continue;
      if (trip.plannedDate != null) {
        try {
          final d = DateTime.parse(trip.plannedDate!);
          if (!d.isBefore(startOfWeek) && d.isBefore(endOfWeek)) {
            count++;
          }
        } catch (_) {}
      }
    }
    return count;
  }

  String _formatDate(String? raw, bool isArabic) {
    if (raw == null || raw.isEmpty) return '--';
    try {
      final dt = DateTime.parse(raw).toLocal();
      return DateFormat('d MMMM yyyy', isArabic ? 'ar' : 'en').format(dt);
    } catch (_) {
      return raw;
    }
  }

  String _formatTimeOnly(String? raw, bool isArabic) {
    if (raw == null || raw.isEmpty) return '--';
    try {
      final dt = DateTime.parse(raw).toLocal();
      return DateFormat('hh:mm a', isArabic ? 'ar' : 'en').format(dt);
    } catch (_) {
      return raw;
    }
  }

  String _formatCurrency(double? val, bool isArabic) {
    final suffix = isArabic ? " ج.م" : " EGP";
    if (val == null) return "--";
    if (val == val.roundToDouble()) {
      return "${val.toInt()}$suffix";
    }
    return "${val.toStringAsFixed(1)}$suffix";
  }

  Future<void> _pickFilterDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppTheme.beepgoDarkNavy,
              onPrimary: Colors.white,
              onSurface: AppTheme.beepgoDarkNavy,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final vm = Provider.of<ThisApplicationViewModel>(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(
            isArabic ? Icons.arrow_forward_ios : Icons.arrow_back_ios,
            color: AppTheme.beepgoDarkNavy,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "BeepGo",
          style: TextStyle(
            color: AppTheme.beepgoDarkNavy,
            fontWeight: FontWeight.w900,
            fontSize: 22.sp,
            fontFamily: 'Cairo',
          ),
        ),
      ),
      body: Directionality(
        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
        child: RefreshIndicator(
          color: AppTheme.beepgoDarkNavy,
          onRefresh: _loadData,
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: AppTheme.beepgoDarkNavy),
                )
              : _errorMessage != null
                  ? _buildErrorState(_errorMessage!, _loadData, isArabic)
                  : CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Screen Title Section
                                _buildTitleSection(isArabic),

                                SizedBox(height: 16.h),

                                // Filters Row
                                _buildFiltersRow(isArabic),

                                SizedBox(height: 16.h),

                                // Summary Card
                                _buildSummaryCard(vm, isArabic),

                                SizedBox(height: 16.h),
                              ],
                            ),
                          ),
                        ),

                        // Trip History Cards List
                        _buildTripsListSliver(isArabic),

                        SliverToBoxAdapter(
                          child: SizedBox(height: 24.h),
                        ),
                      ],
                    ),
        ),
      ),
    );
  }

  Widget _buildTitleSection(bool isArabic) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isArabic ? "سجل الرحلات" : "Trip History",
          style: TextStyle(
            color: AppTheme.beepgoDarkNavy,
            fontSize: 20.sp,
            fontWeight: FontWeight.w800,
            fontFamily: 'Cairo',
          ),
        ),
        SizedBox(height: 2.h),
        Text(
          isArabic ? "عرض وإدارة جميع رحلاتك السابقة" : "View and manage all your past trips",
          style: TextStyle(
            color: const Color(0xFF64748B),
            fontSize: 13.sp,
            fontFamily: 'Cairo',
          ),
        ),
      ],
    );
  }

  Widget _buildFiltersRow(bool isArabic) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          // All Chip
          _buildFilterChip(
            label: isArabic ? "الكل" : "All",
            isSelected: _selectedStatusFilter == TripStatusFilter.all,
            activeBgColor: AppTheme.beepgoDarkNavy,
            activeTextColor: Colors.white,
            onTap: () {
              setState(() {
                _selectedStatusFilter = TripStatusFilter.all;
              });
            },
          ),
          SizedBox(width: 8.w),

          // Completed Chip
          _buildFilterChip(
            label: isArabic ? "مكتملة" : "Completed",
            isSelected: _selectedStatusFilter == TripStatusFilter.completed,
            activeBgColor: const Color(0xFFE8F8F0),
            activeTextColor: const Color(0xFF00C853),
            onTap: () {
              setState(() {
                _selectedStatusFilter = TripStatusFilter.completed;
              });
            },
          ),
          SizedBox(width: 8.w),

          // Cancelled Chip
          _buildFilterChip(
            label: isArabic ? "ملغاة" : "Cancelled",
            isSelected: _selectedStatusFilter == TripStatusFilter.cancelled,
            activeBgColor: const Color(0xFFFEE2E2),
            activeTextColor: const Color(0xFFEF4444),
            onTap: () {
              setState(() {
                _selectedStatusFilter = TripStatusFilter.cancelled;
              });
            },
          ),
          SizedBox(width: 12.w),

          // Date Filter Button
          InkWell(
            onTap: () => _pickFilterDate(context),
            borderRadius: BorderRadius.circular(20.r),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
              decoration: BoxDecoration(
                color: _selectedDate != null ? const Color(0xFFEFF6FF) : Colors.white,
                borderRadius: BorderRadius.circular(20.r),
                border: Border.all(
                  color: _selectedDate != null ? const Color(0xFF2563EB) : const Color(0xFFCBD5E1),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 14,
                    color: _selectedDate != null ? const Color(0xFF2563EB) : const Color(0xFF64748B),
                  ),
                  SizedBox(width: 6.w),
                  Text(
                    _selectedDate != null
                        ? DateFormat('d MMM', isArabic ? 'ar' : 'en').format(_selectedDate!)
                        : (isArabic ? "جميع التواريخ" : "All Dates"),
                    style: TextStyle(
                      color: _selectedDate != null ? const Color(0xFF2563EB) : const Color(0xFF475569),
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  if (_selectedDate != null) ...[
                    SizedBox(width: 4.w),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedDate = null;
                        });
                      },
                      child: const Icon(Icons.close, size: 14, color: Color(0xFF2563EB)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool isSelected,
    required Color activeBgColor,
    required Color activeTextColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20.r),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 7.h),
        decoration: BoxDecoration(
          color: isSelected ? activeBgColor : Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(
            color: isSelected ? activeBgColor : const Color(0xFFCBD5E1),
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: activeBgColor.withValues(alpha: 0.2),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  )
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? activeTextColor : const Color(0xFF64748B),
            fontSize: 13.sp,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
            fontFamily: 'Cairo',
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard(ThisApplicationViewModel vm, bool isArabic) {
    final tripsThisWeek = _calculateTripsThisWeek();
    final totalEarnings = vm.driverWalletSummary?.totalEarnings;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 18.h),
      decoration: BoxDecoration(
        color: AppTheme.beepgoDarkNavy,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: AppTheme.beepgoDarkNavy.withValues(alpha: 0.2),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          // Trips this week
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isArabic ? "إجمالي الرحلات هذا الأسبوع" : "Trips This Week",
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12.sp,
                    fontFamily: 'Cairo',
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  "$tripsThisWeek",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22.sp,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'Cairo',
                  ),
                ),
              ],
            ),
          ),

          Container(
            height: 40.h,
            width: 1,
            color: Colors.white24,
          ),

          // Total Earnings (truthfully labeled as canonical driver wallet earnings)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: isArabic ? 16.w : 0, left: isArabic ? 0 : 16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isArabic ? "إجمالي الأرباح" : "Total Earnings",
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12.sp,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    _formatCurrency(totalEarnings, isArabic),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20.sp,
                      fontWeight: FontWeight.w900,
                      fontFamily: 'Cairo',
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

  Widget _buildTripsListSliver(bool isArabic) {
    final trips = _getFilteredTrips();

    if (trips.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 48.h),
          child: _buildEmptyState(
            isArabic ? "لا توجد رحلات مطابقة في السجل" : "No matching trips in history",
          ),
        ),
      );
    }

    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final item = trips[index];
            return Padding(
              padding: EdgeInsets.only(bottom: 12.h),
              child: _buildTripCard(item, isArabic),
            );
          },
          childCount: trips.length,
        ),
      ),
    );
  }

  Widget _buildTripCard(TripHistoryItem item, bool isArabic) {
    final isCancelled = item.cancelledAt != null;
    final statusColor = isCancelled ? const Color(0xFFEF4444) : const Color(0xFF00C853);
    final statusBgColor = isCancelled ? const Color(0xFFFEE2E2) : const Color(0xFFE8F8F0);
    final statusText = isCancelled ? (isArabic ? "ملغاة" : "Cancelled") : (isArabic ? "مكتملة" : "Completed");

    // Per-trip revenue: only display real value if provided; otherwise "--" (never fake 0)
    final revenueDisplay = item.revenue != null ? _formatCurrency(item.revenue, isArabic) : "--";

    return InkWell(
      onTap: () {
        final tripId = item.plannedTripId;
        if (tripId != null && tripId > 0) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => TripTimelineScreen(tripID: tripId),
            ),
          );
        }
      },
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row: Trip Number Badge + Date + Status Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(6.r),
                      ),
                      child: Text(
                        "#${item.plannedTripId ?? ''}",
                        style: TextStyle(
                          color: AppTheme.beepgoDarkNavy,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Text(
                      _formatDate(item.plannedDate, isArabic),
                      style: TextStyle(
                        color: const Color(0xFF64748B),
                        fontSize: 12.sp,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: statusBgColor,
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ],
            ),

            SizedBox(height: 12.h),

            // Route Name Title
            Text(
              item.route?.name ?? (isArabic ? "رحلة مجدولة" : "Scheduled Trip"),
              style: TextStyle(
                color: AppTheme.beepgoDarkNavy,
                fontSize: 15.sp,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),

            SizedBox(height: 12.h),
            const Divider(color: Color(0xFFF1F5F9), height: 1, thickness: 1),
            SizedBox(height: 12.h),

            // 3 Key Info Items Row
            Row(
              children: [
                // 1. Passengers
                Expanded(
                  child: _buildMetricItem(
                    label: isArabic ? "عدد الركاب" : "Passengers",
                    value: "${item.reservationsCount ?? 0} ${isArabic ? 'راكب' : 'passengers'}",
                    icon: Icons.people_outline,
                  ),
                ),

                // 2. Departure Time
                Expanded(
                  child: _buildMetricItem(
                    label: isArabic ? "وقت المغادرة" : "Departure",
                    value: _formatTimeOnly(item.scheduledStartTime ?? item.startedAt, isArabic),
                    icon: Icons.access_time,
                  ),
                ),

                // 3. Trip Revenue / Earnings
                Expanded(
                  child: _buildMetricItem(
                    label: isArabic ? "أرباح الرحلة" : "Earnings",
                    value: revenueDisplay,
                    icon: Icons.account_balance_wallet_outlined,
                  ),
                ),
              ],
            ),

            // Cancellation reason banner if available
            if (isCancelled && item.cancellationReason != null && item.cancellationReason!.isNotEmpty) ...[
              SizedBox(height: 12.h),
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(10.w),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1F2),
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(color: const Color(0xFFFECDD3)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline, color: Color(0xFFEF4444), size: 16),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Text(
                        "${isArabic ? 'سبب الإلغاء:' : 'Reason:'} ${item.cancellationReason!}",
                        style: TextStyle(
                          color: const Color(0xFF991B1B),
                          fontSize: 12.sp,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMetricItem({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: const Color(0xFF94A3B8)),
            SizedBox(width: 4.w),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: const Color(0xFF64748B),
                  fontSize: 11.sp,
                  fontFamily: 'Cairo',
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        SizedBox(height: 4.h),
        Text(
          value,
          style: TextStyle(
            color: AppTheme.beepgoDarkNavy,
            fontSize: 13.sp,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildEmptyState(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.history_outlined, size: 54, color: const Color(0xFFCBD5E1)),
          SizedBox(height: 12.h),
          Text(
            message,
            style: TextStyle(
              color: AppTheme.beepgoDarkNavy,
              fontSize: 15.sp,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(String error, VoidCallback onRetry, bool isArabic) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 50, color: Colors.red),
            SizedBox(height: 12.h),
            Text(
              error,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.beepgoDarkNavy,
                fontSize: 14.sp,
                fontFamily: 'Cairo',
              ),
            ),
            SizedBox(height: 16.h),
            ElevatedButton.icon(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.beepgoDarkNavy,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
              ),
              icon: const Icon(Icons.refresh, color: Colors.white, size: 18),
              label: Text(
                isArabic ? "إعادة المحاولة" : "Retry",
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
