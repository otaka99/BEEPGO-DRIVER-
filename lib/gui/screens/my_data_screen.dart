import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' hide context;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:fluttertoast/fluttertoast.dart';

import '../../model/driver_document.dart';
import '../../utils/app_theme.dart';
import '../../utils/config.dart';
import '../../view_models/this_application_view_model.dart';
import '../languages/l10n/app_localizations.dart';
import '../design/bg_design.dart';
import 'help_support_screen.dart';

class MyDataScreen extends StatefulWidget {
  final int? initialDocumentId;
  final String? initialDocumentName;
  final String? updateRequestReason;

  const MyDataScreen({
    super.key,
    this.initialDocumentId,
    this.initialDocumentName,
    this.updateRequestReason,
  });

  @override
  State<MyDataScreen> createState() => _MyDataScreenState();
}

class _MyDataScreenState extends State<MyDataScreen> {
  final Map<String, GlobalKey> _docCardKeys = {};
  bool _didAutoFocusInitialDoc = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
      await vm.getDriverDataFromServer();
      if (mounted) {
        _tryFocusInitialDocument(vm);
      }
    });
  }

  void _tryFocusInitialDocument(ThisApplicationViewModel vm) {
    if (_didAutoFocusInitialDoc) return;
    if (widget.initialDocumentId == null &&
        (widget.initialDocumentName == null ||
            widget.initialDocumentName!.trim().isEmpty)) {
      return;
    }

    final docs = vm.driverData.documents;
    if (docs == null || docs.isEmpty) return;

    DriverDocument? targetDoc;
    for (final item in docs) {
      if (item is DriverDocument) {
        if (widget.initialDocumentId != null &&
            item.id == widget.initialDocumentId) {
          targetDoc = item;
          break;
        }
        if (widget.initialDocumentName != null &&
            item.documentName?.trim() == widget.initialDocumentName!.trim()) {
          targetDoc = item;
          break;
        }
      }
    }

    if (targetDoc == null) return;
    _didAutoFocusInitialDoc = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final key = _docCardKeys['id_${targetDoc!.id}'] ??
          _docCardKeys['name_${targetDoc.documentName ?? ""}'];
      if (key?.currentContext != null) {
        Scrollable.ensureVisible(
          key!.currentContext!,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
      if (!targetDoc.hasPendingReplacement) {
        _openUpdateDocumentSheet(
          context,
          targetDoc,
          targetDoc.documentName ?? widget.initialDocumentName ?? 'المستند',
          vm,
        );
      }
    });
  }

  Map<String, dynamic>? findMatchingDocument(String key, List<dynamic>? documents) {
    if (documents == null) return null;
    for (int i = 0; i < documents.length; i++) {
      var doc = documents[i];
      if (doc is DriverDocument) {
        String name = (doc.documentName ?? "").toLowerCase();
        bool isMatch = false;
        switch (key) {
          case "license":
            isMatch = name.contains("رخصة القيادة") || name.contains("رخصة قيادة") || name.contains("license") || name.contains("driver");
            break;
          case "national_id":
            isMatch = name.contains("بطاقة الرقم القومي") || name.contains("الرقم القومي") || name.contains("national") || name.contains("id card") || name.contains("بطاقة");
            break;
          case "vehicle":
            isMatch = name.contains("رخصة المركبة") || name.contains("رخصة مركبة") || name.contains("vehicle") || name.contains("car");
            break;
          case "criminal":
            isMatch = name.contains("صحيفة الحالة الجنائية") || name.contains("فيش") || name.contains("جنائية") || name.contains("criminal") || name.contains("record") || name.contains("background");
            break;
          case "drug_test":
            isMatch = name.contains("تحليل المخدرات") || name.contains("تحليل") || name.contains("مخدرات") || name.contains("drug") || name.contains("test");
            break;
          case "photo":
            isMatch = name.contains("صورة شخصية") || name.contains("صورة") || name.contains("personal") || name.contains("photo") || name.contains("avatar") || name.contains("picture");
            break;
        }
        if (isMatch) {
          return {
            "document": doc,
            "index": i,
          };
        }
      }
    }
    return null;
  }

  Future<void> _viewDocument(String? filePath) async {
    if (filePath == null || filePath.isEmpty) {
      Fluttertoast.showToast(msg: "تعذر فتح المستند");
      return;
    }

    String fullUrl = filePath;
    if (!fullUrl.startsWith("http")) {
      final base = Config.serverUrl;
      fullUrl = "$base${fullUrl.startsWith("/") ? "" : "/"}$fullUrl";
    }

    try {
      final uri = Uri.parse(fullUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        Fluttertoast.showToast(msg: "تعذر فتح المستند");
      }
    } catch (_) {
      Fluttertoast.showToast(msg: "تعذر فتح المستند");
    }
  }

  void _openUpdateDocumentSheet(BuildContext context, DriverDocument doc, String docName, ThisApplicationViewModel vm) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20.r))),
      builder: (context) => _DocumentUpdateBottomSheet(
        document: doc,
        documentName: docName,
        viewModel: vm,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: BgColors.bg,
      appBar: const BgAppBar(title: "بياناتي"),
      body: Consumer<ThisApplicationViewModel>(
        builder: (context, vm, child) {
          final driverData = vm.driverData;
          final currentUser = vm.currentUser;

          // Driver Type mapping
          String driverTypeStr = "غير متوفر";
          if (driverData.driverType == 'with_vehicle') {
            driverTypeStr = "سائق بسيارة";
          } else if (driverData.driverType == 'without_vehicle') {
            driverTypeStr = "سائق بدون سيارة";
          }

          // Build documents checklist
          final requiredDocs = [
            {"key": "license", "name": "رخصة القيادة"},
            {"key": "national_id", "name": "بطاقة الرقم القومي"},
            {"key": "vehicle", "name": "رخصة المركبة"},
            {"key": "criminal", "name": "صحيفة الحالة الجنائية"},
            {"key": "drug_test", "name": "تحليل المخدرات"},
            {"key": "photo", "name": "صورة شخصية"},
          ];

          return Directionality(
            textDirection: TextDirection.rtl,
            child: RefreshIndicator(
              onRefresh: () async => vm.getDriverDataFromServer(),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Account Details Card
                    _buildSectionHeader("بيانات الحساب"),
                    SizedBox(height: 8.h),
                    _buildInfoCard([
                      _buildInfoRow("الاسم", currentUser?.name ?? "${driverData.firstName ?? ''} ${driverData.lastName ?? ''}".trim(), fallback: "غير متوفر"),
                      _buildInfoRow("البريد الإلكتروني", currentUser?.email ?? driverData.email, fallback: "غير متوفر"),
                      _buildInfoRow("رقم الهاتف", driverData.phoneNumber ?? currentUser?.telNumber, fallback: "غير متوفر"),
                    ]),
                    SizedBox(height: 12.h),
                    const BgInfoBanner(
                      variant: BgBannerVariant.info,
                      message: "لتعديل بياناتك (الاسم، الهاتف، المستندات) تواصل مع فريق الدعم، وسيتم تحديثها بعد المراجعة.",
                    ),
                    SizedBox(height: 10.h),
                    BgSecondaryButton(
                      label: "تواصل مع الدعم",
                      icon: Icons.headset_mic_outlined,
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const HelpSupportScreen(),
                          ),
                        );
                      },
                    ),
                    SizedBox(height: 20.h),

                    // Assigned Vehicle Card
                    _buildSectionHeader("المركبة المعيّنة من الإدارة"),
                    SizedBox(height: 8.h),
                    _buildInfoCard([
                      if (!vm.isAssignedBus())
                        _buildInfoRow("حالة المركبة", null, fallback: "لم يتم تعيين مركبة لك حتى الآن")
                      else ...[
                        _buildInfoRow(
                          "رقم اللوحة",
                          vm.getDriverVehiclePlate(),
                          fallback: "غير متوفر",
                        ),
                        _buildInfoRow(
                          "نوع المركبة والسعة",
                          vm.getDriverVehicleDisplayName(context),
                          fallback: "غير متوفر",
                        ),
                      ],
                    ]),
                    SizedBox(height: 20.h),

                    // Registration Details Card
                    _buildSectionHeader("بيانات التسجيل الإضافية"),
                    SizedBox(height: 8.h),
                    _buildInfoCard([
                      _buildInfoRow("نوع التسجيل", driverTypeStr),
                      _buildInfoRow("نوع مركبة التسجيل", driverData.vehicleType, fallback: "غير متوفر"),
                      _buildInfoRow("لوحة مركبة التسجيل", driverData.vehicleLicenseNumber, fallback: "غير متوفر"),
                    ]),
                    SizedBox(height: 20.h),

                    // Documents Card
                    _buildSectionHeader("المستندات القانونية"),
                    SizedBox(height: 8.h),
                    ...requiredDocs.map((docConfig) {
                      final key = docConfig["key"]!;
                      final name = docConfig["name"]!;
                      final match = findMatchingDocument(key, driverData.documents);
                      final hasDoc = match != null;
                      final doc = hasDoc ? match["document"] as DriverDocument : null;

                      String statusText = "مرفوع";
                      Color statusColor = Colors.green;

                      final isNotRequiredVehicle = (key == 'vehicle' && driverData.driverType == 'without_vehicle');
                      if (isNotRequiredVehicle) {
                        statusText = "غير مطلوبة";
                        statusColor = AppTheme.normalGrey;
                      } else if (!hasDoc) {
                        statusText = "لم يتم رفع المستند";
                        statusColor = Colors.red;
                      } else if (doc?.hasPendingReplacement == true) {
                        statusText = loc?.updateUnderReview ?? "تحديث قيد مراجعة الإدارة";
                        statusColor = Colors.orange;
                      } else if (doc?.latestRejectedReason != null && doc!.latestRejectedReason!.isNotEmpty) {
                        statusText = loc?.documentUpdateRejected ?? "تم رفض تحديث المستند";
                        statusColor = Colors.red;
                      }

                      final isFocusedDoc = (doc != null &&
                              widget.initialDocumentId != null &&
                              doc.id == widget.initialDocumentId) ||
                          (widget.initialDocumentName != null &&
                              widget.initialDocumentName!.trim().isNotEmpty &&
                              (doc?.documentName?.trim() ==
                                      widget.initialDocumentName!.trim() ||
                                  name.trim() ==
                                      widget.initialDocumentName!.trim()));
                      final cardKeyStr = doc?.id != null
                          ? 'id_${doc!.id}'
                          : 'name_$name';
                      final cardKey = _docCardKeys.putIfAbsent(
                        cardKeyStr,
                        () => GlobalKey(),
                      );

                      return Container(
                        key: cardKey,
                        margin: EdgeInsets.only(bottom: 12.h),
                        padding: EdgeInsets.all(16.w),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16.r),
                          border: isFocusedDoc
                              ? Border.all(color: AppTheme.primary, width: 2)
                              : null,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.02),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            )
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Header Row (Name & Status Badge)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    name,
                                    style: const TextStyle(
                                      color: AppTheme.beepgoDarkNavy,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ),
                                SizedBox(width: 8.w),
                                Container(
                                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                                  decoration: BoxDecoration(
                                    color: statusColor.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(20.r),
                                  ),
                                  child: Text(
                                    statusText,
                                    style: TextStyle(
                                      color: statusColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            // Document Info & Actions
                            if (hasDoc) ...[
                              SizedBox(height: 12.h),
                              const Divider(color: AppTheme.veryLightGrey, height: 1, thickness: 1),
                              SizedBox(height: 12.h),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      if (doc!.documentNumber != null && doc.documentNumber!.isNotEmpty) ...[
                                        Text(
                                          "رقم المستند: ${doc.documentNumber}",
                                          style: const TextStyle(color: AppTheme.normalGrey, fontSize: 13),
                                        ),
                                        SizedBox(height: 4.h),
                                      ],
                                      if (doc.documentExpiryDate != null && doc.documentExpiryDate!.isNotEmpty)
                                        Text(
                                          "تاريخ الانتهاء: ${doc.documentExpiryDate}",
                                          style: const TextStyle(color: AppTheme.normalGrey, fontSize: 13),
                                        ),
                                    ],
                                  ),
                                  if (doc.documentRemoteFilePath != null && doc.documentRemoteFilePath!.isNotEmpty)
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppTheme.beepgoAccentYellow,
                                        elevation: 0,
                                        minimumSize: Size(0, 42.h),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(10.r),
                                        ),
                                        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                                      ),
                                      onPressed: () => _viewDocument(doc.documentRemoteFilePath),
                                      icon: const Icon(Icons.open_in_new, size: 14, color: Colors.white),
                                      label: const Text(
                                        "عرض المستند",
                                        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                ],
                              ),
                            ],

                            // PENDING STATE BOX
                            if (doc != null && doc.hasPendingReplacement == true) ...[
                              SizedBox(height: 12.h),
                              Container(
                                padding: EdgeInsets.all(12.w),
                                decoration: BoxDecoration(
                                  color: Colors.orange.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(12.r),
                                  border: Border.all(color: Colors.orange.withOpacity(0.3)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.hourglass_top_rounded, color: Colors.orange, size: 18),
                                        SizedBox(width: 8.w),
                                        Expanded(
                                          child: Text(
                                            loc?.newVersionUnderReviewTitle ?? "النسخة الجديدة قيد المراجعة",
                                            style: const TextStyle(
                                              color: Colors.orange,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                              fontFamily: 'Cairo',
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: 6.h),
                                    Text(
                                      loc?.newVersionUnderReview ?? "تم إرسال نسخة جديدة لهذا المستند وجارٍ مراجعتها.",
                                      style: const TextStyle(color: AppTheme.normalGrey, fontSize: 12),
                                    ),
                                    if (doc.pendingReplacement?.requestedAt != null && doc.pendingReplacement!.requestedAt!.isNotEmpty) ...[
                                      SizedBox(height: 4.h),
                                      Text(
                                        "${loc?.requestedAtLabel ?? 'تاريخ الطلب'}: ${doc.pendingReplacement!.requestedAt}",
                                        style: TextStyle(color: AppTheme.normalGrey.withOpacity(0.8), fontSize: 11),
                                      ),
                                    ],
                                    if (doc.pendingReplacement?.remoteFilePath != null && doc.pendingReplacement!.remoteFilePath!.isNotEmpty) ...[
                                      SizedBox(height: 8.h),
                                      InkWell(
                                        onTap: () => _viewDocument(doc.pendingReplacement!.remoteFilePath),
                                        child: Text(
                                          loc?.viewPendingVersion ?? "عرض النسخة قيد المراجعة",
                                          style: const TextStyle(
                                            color: AppTheme.primary,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                            decoration: TextDecoration.underline,
                                          ),
                                        ),
                                      ),
                                    ]
                                  ],
                                ),
                              ),
                            ],

                            // REJECTED STATE ALERT & RE-UPLOAD
                            if (doc != null && doc.hasPendingReplacement == false && doc.latestRejectedReason != null && doc.latestRejectedReason!.isNotEmpty) ...[
                              SizedBox(height: 12.h),
                              Container(
                                padding: EdgeInsets.all(12.w),
                                decoration: BoxDecoration(
                                  color: Colors.red.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(12.r),
                                  border: Border.all(color: Colors.red.withOpacity(0.3)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.cancel_outlined, color: Colors.red, size: 18),
                                        SizedBox(width: 8.w),
                                        Text(
                                          loc?.documentUpdateRejected ?? "تم رفض تحديث المستند",
                                          style: const TextStyle(
                                            color: Colors.red,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            fontFamily: 'Cairo',
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: 6.h),
                                    Text(
                                      "${loc?.rejectionReasonLabel ?? 'سبب الرفض'}: ${doc.latestRejectedReason}",
                                      style: const TextStyle(color: AppTheme.beepgoDarkNavy, fontSize: 12, fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            // ACTION BUTTON (Update Document / Re-upload)
                            if (!isNotRequiredVehicle && hasDoc && doc!.hasPendingReplacement == false) ...[
                              SizedBox(height: 12.h),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: AppTheme.primary),
                                  minimumSize: Size(0, 42.h),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                                ),
                                onPressed: () => _openUpdateDocumentSheet(context, doc, name, vm),
                                icon: const Icon(Icons.upload_file_outlined, color: AppTheme.primary, size: 18),
                                label: Text(
                                  (doc.latestRejectedReason != null && doc.latestRejectedReason!.isNotEmpty)
                                      ? (loc?.reuploadDocument ?? "إعادة رفع المستند")
                                      : (loc?.updateDocument ?? "تحديث المستند"),
                                  style: const TextStyle(
                                    color: AppTheme.primary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    }).toList(),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 4.w),
      child: Text(
        title,
        style: const TextStyle(
          color: AppTheme.beepgoDarkNavy,
          fontWeight: FontWeight.bold,
          fontSize: 16,
          fontFamily: 'Cairo',
        ),
      ),
    );
  }

  Widget _buildInfoCard(List<Widget> children) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        children: children,
      ),
    );
  }

  Widget _buildInfoRow(String label, String? value, {String fallback = "غير متوفر"}) {
    final displayValue = (value == null || value.trim().isEmpty) ? fallback : value;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8.h),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.normalGrey,
              fontSize: 14,
              fontFamily: 'Cairo',
            ),
          ),
          Text(
            displayValue,
            style: const TextStyle(
              color: AppTheme.beepgoDarkNavy,
              fontWeight: FontWeight.bold,
              fontSize: 14,
              fontFamily: 'Cairo',
            ),
          ),
        ],
      ),
    );
  }
}

