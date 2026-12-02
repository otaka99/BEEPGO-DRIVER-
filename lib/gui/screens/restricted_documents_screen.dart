import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../model/rejected_document.dart';
import '../../services/service_locator.dart';
import '../../utils/app_theme.dart';
import '../../view_models/this_application_view_model.dart';
import '../widgets/beepgo_auth_widgets.dart';

class RestrictedDocumentsScreen extends StatefulWidget {
  const RestrictedDocumentsScreen({Key? key}) : super(key: key);

  @override
  State<RestrictedDocumentsScreen> createState() => _RestrictedDocumentsScreenState();
}

class _RestrictedDocumentsScreenState extends State<RestrictedDocumentsScreen> {
  final ImagePicker _imagePicker = ImagePicker();
  bool _isRefreshing = false;
  int? _uploadingDocId;

  Future<void> _refreshDriverData() async {
    setState(() {
      _isRefreshing = true;
    });
    final vm = serviceLocator<ThisApplicationViewModel>();
    await vm.getDriverDataFromServer();
    if (mounted) {
      setState(() {
        _isRefreshing = false;
      });
    }
  }

  Future<void> _handleReupload(BuildContext context, RejectedDocument doc) async {
    if (doc.documentId == null) {
      Fluttertoast.showToast(msg: "معرف المستند غير صالح");
      return;
    }

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined, color: AppTheme.beepgoDarkNavy),
                title: const Text('الكاميرا', style: TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Cairo')),
                onTap: () async {
                  Navigator.pop(ctx);
                  var status = await Permission.camera.status;
                  if (!status.isGranted) {
                    await Permission.camera.request();
                  }
                  _pickAndUpload(doc, ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: AppTheme.beepgoDarkNavy),
                title: const Text('معرض الصور', style: TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Cairo')),
                onTap: () async {
                  Navigator.pop(ctx);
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
                  _pickAndUpload(doc, ImageSource.gallery);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickAndUpload(RejectedDocument doc, ImageSource source) async {
    try {
      final pickedFile = await _imagePicker.pickImage(source: source, imageQuality: 70);
      if (pickedFile == null) return;

      setState(() {
        _uploadingDocId = doc.documentId;
      });

      final vm = serviceLocator<ThisApplicationViewModel>();
      await vm.sendDocumentReplacementRequestEndpoint(
        documentId: doc.documentId!,
        documentImageLocalPath: pickedFile.path,
      );

      Fluttertoast.showToast(
        msg: "تم رفع المستند وهو قيد المراجعة",
        backgroundColor: const Color(0xFF00C853),
        textColor: Colors.white,
      );
    } catch (e) {
      if (kDebugMode) print("Re-upload error: $e");
      String err = e.toString();
      if (err.startsWith("Exception: ")) err = err.substring("Exception: ".length);
      Fluttertoast.showToast(
        msg: err,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    } finally {
      if (mounted) {
        setState(() {
          _uploadingDocId = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = Provider.of<ThisApplicationViewModel>(context);
    final rejectedDocs = vm.driverData.rejectedDocuments ?? [];

    return Scaffold(
      backgroundColor: AppTheme.beepgoBackground,
      appBar: AppBar(
        backgroundColor: AppTheme.beepgoDarkNavy,
        elevation: 0,
        title: const Text(
          "مطلوب تحديث مستنداتك",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: _isRefreshing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  )
                : const Icon(Icons.refresh, color: Colors.white),
            onPressed: _isRefreshing ? null : _refreshDriverData,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshDriverData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 20.h),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Warning Card
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1F2), // Light red alert
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(color: const Color(0xFFFECDD3)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: EdgeInsets.all(8.w),
                        decoration: const BoxDecoration(
                          color: Color(0xFFFEE2E2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 24),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "حسابك مقيد مؤقتاً",
                              style: TextStyle(
                                color: const Color(0xFF991B1B),
                                fontSize: 16.sp,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo',
                              ),
                            ),
                            SizedBox(height: 6.h),
                            Text(
                              "تم رفض أحد مستندات حسابك. يجب إعادة رفع المستند وانتظار موافقة الإدارة قبل متابعة العمل.",
                              style: TextStyle(
                                color: const Color(0xFF7F1D1D),
                                fontSize: 13.sp,
                                height: 1.4,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                SizedBox(height: 24.h),

                Text(
                  "المستندات المطلوبة للتحديث",
                  style: TextStyle(
                    color: AppTheme.beepgoDarkNavy,
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
                SizedBox(height: 12.h),

                if (rejectedDocs.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(20.w),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16.r),
                    ),
                    child: Center(
                      child: Text(
                        "لا توجد مستندات مرفوضة حالياً، يُرجى الضغط على تحديث لمراجعة حالة الحساب.",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppTheme.normalGrey,
                          fontSize: 14.sp,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: rejectedDocs.length,
                    separatorBuilder: (context, index) => SizedBox(height: 12.h),
                    itemBuilder: (context, index) {
                      final doc = rejectedDocs[index];
                      final isUploading = _uploadingDocId == doc.documentId;
                      final isPending = doc.status == 'pending';

                      return Container(
                        padding: EdgeInsets.all(16.w),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16.r),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.02),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.description_outlined, color: AppTheme.beepgoDarkNavy, size: 20),
                                    SizedBox(width: 8.w),
                                    Text(
                                      doc.documentName ?? "مستند",
                                      style: TextStyle(
                                        color: AppTheme.beepgoDarkNavy,
                                        fontSize: 15.sp,
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                                  decoration: BoxDecoration(
                                    color: isPending ? const Color(0xFFFEF3C7) : const Color(0xFFFEE2E2),
                                    borderRadius: BorderRadius.circular(8.r),
                                  ),
                                  child: Text(
                                    isPending ? "قيد المراجعة" : "مرفوض",
                                    style: TextStyle(
                                      color: isPending ? const Color(0xFFD97706) : Colors.red,
                                      fontSize: 12.sp,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 12.h),

                            if (doc.rejectionReason != null && doc.rejectionReason!.isNotEmpty) ...[
                              Text(
                                "سبب الرفض:",
                                style: TextStyle(
                                  color: AppTheme.normalGrey,
                                  fontSize: 12.sp,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                doc.rejectionReason!,
                                style: TextStyle(
                                  color: Colors.red.shade700,
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                              SizedBox(height: 16.h),
                            ],

                            if (isPending)
                              Container(
                                width: double.infinity,
                                padding: EdgeInsets.symmetric(vertical: 10.h),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(10.r),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: Center(
                                  child: Text(
                                    "تم رفع المستند وهو قيد المراجعة من الإدارة",
                                    style: TextStyle(
                                      color: const Color(0xFFD97706),
                                      fontSize: 13.sp,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ),
                              )
                            else
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  onPressed: isUploading ? null : () => _handleReupload(context, doc),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.beepgoAccentYellow,
                                    foregroundColor: Colors.white,
                                    padding: EdgeInsets.symmetric(vertical: 12.h),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12.r),
                                    ),
                                  ),
                                  icon: isUploading
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                        )
                                      : const Icon(Icons.upload_file_outlined, size: 18),
                                  label: Text(
                                    isUploading ? "جاري الرفع..." : "إعادة رفع المستند",
                                    style: TextStyle(
                                      fontSize: 14.sp,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),

                SizedBox(height: 24.h),

                // Sign Out Option
                Center(
                  child: TextButton.icon(
                    onPressed: () async {
                      await vm.signOut();
                    },
                    icon: const Icon(Icons.logout, color: Colors.red, size: 18),
                    label: const Text(
                      "تسجيل الخروج",
                      style: TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
