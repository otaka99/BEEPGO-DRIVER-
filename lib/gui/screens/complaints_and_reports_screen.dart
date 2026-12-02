import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../utils/app_theme.dart';
import '../../view_models/this_application_view_model.dart';
import '../../model/driver_complaint_suggestion_item.dart';
import '../../model/driver_support_ticket_item.dart';
import '../../utils/support_attachment_helper.dart';
import 'package:image_picker/image_picker.dart';
import 'support_chat_detail_screen.dart';

class ComplaintsAndReportsScreen extends StatefulWidget {
  const ComplaintsAndReportsScreen({super.key});

  @override
  State<ComplaintsAndReportsScreen> createState() => _ComplaintsAndReportsScreenState();
}

class _ComplaintsAndReportsScreenState extends State<ComplaintsAndReportsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final ScrollController _complaintScrollController = ScrollController();

  // Complaint state
  String? _selectedComplaintType;
  int? _selectedSuggestionId;
  final TextEditingController _complaintTitleController = TextEditingController();
  final TextEditingController _complaintDescController = TextEditingController();

  String? _complaintTypeErr;
  String? _complaintTitleErr;
  String? _complaintDescErr;

  final List<String> _complaintTypes = [
    "مشكلة في الرحلة",
    "مشكلة في المركبة",
    "مشكلة في الحساب",
    "مشكلة في الدفع",
    "مشكلة في التطبيق",
    "أخرى",
  ];

  // Report state
  String? _selectedReportType;
  final TextEditingController _reportDescController = TextEditingController();

  String? _reportTypeErr;
  String? _reportDescErr;

  final ImagePicker _imagePicker = ImagePicker();
  final List<String> _complaintAttachmentPaths = [];
  final List<String> _reportAttachmentPaths = [];

  final List<String> _reportTypes = [
    "مشكلة في راكب",
    "مشكلة في محطة",
    "عطل في المركبة",
    "حادث أو طارئ",
    "مشكلة في الطريق",
    "مشكلة في التطبيق",
    "تأخير في الرحلة",
    "أخرى",
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) {
        setState(() {});
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
      vm.getComplaintSuggestionsEndpoint();
      vm.getMySupportTicketsEndpoint();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _complaintScrollController.dispose();
    _complaintTitleController.dispose();
    _complaintDescController.dispose();
    _reportDescController.dispose();
    super.dispose();
  }

  String mapComplaintCategoryToApi(String selected) {
    switch (selected) {
      case "مشكلة في الرحلة":
        return "trip";
      case "مشكلة في المركبة":
        return "vehicle";
      case "مشكلة في الحساب":
        return "account";
      case "مشكلة في الدفع":
        return "payment";
      case "مشكلة في التطبيق":
        return "app";
      default:
        return "other";
    }
  }

  String mapReportCategoryToApi(String selected) {
    switch (selected) {
      case "مشكلة في راكب":
        return "passenger";
      case "مشكلة في محطة":
        return "station";
      case "عطل في المركبة":
        return "vehicle_breakdown";
      case "حادث أو طارئ":
        return "emergency";
      case "مشكلة في الطريق":
        return "road";
      case "مشكلة في التطبيق":
        return "app";
      case "تأخير في الرحلة":
        return "delay";
      default:
        return "other";
    }
  }

  static String mapCategoryToArabic(String category) {
    switch (category.toLowerCase()) {
      case "trip":
        return "مشكلة في الرحلة";
      case "vehicle":
        return "مشكلة في المركبة";
      case "account":
        return "مشكلة في الحساب";
      case "payment":
        return "مشكلة في الدفع";
      case "app":
        return "مشكلة في التطبيق";
      case "passenger":
        return "مشكلة في راكب";
      case "station":
        return "مشكلة في محطة";
      case "vehicle_breakdown":
        return "عطل في المركبة";
      case "emergency":
        return "حادث أو طارئ";
      case "road":
        return "مشكلة في الطريق";
      case "delay":
        return "تأخير في الرحلة";
      case "other":
      default:
        return "أخرى";
    }
  }

  void _onSuggestionSelected(DriverComplaintSuggestionItem item) {
    setState(() {
      _selectedSuggestionId = item.id;
      
      String category = "أخرى";
      String matchText = (item.problemType + " " + item.title).toLowerCase();
      if (matchText.contains("رحلة") || matchText.contains("trip")) {
        category = "مشكلة في الرحلة";
      } else if (matchText.contains("مركبة") || matchText.contains("vehicle")) {
        category = "مشكلة في المركبة";
      } else if (matchText.contains("حساب") || matchText.contains("account")) {
        category = "مشكلة في الحساب";
      } else if (matchText.contains("دفع") || matchText.contains("payment")) {
        category = "مشكلة في الدفع";
      } else if (matchText.contains("تطبيق") || matchText.contains("app")) {
        category = "مشكلة في التطبيق";
      }
      _selectedComplaintType = category;
      _complaintTypeErr = null;
      _complaintTitleController.text = item.question;
      _complaintTitleErr = null;
    });

    if (_complaintScrollController.hasClients) {
      _complaintScrollController.animateTo(
        _complaintScrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  int? _resolveCurrentOrRecentTripId(ThisApplicationViewModel vm) {
    if (vm.activeRunningTrip?.id != null) {
      return vm.activeRunningTrip!.id;
    }
    if (vm.plannedTrip?.id != null) {
      return vm.plannedTrip!.id;
    }
    if (vm.myTrips.isNotEmpty) {
      return vm.myTrips.first.id;
    }
    return null;
  }

  Future<void> _pickAttachment(bool isComplaint) async {
    final list = isComplaint ? _complaintAttachmentPaths : _reportAttachmentPaths;
    if (list.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("الحد الأقصى للمرفقات هو 5 صور", style: TextStyle(fontFamily: 'Cairo')),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    try {
      final XFile? picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;

      final int bytes = await picked.length();
      final validation = SupportAttachmentHelper.validateImage(
        filePath: picked.path,
        sizeBytes: bytes,
      );

      if (!validation.isValid) {
        final msg = validation.errorMessage ?? "صيغة أو حجم الصورة غير مدعوم";
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg, style: const TextStyle(fontFamily: 'Cairo')),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }

      setState(() {
        list.add(picked.path);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("تعذر اختيار الصورة: $e", style: const TextStyle(fontFamily: 'Cairo')),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _removeAttachment(bool isComplaint, int index) {
    setState(() {
      if (isComplaint) {
        if (index >= 0 && index < _complaintAttachmentPaths.length) {
          _complaintAttachmentPaths.removeAt(index);
        }
      } else {
        if (index >= 0 && index < _reportAttachmentPaths.length) {
          _reportAttachmentPaths.removeAt(index);
        }
      }
    });
  }

  Widget _buildAttachmentsSection(bool isComplaint) {
    final list = isComplaint ? _complaintAttachmentPaths : _reportAttachmentPaths;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "إرفاق صور (اختياري - حد أقصى 5)",
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo',
                  color: Colors.black87,
                ),
              ),
              if (list.length < 5)
                InkWell(
                  onTap: () => _pickAttachment(isComplaint),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.add_photo_alternate_outlined, size: 16.w, color: AppTheme.primary),
                        SizedBox(width: 4.w),
                        Text(
                          "إضافة صورة",
                          style: TextStyle(
                            fontSize: 11.sp,
                            fontFamily: 'Cairo',
                            color: AppTheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          if (list.isNotEmpty) ...[
            SizedBox(height: 10.h),
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: List.generate(list.length, (idx) {
                final path = list[idx];
                final fileName = SupportAttachmentHelper.extractExtension(path);
                return Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.image, size: 14.w, color: Colors.grey.shade700),
                      SizedBox(width: 4.w),
                      Text(
                        "صورة ${idx + 1}.$fileName",
                        style: TextStyle(fontSize: 10.sp, fontFamily: 'Cairo', color: Colors.black87),
                      ),
                      SizedBox(width: 6.w),
                      InkWell(
                        onTap: () => _removeAttachment(isComplaint, idx),
                        child: Icon(Icons.close, size: 14.w, color: Colors.redAccent),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ],
        ],
      ),
    );
  }

  void _submitComplaint() async {
    setState(() {
      _complaintTypeErr = _selectedComplaintType == null ? "برجاء اختيار نوع المشكلة" : null;
      _complaintTitleErr = _complaintTitleController.text.trim().isEmpty ? "برجاء كتابة عنوان الشكوى" : null;
      _complaintDescErr = _complaintDescController.text.trim().isEmpty ? "برجاء كتابة وصف الشكوى" : null;
    });

    if (_complaintTypeErr == null && _complaintTitleErr == null && _complaintDescErr == null) {
      final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
      final tripId = _resolveCurrentOrRecentTripId(vm);
      final payload = <String, dynamic>{
        "ticket_type": "complaint",
        "suggestion_id": _selectedSuggestionId,
        "category": mapComplaintCategoryToApi(_selectedComplaintType!),
        "title": _complaintTitleController.text.trim(),
        "description": _complaintDescController.text.trim(),
      };
      if (tripId != null) {
        payload["planned_trip_id"] = tripId;
      }

      bool success = await vm.createSupportTicketEndpoint(
        payload,
        attachmentPaths: _complaintAttachmentPaths.isNotEmpty ? List.from(_complaintAttachmentPaths) : null,
      );
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("تم إرسال الشكوى بنجاح", style: TextStyle(fontFamily: 'Cairo')),
            backgroundColor: Colors.green,
          ),
        );
        setState(() {
          _selectedComplaintType = null;
          _selectedSuggestionId = null;
          _complaintTitleController.clear();
          _complaintDescController.clear();
          _complaintAttachmentPaths.clear();
        });
        vm.getMySupportTicketsEndpoint();
        _tabController.animateTo(2);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("تعذر إرسال الشكوى، حاول مرة أخرى", style: TextStyle(fontFamily: 'Cairo')),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _submitReport() async {
    setState(() {
      _reportTypeErr = _selectedReportType == null ? "برجاء اختيار نوع البلاغ" : null;
      _reportDescErr = _reportDescController.text.trim().isEmpty ? "برجاء كتابة وصف البلاغ" : null;
    });

    if (_reportTypeErr == null && _reportDescErr == null) {
      final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
      final tripId = _resolveCurrentOrRecentTripId(vm);
      final payload = <String, dynamic>{
        "ticket_type": "report",
        "category": mapReportCategoryToApi(_selectedReportType!),
        "description": _reportDescController.text.trim(),
      };
      if (tripId != null) {
        payload["planned_trip_id"] = tripId;
      }

      bool success = await vm.createSupportTicketEndpoint(
        payload,
        attachmentPaths: _reportAttachmentPaths.isNotEmpty ? List.from(_reportAttachmentPaths) : null,
      );
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("تم إرسال البلاغ بنجاح", style: TextStyle(fontFamily: 'Cairo')),
            backgroundColor: Colors.green,
          ),
        );
        setState(() {
          _selectedReportType = null;
          _reportDescController.clear();
          _reportAttachmentPaths.clear();
        });
        vm.getMySupportTicketsEndpoint();
        _tabController.animateTo(2);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("تعذر إرسال البلاغ، حاول مرة أخرى", style: TextStyle(fontFamily: 'Cairo')),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _showTicketDetails(int ticketId) {
    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    DriverSupportTicketItem? item;
    try {
      item = vm.mySupportTickets.firstWhere((t) => t.id == ticketId);
    } catch (_) {}

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SupportChatDetailScreen(
          ticketId: ticketId,
          title: item?.title ?? (item != null ? mapCategoryToArabic(item.category) : "محادثة الدعم"),
          status: item?.status ?? 'open',
        ),
      ),
    ).then((_) {
      vm.getMySupportTicketsEndpoint();
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = Provider.of<ThisApplicationViewModel>(context);

    return Scaffold(
      backgroundColor: const Color(0xFF060B1E), 
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.only(bottom: 28.h),
            decoration: const BoxDecoration(
              color: Color(0xFF060B1E),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildHeaderCircleButton(
                      icon: Icons.headset_mic_outlined,
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text("سيتم إتاحة الدعم المباشر قريباً", style: TextStyle(fontFamily: 'Cairo')),
                            backgroundColor: Color(0xFFFF9F1C),
                          ),
                        );
                      },
                    ),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            "الشكاوى والبلاغات",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18.sp,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Cairo',
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Text(
                            "نساعدك في حل مشكلتك بسرعة",
                            style: TextStyle(
                              color: const Color(0xFF8E9BAE),
                              fontSize: 11.sp,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildHeaderCircleButton(
                      icon: Icons.arrow_forward,
                      onTap: () {
                        Navigator.pop(context);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),

          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC), 
                borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
                child: Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.only(top: 20.h, left: 16.w, right: 16.w),
                      child: _buildTabsBar(),
                    ),
                    
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          _buildOpenComplaintTab(vm),
                          _buildSubmitReportTab(vm),
                          _buildMyRequestsTab(vm),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderCircleButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20.r),
      child: Container(
        width: 38.w,
        height: 38.w,
        decoration: BoxDecoration(
          color: const Color(0xFF131A30),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFFF9F1C), width: 1.5),
        ),
        child: Icon(
          icon,
          color: const Color(0xFFFF9F1C),
          size: 18.w,
        ),
      ),
    );
  }

  Widget _buildTabsBar() {
    return Container(
      height: 50.h,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 3),
          )
        ],
      ),
      child: TabBar(
        controller: _tabController,
        indicatorColor: const Color(0xFFFF9F1C),
        indicatorSize: TabBarIndicatorSize.tab,
        indicatorPadding: EdgeInsets.symmetric(horizontal: 12.w),
        labelColor: const Color(0xFFFF9F1C),
        unselectedLabelColor: const Color(0xFF8E9BAE),
        labelStyle: TextStyle(
          fontSize: 11.sp,
          fontWeight: FontWeight.bold,
          fontFamily: 'Cairo',
        ),
        unselectedLabelStyle: TextStyle(
          fontSize: 11.sp,
          fontWeight: FontWeight.bold,
          fontFamily: 'Cairo',
        ),
        tabs: [
          Tab(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.edit_outlined, size: 14.w),
                SizedBox(width: 4.w),
                const Text("فتح شكوى"),
              ],
            ),
          ),
          Tab(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.warning_amber_outlined, size: 14.w),
                SizedBox(width: 4.w),
                const Text("إرسال بلاغ"),
              ],
            ),
          ),
          Tab(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.inventory_2_outlined, size: 14.w),
                SizedBox(width: 4.w),
                const Text("طلباتي"),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOpenComplaintTab(ThisApplicationViewModel vm) {
    return SingleChildScrollView(
      controller: _complaintScrollController,
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      child: Column(
        children: [
          _buildQuickSuggestionsCard(vm),
          SizedBox(height: 16.h),
          _buildComplaintDetailsCard(vm),
        ],
      ),
    );
  }

  Widget _buildSubmitReportTab(ThisApplicationViewModel vm) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      child: Column(
        children: [
          _buildReportDetailsCard(vm),
        ],
      ),
    );
  }

  Widget _buildMyRequestsTab(ThisApplicationViewModel vm) {
    return RefreshIndicator(
      onRefresh: () async {
        await vm.getMySupportTicketsEndpoint();
      },
      color: AppTheme.beepgoAccentYellow,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
        child: Column(
          children: [
            _buildMyRequestsCard(vm),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickSuggestionsCard(ThisApplicationViewModel vm) {
    if (vm.complaintSuggestionsLoadingState.inLoading()) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(24.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: const Center(
          child: CircularProgressIndicator(color: AppTheme.beepgoAccentYellow),
        ),
      );
    }

    if (vm.complaintSuggestions.isEmpty) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.01),
              blurRadius: 8,
              offset: const Offset(0, 3),
            )
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  "حلول ومقترحات شائعة",
                  style: TextStyle(
                    color: AppTheme.beepgoDarkNavy,
                    fontSize: 13.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
                SizedBox(width: 6.w),
                Icon(Icons.bolt, color: const Color(0xFFFF9F1C), size: 18.w),
              ],
            ),
            SizedBox(height: 16.h),
            Center(
              child: Text(
                "لا توجد مقترحات حالياً",
                style: TextStyle(
                  color: const Color(0xFF8E9BAE),
                  fontSize: 12.sp,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.01),
            blurRadius: 8,
            offset: const Offset(0, 3),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                "حلول ومقترحات شائعة",
                style: TextStyle(
                  color: AppTheme.beepgoDarkNavy,
                  fontSize: 13.sp,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo',
                ),
              ),
              SizedBox(width: 6.w),
              Icon(Icons.bolt, color: const Color(0xFFFF9F1C), size: 18.w),
            ],
          ),
          SizedBox(height: 12.h),
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: vm.complaintSuggestions.length,
            itemBuilder: (context, index) {
              final suggestion = vm.complaintSuggestions[index];
              return Container(
                margin: EdgeInsets.only(bottom: 8.h),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    title: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        suggestion.title,
                        style: TextStyle(
                          color: AppTheme.beepgoDarkNavy,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                    subtitle: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        suggestion.question,
                        style: TextStyle(
                          color: AppTheme.normalGrey,
                          fontSize: 11.sp,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                    childrenPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          suggestion.solution,
                          style: TextStyle(
                            color: AppTheme.darkGrey,
                            fontSize: 11.sp,
                            height: 1.4,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => _onSuggestionSelected(suggestion),
                          icon: const Icon(Icons.arrow_back, size: 12, color: Color(0xFFFF9F1C)),
                          label: Text(
                            "لم تحل المشكلة؟ أرسل شكوى",
                            style: TextStyle(
                              color: const Color(0xFFFF9F1C),
                              fontSize: 11.sp,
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
          ),
        ],
      ),
    );
  }

  Widget _buildComplaintDetailsCard(ThisApplicationViewModel vm) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.01),
            blurRadius: 8,
            offset: const Offset(0, 3),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.end, 
            children: [
              Text(
                "تفاصيل الشكوى",
                style: TextStyle(
                  color: AppTheme.beepgoDarkNavy,
                  fontSize: 13.sp,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo',
                ),
              ),
              SizedBox(width: 6.w),
              Icon(Icons.description_outlined, color: const Color(0xFFFF9F1C), size: 18.w),
            ],
          ),
          SizedBox(height: 16.h),

          _buildInputRow(
            label: "نوع المشكلة",
            inputWidget: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildDropdownField(
                  value: _selectedComplaintType,
                  hint: "اختر نوع المشكلة",
                  items: _complaintTypes,
                  icon: Icons.local_offer_outlined,
                  onChanged: (val) {
                    setState(() {
                      _selectedComplaintType = val;
                      _complaintTypeErr = null;
                    });
                  },
                  hasError: _complaintTypeErr != null,
                ),
                if (_complaintTypeErr != null) ...[
                  SizedBox(height: 4.h),
                  Text(
                    _complaintTypeErr!,
                    textAlign: TextAlign.right,
                    style: TextStyle(color: Colors.redAccent, fontSize: 10.sp, fontFamily: 'Cairo'),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: 12.h),

          _buildInputRow(
            label: "عنوان الشكوى",
            inputWidget: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildTextField(
                  controller: _complaintTitleController,
                  hint: "اكتب عنواناً مختصراً للشكوى",
                  icon: Icons.title_outlined,
                  hasError: _complaintTitleErr != null,
                  onChanged: (_) {
                    if (_complaintTitleErr != null) {
                      setState(() {
                        _complaintTitleErr = null;
                      });
                    }
                  },
                ),
                if (_complaintTitleErr != null) ...[
                  SizedBox(height: 4.h),
                  Text(
                    _complaintTitleErr!,
                    textAlign: TextAlign.right,
                    style: TextStyle(color: Colors.redAccent, fontSize: 10.sp, fontFamily: 'Cairo'),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: 12.h),

          _buildInputRow(
            label: "وصف الشكوى",
            alignStart: true,
            inputWidget: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildTextAreaField(
                  controller: _complaintDescController,
                  hint: "يرجى وصف المشكلة بالتفصيل...",
                  icon: Icons.edit_outlined,
                  hasError: _complaintDescErr != null,
                  onChanged: (_) {
                    if (_complaintDescErr != null) {
                      setState(() {
                        _complaintDescErr = null;
                      });
                    }
                  },
                ),
                if (_complaintDescErr != null) ...[
                  SizedBox(height: 4.h),
                  Text(
                    _complaintDescErr!,
                    textAlign: TextAlign.right,
                    style: TextStyle(color: Colors.redAccent, fontSize: 10.sp, fontFamily: 'Cairo'),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: 24.h),

          _buildAttachmentsSection(true),
          SizedBox(height: 24.h),
          _buildSubmitButton(
            label: "إرسال الشكوى",
            subtitle: "سيتم الرد عليك في أقرب وقت ممكن",
            onPressed: _submitComplaint,
            isLoading: vm.submitTicketLoadingState.inLoading(),
          ),
        ],
      ),
    );
  }

  Widget _buildReportDetailsCard(ThisApplicationViewModel vm) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.01),
            blurRadius: 8,
            offset: const Offset(0, 3),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                "تفاصيل البلاغ",
                style: TextStyle(
                  color: AppTheme.beepgoDarkNavy,
                  fontSize: 13.sp,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo',
                ),
              ),
              SizedBox(width: 6.w),
              Icon(Icons.description_outlined, color: const Color(0xFFFF9F1C), size: 18.w),
            ],
          ),
          SizedBox(height: 16.h),

          _buildInputRow(
            label: "نوع البلاغ",
            inputWidget: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildDropdownField(
                  value: _selectedReportType,
                  hint: "اختر نوع البلاغ",
                  items: _reportTypes,
                  icon: Icons.local_offer_outlined,
                  onChanged: (val) {
                    setState(() {
                      _selectedReportType = val;
                      _reportTypeErr = null;
                    });
                  },
                  hasError: _reportTypeErr != null,
                ),
                if (_reportTypeErr != null) ...[
                  SizedBox(height: 4.h),
                  Text(
                    _reportTypeErr!,
                    textAlign: TextAlign.right,
                    style: TextStyle(color: Colors.redAccent, fontSize: 10.sp, fontFamily: 'Cairo'),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: 12.h),

          _buildInputRow(
            label: "وصف البلاغ",
            alignStart: true,
            inputWidget: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildTextAreaField(
                  controller: _reportDescController,
                  hint: "يرجى وصف البلاغ بالتفصيل...",
                  icon: Icons.edit_outlined,
                  hasError: _reportDescErr != null,
                  onChanged: (_) {
                    if (_reportDescErr != null) {
                      setState(() {
                        _reportDescErr = null;
                      });
                    }
                  },
                ),
                if (_reportDescErr != null) ...[
                  SizedBox(height: 4.h),
                  Text(
                    _reportDescErr!,
                    textAlign: TextAlign.right,
                    style: TextStyle(color: Colors.redAccent, fontSize: 10.sp, fontFamily: 'Cairo'),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: 24.h),

          _buildAttachmentsSection(false),
          SizedBox(height: 24.h),
          _buildSubmitButton(
            label: "إرسال البلاغ",
            subtitle: "سيتم مراجعة البلاغ والرد عليك",
            onPressed: _submitReport,
            isLoading: vm.submitTicketLoadingState.inLoading(),
          ),
        ],
      ),
    );
  }

  Widget _buildMyRequestsCard(ThisApplicationViewModel vm) {
    if (vm.mySupportTicketsLoadingState.inLoading()) {
      return Container(
        height: 200.h,
        alignment: Alignment.center,
        child: const CircularProgressIndicator(color: AppTheme.beepgoAccentYellow),
      );
    }

    if (vm.mySupportTickets.isEmpty) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.01),
              blurRadius: 8,
              offset: const Offset(0, 3),
            )
          ],
        ),
        child: Column(
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 56.r,
              color: const Color(0xFF8E9BAE).withOpacity(0.4),
            ),
            SizedBox(height: 12.h),
            Text(
              "لا توجد طلبات حالياً",
              style: TextStyle(
                color: AppTheme.beepgoDarkNavy,
                fontWeight: FontWeight.bold,
                fontSize: 14.sp,
                fontFamily: 'Cairo',
              ),
            ),
            SizedBox(height: 6.h),
            Text(
              "ستظهر هنا الشكاوى والبلاغات التي قمت بإرسالها بعد تفعيل الخدمة.",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: const Color(0xFF8E9BAE),
                fontSize: 12.sp,
                height: 1.4,
                fontFamily: 'Cairo',
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: vm.mySupportTickets.length,
      itemBuilder: (context, index) {
        final ticket = vm.mySupportTickets[index];
        return _buildTicketCard(ticket);
      },
    );
  }

  Widget _buildTicketCard(DriverSupportTicketItem ticket) {
    String typeLabel = ticket.ticketType == 'complaint' ? 'شكوى' : 'بلاغ';
    String categoryLabel = mapCategoryToArabic(ticket.category);
    
    String dateStr = '';
    if (ticket.createdAt != null && ticket.createdAt!.isNotEmpty) {
      try {
        DateTime dt = DateTime.parse(ticket.createdAt!);
        dateStr = DateFormat('yyyy-MM-dd HH:mm').format(dt);
      } catch (e) {
        dateStr = ticket.createdAt!;
      }
    }

    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.01),
            blurRadius: 8,
            offset: const Offset(0, 3),
          )
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showTicketDetails(ticket.id),
          borderRadius: BorderRadius.circular(16.r),
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: _getStatusColor(ticket.status).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      child: Text(
                        _getStatusLabel(ticket.status),
                        style: TextStyle(
                          color: _getStatusColor(ticket.status),
                          fontSize: 10.sp,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                    Text(
                      "$typeLabel (${ticket.displayCode})",
                      style: TextStyle(
                        color: AppTheme.beepgoDarkNavy,
                        fontWeight: FontWeight.bold,
                        fontSize: 12.sp,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8.h),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    "التصنيف: $categoryLabel",
                    style: TextStyle(
                      color: AppTheme.normalGrey,
                      fontSize: 10.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
                if (ticket.title != null && ticket.title!.isNotEmpty) ...[
                  SizedBox(height: 4.h),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      ticket.title!,
                      style: TextStyle(
                        color: AppTheme.beepgoDarkNavy,
                        fontWeight: FontWeight.bold,
                        fontSize: 12.sp,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                ],
                SizedBox(height: 6.h),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    ticket.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.darkGrey,
                      fontSize: 11.sp,
                      height: 1.4,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
                SizedBox(height: 10.h),
                const Divider(color: AppTheme.veryLightGrey),
                SizedBox(height: 6.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      dateStr,
                      style: TextStyle(
                        color: AppTheme.normalGrey,
                        fontSize: 10.sp,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    if (ticket.adminReply != null && ticket.adminReply!.isNotEmpty)
                      Row(
                        children: [
                          const Icon(Icons.reply, color: Colors.green, size: 14),
                          SizedBox(width: 4.w),
                          Text(
                            "يوجد رد من الإدارة",
                            style: TextStyle(
                              color: Colors.green,
                              fontSize: 10.sp,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInputRow({
    required String label,
    required Widget inputWidget,
    bool alignStart = false,
  }) {
    return Row(
      crossAxisAlignment: alignStart ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Expanded(child: inputWidget),
        SizedBox(width: 12.w),
        SizedBox(
          width: 80.w,
          child: Padding(
            padding: EdgeInsets.only(top: alignStart ? 8.h : 0),
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                label,
                style: TextStyle(
                  color: AppTheme.beepgoDarkNavy,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownField({
    required String? value,
    required String hint,
    required List<String> items,
    required IconData icon,
    required ValueChanged<String?> onChanged,
    required bool hasError,
  }) {
    return Container(
      height: 48.h,
      padding: EdgeInsets.symmetric(horizontal: 12.w),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(
          color: hasError ? Colors.redAccent : const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.keyboard_arrow_down, color: Color(0xFF8E9BAE)),
          const Spacer(),
          Expanded(
            flex: 10,
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                value: value,
                hint: Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    hint,
                    style: TextStyle(
                      color: const Color(0xFF8E9BAE),
                      fontSize: 12.sp,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
                icon: const SizedBox.shrink(),
                dropdownColor: Colors.white,
                items: items.map((String type) {
                  return DropdownMenuItem<String>(
                    value: type,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        type,
                        style: TextStyle(
                          color: AppTheme.beepgoDarkNavy,
                          fontSize: 12.sp,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  );
                }).toList(),
                onChanged: onChanged,
              ),
            ),
          ),
          SizedBox(width: 8.w),
          Icon(icon, color: const Color(0xFF8E9BAE), size: 18.w),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    required bool hasError,
    ValueChanged<String>? onChanged,
  }) {
    return Container(
      height: 48.h,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(
          color: hasError ? Colors.redAccent : const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      child: TextField(
        controller: controller,
        textAlign: TextAlign.right,
        onChanged: onChanged,
        style: TextStyle(
          color: AppTheme.beepgoDarkNavy,
          fontSize: 12.sp,
          fontFamily: 'Cairo',
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            color: const Color(0xFF8E9BAE),
            fontSize: 12.sp,
            fontFamily: 'Cairo',
          ),
          suffixIcon: Icon(icon, color: const Color(0xFF8E9BAE), size: 18.w),
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
        ),
      ),
    );
  }

  Widget _buildTextAreaField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    required bool hasError,
    ValueChanged<String>? onChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(
          color: hasError ? Colors.redAccent : const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      child: TextField(
        controller: controller,
        maxLines: 5,
        textAlign: TextAlign.right,
        onChanged: onChanged,
        style: TextStyle(
          color: AppTheme.beepgoDarkNavy,
          fontSize: 12.sp,
          fontFamily: 'Cairo',
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            color: const Color(0xFF8E9BAE),
            fontSize: 12.sp,
            fontFamily: 'Cairo',
          ),
          suffixIcon: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Padding(
                padding: EdgeInsets.only(bottom: 8.h),
                child: Icon(icon, color: const Color(0xFF8E9BAE), size: 18.w),
              ),
            ],
          ),
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
        ),
      ),
    );
  }

  Widget _buildSubmitButton({
    required String label,
    required String subtitle,
    required VoidCallback onPressed,
    bool isLoading = false,
  }) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 48.h,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF9F1C),
              foregroundColor: const Color(0xFF060B1E),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12.r),
              ),
            ),
            onPressed: isLoading ? null : onPressed,
            child: isLoading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      color: Color(0xFF060B1E),
                      strokeWidth: 2,
                    ),
                  )
                : Stack(
                    children: [
                      Center(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Icon(
                          Icons.chevron_left,
                          size: 20.w,
                          color: const Color(0xFF060B1E),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        SizedBox(height: 10.h),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              subtitle,
              style: TextStyle(
                color: const Color(0xFF8E9BAE),
                fontSize: 11.sp,
                fontFamily: 'Cairo',
              ),
            ),
            SizedBox(width: 4.w),
            Icon(
              Icons.check_circle_outline,
              color: const Color(0xFFFF9F1C),
              size: 14.w,
            ),
          ],
        ),
      ],
    );
  }

  String _getStatusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'new':
        return 'جديدة';
      case 'in_review':
        return 'قيد المراجعة';
      case 'waiting_driver':
        return 'بانتظار السائق';
      case 'replied':
        return 'تم الرد';
      case 'resolved':
        return 'تم الحل';
      case 'closed':
        return 'مغلقة';
      default:
        return status;
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'new':
        return Colors.orange;
      case 'in_review':
        return Colors.blue;
      case 'waiting_driver':
        return Colors.deepOrange;
      case 'replied':
      case 'resolved':
        return Colors.green;
      case 'closed':
        return Colors.grey;
      default:
        return Colors.orange;
    }
  }
}

class _TicketDetailsBottomSheet extends StatefulWidget {
  final int ticketId;
  const _TicketDetailsBottomSheet({required this.ticketId});

  @override
  State<_TicketDetailsBottomSheet> createState() => _TicketDetailsBottomSheetState();
}

class _TicketDetailsBottomSheetState extends State<_TicketDetailsBottomSheet> {
  DriverSupportTicketItem? _ticketDetails;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  void _loadDetails() async {
    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    try {
      final ticket = await vm.getSupportTicketDetailsEndpoint(widget.ticketId);
      if (mounted) {
        setState(() {
          _ticketDetails = ticket;
          _loading = false;
          _error = ticket == null ? "تعذر تحميل تفاصيل الطلب" : null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = "تعذر تحميل تفاصيل الطلب";
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    String statusLabel = '';
    Color statusColor = Colors.orange;
    String typeLabel = '';
    String categoryLabel = '';
    String dateStr = '';
    String replyDateStr = '';

    if (_ticketDetails != null) {
      final ticket = _ticketDetails!;
      typeLabel = ticket.ticketType == 'complaint' ? 'شكوى' : 'بلاغ';
      categoryLabel = _ComplaintsAndReportsScreenState.mapCategoryToArabic(ticket.category);
      statusLabel = _getStatusLabel(ticket.status);
      statusColor = _getStatusColor(ticket.status);

      if (ticket.createdAt != null && ticket.createdAt!.isNotEmpty) {
        try {
          DateTime dt = DateTime.parse(ticket.createdAt!);
          dateStr = DateFormat('yyyy-MM-dd HH:mm').format(dt);
        } catch (e) {
          dateStr = ticket.createdAt!;
        }
      }
      if (ticket.repliedAt != null && ticket.repliedAt!.isNotEmpty) {
        try {
          DateTime dt = DateTime.parse(ticket.repliedAt!);
          replyDateStr = DateFormat('yyyy-MM-dd HH:mm').format(dt);
        } catch (e) {
          replyDateStr = ticket.repliedAt!;
        }
      }
    }

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.9,
      minChildSize: 0.5,
      builder: (context, scrollController) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: AppTheme.beepgoAccentYellow))
                : _error != null
                    ? Center(
                        child: Text(
                          _error!,
                          style: TextStyle(color: Colors.redAccent, fontSize: 13.sp, fontFamily: 'Cairo'),
                        ),
                      )
                    : SingleChildScrollView(
                        controller: scrollController,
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
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  "$typeLabel #${_ticketDetails!.id}",
                                  style: TextStyle(
                                    fontSize: 16.sp,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.beepgoDarkNavy,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                                Container(
                                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                                  decoration: BoxDecoration(
                                    color: statusColor.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(8.r),
                                  ),
                                  child: Text(
                                    statusLabel,
                                    style: TextStyle(
                                      color: statusColor,
                                      fontSize: 11.sp,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 12.h),
                            const Divider(color: AppTheme.veryLightGrey),
                            SizedBox(height: 12.h),
                            _buildInfoRow("نوع المشكلة/البلاغ", categoryLabel),
                            if (_ticketDetails!.title != null && _ticketDetails!.title!.isNotEmpty) ...[
                              SizedBox(height: 12.h),
                              _buildInfoRow("العنوان", _ticketDetails!.title!),
                            ],
                            SizedBox(height: 12.h),
                            _buildInfoRow("الوصف الكامل", _ticketDetails!.description),
                            SizedBox(height: 12.h),
                            _buildInfoRow("تاريخ الإرسال", dateStr),
                            SizedBox(height: 16.h),
                            const Divider(color: AppTheme.veryLightGrey),
                            SizedBox(height: 16.h),
                            Text(
                              "رد الإدارة",
                              style: TextStyle(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.beepgoDarkNavy,
                                fontFamily: 'Cairo',
                              ),
                            ),
                            SizedBox(height: 8.h),
                            _ticketDetails!.adminReply != null && _ticketDetails!.adminReply!.isNotEmpty
                                ? Container(
                                    width: double.infinity,
                                    padding: EdgeInsets.all(12.w),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF0FDF4),
                                      borderRadius: BorderRadius.circular(10.r),
                                      border: Border.all(color: const Color(0xFFBBF7D0)),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _ticketDetails!.adminReply!,
                                          style: TextStyle(
                                            color: const Color(0xFF166534),
                                            fontSize: 12.sp,
                                            height: 1.4,
                                            fontFamily: 'Cairo',
                                          ),
                                        ),
                                        if (replyDateStr.isNotEmpty) ...[
                                          SizedBox(height: 8.h),
                                          Align(
                                            alignment: Alignment.centerLeft,
                                            child: Text(
                                              replyDateStr,
                                              style: TextStyle(
                                                color: const Color(0xFF166534).withOpacity(0.6),
                                                fontSize: 10.sp,
                                                fontFamily: 'Cairo',
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  )
                                : Container(
                                    width: double.infinity,
                                    padding: EdgeInsets.all(12.w),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(10.r),
                                      border: Border.all(color: const Color(0xFFE2E8F0)),
                                    ),
                                    child: Text(
                                      "لم يتم الرد بعد",
                                      style: TextStyle(
                                        color: AppTheme.normalGrey,
                                        fontSize: 12.sp,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                                  ),
                          ],
                        ),
                      ),
          ),
        );
      },
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppTheme.normalGrey,
            fontSize: 11.sp,
            fontFamily: 'Cairo',
          ),
        ),
        SizedBox(height: 4.h),
        Text(
          value,
          style: TextStyle(
            color: AppTheme.beepgoDarkNavy,
            fontSize: 13.sp,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
            height: 1.4,
          ),
        ),
      ],
    );
  }

  String _getStatusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'new':
        return 'جديدة';
      case 'in_review':
        return 'قيد المراجعة';
      case 'replied':
        return 'تم الرد';
      case 'closed':
        return 'مغلقة';
      default:
        return status;
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'new':
        return Colors.orange;
      case 'in_review':
        return Colors.blue;
      case 'replied':
        return Colors.green;
      case 'closed':
        return Colors.grey;
      default:
        return Colors.orange;
    }
  }
}