class _DocumentUpdateBottomSheet extends StatefulWidget {
  final DriverDocument document;
  final String documentName;
  final ThisApplicationViewModel viewModel;

  const _DocumentUpdateBottomSheet({
    required this.document,
    required this.documentName,
    required this.viewModel,
  });

  @override
  State<_DocumentUpdateBottomSheet> createState() => _DocumentUpdateBottomSheetState();
}

class _DocumentUpdateBottomSheetState extends State<_DocumentUpdateBottomSheet> {
  final ImagePicker _picker = ImagePicker();
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _documentNumberController = TextEditingController();
  final TextEditingController _expiryDateController = TextEditingController();

  String? _selectedImagePath;
  bool _isSubmitting = false;

  bool get isNationalId =>
      widget.documentName.contains('الرقم القومي') ||
      widget.documentName.contains('بطاقة');

  bool get isImageOnlyDocument {
    final name = widget.documentName.toLowerCase();
    bool isCriminal = name.contains("صحيفة الحالة الجنائية") || name.contains("فيش") || name.contains("جنائية") || name.contains("criminal") || name.contains("record") || name.contains("background");
    bool isPhoto = name.contains("صورة شخصية") || name.contains("صورة") || name.contains("personal") || name.contains("photo") || name.contains("avatar") || name.contains("picture");
    bool isDrug = name.contains("تحليل المخدرات") || name.contains("تحليل") || name.contains("مخدرات") || name.contains("drug") || name.contains("test");
    return isCriminal || isPhoto || isDrug;
  }

  @override
  void initState() {
    super.initState();
    _documentNumberController.text = widget.document.documentNumber ?? "";
    _expiryDateController.text = widget.document.documentExpiryDate ?? "";
  }

  @override
  void dispose() {
    _documentNumberController.dispose();
    _expiryDateController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 60);
      if (picked == null) return;

      final dir = await _createFolder('driver_document_updates');
      final file = File(picked.path);
      final fileName = basename(file.path);
      final newImage = await file.copy('$dir/$fileName');

      setState(() {
        _selectedImagePath = newImage.path;
      });
    } catch (e) {
      Fluttertoast.showToast(msg: "تعذر اختيار الصورة");
    }
  }

  Future<String> _createFolder(String subFolder) async {
    final dir = Directory('${(Platform.isAndroid
        ? await getExternalStorageDirectory()
        : await getApplicationSupportDirectory()
    )!
        .path}/$subFolder');
    var status = await Permission.storage.status;
    if (!status.isGranted) {
      await Permission.storage.request();
    }
    if (await dir.exists()) {
      return dir.path;
    } else {
      await dir.create(recursive: true);
      return dir.path;
    }
  }

  void _showImageSourceOptions() {
    final loc = AppLocalizations.of(context);
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20.r))),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined, color: AppTheme.beepgoDarkNavy),
                title: Text(loc?.takePhoto ?? 'التقاط صورة', style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Cairo')),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: AppTheme.beepgoDarkNavy),
                title: Text(loc?.chooseFromGallery ?? 'اختيار من المعرض', style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Cairo')),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _submitRequest(AppLocalizations? loc) async {
    if (_selectedImagePath == null) {
      Fluttertoast.showToast(
        msg: loc?.pleaseSelectDocumentImage ?? "يرجى اختيار صورة المستند الجديد",
        toastLength: Toast.LENGTH_SHORT,
        backgroundColor: Colors.orange,
        textColor: Colors.white,
      );
      return;
    }

    if (_formKey.currentState!.validate()) {
      if (widget.document.id == null) {
        Fluttertoast.showToast(msg: "معرف المستند غير صالح");
        return;
      }

      setState(() => _isSubmitting = true);

      try {
        await widget.viewModel.sendDocumentReplacementRequestEndpoint(
          documentId: widget.document.id!,
          documentNumber: isImageOnlyDocument ? null : _documentNumberController.text,
          expiryDate: isImageOnlyDocument ? null : _expiryDateController.text,
          documentImageLocalPath: _selectedImagePath!,
        );

        if (mounted) {
          Navigator.pop(context);
          Fluttertoast.showToast(
            msg: loc?.documentUpdateSentSuccess ?? "تم إرسال تحديث المستند للمراجعة",
            toastLength: Toast.LENGTH_LONG,
            backgroundColor: Colors.green,
            textColor: Colors.white,
          );
        }
      } catch (e) {
        String errMsg = e.toString();
        if (errMsg.startsWith("Exception: ")) {
          errMsg = errMsg.substring("Exception: ".length);
        }
        if (mounted) {
          Fluttertoast.showToast(
            msg: errMsg,
            toastLength: Toast.LENGTH_LONG,
            backgroundColor: Colors.red,
            textColor: Colors.white,
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isSubmitting = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 16.w,
          right: 16.w,
          top: 20.h,
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  "تحديث ${widget.documentName}",
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.beepgoDarkNavy,
                    fontFamily: 'Cairo',
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 16.h),

                // Image Picker Box
                InkWell(
                  onTap: _isSubmitting ? null : _showImageSourceOptions,
                  borderRadius: BorderRadius.circular(16.r),
                  child: Container(
                    height: 180.h,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: AppTheme.beepgoBackground,
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(
                        color: _selectedImagePath == null ? AppTheme.primary.withOpacity(0.4) : Colors.green,
                        width: 1.5,
                      ),
                    ),
                    child: _selectedImagePath != null && File(_selectedImagePath!).existsSync()
                        ? Stack(
                            children: [
                              Positioned.fill(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(16.r),
                                  child: Image.file(
                                    File(_selectedImagePath!),
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 8.h,
                                right: 8.w,
                                child: CircleAvatar(
                                  radius: 16.r,
                                  backgroundColor: Colors.red,
                                  child: IconButton(
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(Icons.delete_outline, color: Colors.white, size: 18),
                                    onPressed: () {
                                      setState(() => _selectedImagePath = null);
                                    },
                                  ),
                                ),
                              )
                            ],
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: EdgeInsets.all(12.w),
                                decoration: BoxDecoration(
                                  color: AppTheme.beepgoDarkNavy.withOpacity(0.08),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.add_a_photo_outlined,
                                  color: AppTheme.beepgoDarkNavy,
                                  size: 32,
                                ),
                              ),
                              SizedBox(height: 8.h),
                              Text(
                                loc?.selectNewImage ?? "اختيار صورة جديدة للمستند",
                                style: TextStyle(
                                  color: AppTheme.beepgoDarkNavy,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14.sp,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
                SizedBox(height: 16.h),

                if (!isImageOnlyDocument) ...[
                  TextFormField(
                    controller: _documentNumberController,
                    keyboardType: isNationalId ? TextInputType.number : TextInputType.text,
                    inputFormatters: isNationalId
                        ? [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(14)]
                        : null,
                    enabled: !_isSubmitting,
                    decoration: InputDecoration(
                      labelText: loc?.documentNumberLabel ?? "رقم المستند",
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return "رقم المستند مطلوب";
                      }
                      if (isNationalId && !DriverDocument.isValidNationalId(val)) {
                        return "يجب أن يتكون الرقم القومي من 14 رقماً";
                      }
                      return null;
                    },
                  ),
                  SizedBox(height: 12.h),
                  TextFormField(
                    controller: _expiryDateController,
                    enabled: !_isSubmitting,
                    readOnly: true,
                    decoration: InputDecoration(
                      labelText: loc?.expiryDateLabel ?? "تاريخ الانتهاء",
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                      suffixIcon: const Icon(Icons.calendar_today_outlined),
                    ),
                    onTap: _isSubmitting
                        ? null
                        : () async {
                            DateTime? pickedDate = await showDatePicker(
                              context: context,
                              initialDate: DateTime.now().add(const Duration(days: 365)),
                              firstDate: DateTime.now(),
                              lastDate: DateTime(2100),
                            );
                            if (pickedDate != null) {
                              setState(() {
                                _expiryDateController.text = pickedDate.toString().substring(0, 10);
                              });
                            }
                          },
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return "تاريخ الانتهاء مطلوب";
                      }
                      return null;
                    },
                  ),
                  SizedBox(height: 16.h),
                ],

                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    padding: EdgeInsets.symmetric(vertical: 14.h),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                    elevation: 0,
                  ),
                  onPressed: _isSubmitting ? null : () => _submitRequest(loc),
                  child: _isSubmitting
                      ? SizedBox(
                          height: 20.h,
                          width: 20.w,
                          child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : Text(
                          loc?.sendForReview ?? "إرسال للمراجعة",
                          style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                ),
                SizedBox(height: 20.h),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

