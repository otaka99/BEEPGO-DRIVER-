import 'package:beepgo_driver/utils/log.dart';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_driver/gui/design/bg_design.dart';
import 'package:beepgo_driver/utils/app_theme.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' hide context;
import 'package:path_provider/path_provider.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../model/driver_document.dart';
import '../../utils/support_attachment_helper.dart';
import '../widgets/beepgo_auth_widgets.dart';

class AddEditDocumentScreen extends StatefulWidget {
  final DriverDocument? document;
  final int? documentIndex;
  final ThisApplicationViewModel thisAppModel;
  final String? prefilledName;
  
  const AddEditDocumentScreen(
    this.thisAppModel, {
    Key? key,
    this.document,
    this.documentIndex,
    this.prefilledName,
  }) : super(key: key);

  @override
  AddEditDocumentScreenState createState() => AddEditDocumentScreenState();
}

class AddEditDocumentScreenState extends State<AddEditDocumentScreen> {
  final ImagePicker _picker = ImagePicker();
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _documentNameController = TextEditingController();
  final TextEditingController _documentNumberController = TextEditingController();
  final TextEditingController _documentExpiryDateController = TextEditingController();

  String? documentFileName;

  bool get isImageOnlyDocument {
    final name = _documentNameController.text.toLowerCase();
    bool isCriminal = name.contains("صحيفة الحالة الجنائية") || name.contains("فيش") || name.contains("جنائية") || name.contains("criminal") || name.contains("record") || name.contains("background");
    bool isPhoto = name.contains("صورة شخصية") || name.contains("صورة") || name.contains("personal") || name.contains("photo") || name.contains("avatar") || name.contains("picture");
    bool isDrug = name.contains("تحليل المخدرات") || name.contains("تحليل") || name.contains("مخدرات") || name.contains("drug") || name.contains("test");
    return isCriminal || isPhoto || isDrug;
  }

  @override
  void initState() {
    if (widget.document != null) {
      _documentNameController.text = widget.document!.documentName ?? "";
      _documentNumberController.text = widget.document!.documentNumber ?? "";
      _documentExpiryDateController.text = widget.document!.documentExpiryDate ?? "";
      if (widget.document!.status == 'rejected') {
        documentFileName = null;
      } else {
        documentFileName = widget.document!.documentLocalFilePath;
      }
    } else if (widget.prefilledName != null) {
      _documentNameController.text = widget.prefilledName!;
    }
    super.initState();
  }

  @override
  void dispose() {
    _documentNameController.dispose();
    _documentNumberController.dispose();
    _documentExpiryDateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BeepGoAuthScaffold(
      appBar: BgAppBar(
        title: widget.document == null ? 'إضافة مستند' : 'تعديل مستند',
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Upload Container
            buildDocumentImageField(),
            SizedBox(height: 24.h),

            // Form inputs inside card
            Container(
              padding: EdgeInsets.all(20.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 15,
                    offset: const Offset(0, 6),
                  )
                ],
              ),
              child: Column(
                children: [
                  BeepGoTextField(
                    controller: _documentNameController,
                    label: "اسم المستند",
                    hint: "مثال : رخصة قيادة",
                    readOnly: true,
                    prefixIcon: const Icon(Icons.description_outlined, color: AppTheme.normalGrey),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return "اسم المستند مطلوب";
                      }
                      return null;
                    },
                  ),
                  if (!isImageOnlyDocument) ...[
                    SizedBox(height: 20.h),
                    BeepGoTextField(
                      controller: _documentNumberController,
                      label: "رقم المستند",
                      hint: "أدخل رقم المستند",
                      keyboardType: (_documentNameController.text.toLowerCase().contains("بطاقة") || _documentNameController.text.toLowerCase().contains("القومي"))
                          ? TextInputType.number
                          : TextInputType.text,
                      prefixIcon: const Icon(Icons.confirmation_number_outlined, color: AppTheme.normalGrey),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return "رقم المستند مطلوب";
                        }
                        final name = _documentNameController.text.toLowerCase();
                        bool isNationalId = name.contains("بطاقة") || name.contains("القومي") || name.contains("national");
                        if (isNationalId && !RegExp(r'^\d{14}$').hasMatch(value.trim())) {
                          return "يجب أن يتكون الرقم القومي من 14 رقماً";
                        }
                        return null;
                      },
                    ),
                    SizedBox(height: 20.h),
                    BeepGoTextField(
                      controller: _documentExpiryDateController,
                      label: "تاريخ انتهاء المستند",
                      hint: "mm/dd/yyyy",
                      readOnly: true,
                      prefixIcon: const Icon(Icons.calendar_today_outlined, color: AppTheme.normalGrey),
                      onTap: () async {
                        DateTime? pickedDate = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          firstDate: DateTime.now(),
                          lastDate: DateTime(2100),
                        );
                        if (pickedDate != null) {
                          setState(() {
                            _documentExpiryDateController.text = pickedDate.toString().substring(0, 10);
                          });
                        }
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return "تاريخ انتهاء المستند مطلوب";
                        }
                        return null;
                      },
                    ),
                  ],
                ],
              ),
            ),
            
            SizedBox(height: 32.h),

            // Submit Button
            Builder(
              builder: (context) {
                final bool isRejectedDoc = widget.document?.status == 'rejected';
                final bool hasValidLocal = documentFileName != null && checkFileExist(documentFileName!);
                final bool hasRemote = widget.document?.documentRemoteFilePath != null && widget.document!.documentRemoteFilePath!.isNotEmpty;
                final bool canSave = isRejectedDoc ? hasValidLocal : (hasValidLocal || hasRemote);

                return BeepGoPrimaryButton(
                  text: "حفظ المستند",
                  icon: const Icon(Icons.save_outlined, color: Colors.white, size: 20),
                  onPressed: !canSave
                      ? null
                      : () async {
                          if (_formKey.currentState!.validate()) {
                            final bool hasNewLocal = documentFileName != null && checkFileExist(documentFileName!);
                            final bool wasRejected = widget.document?.status == 'rejected' ||
                                widget.document?.status == 'replaced' ||
                                (widget.document?.rejectionReason != null && widget.document!.rejectionReason!.isNotEmpty) ||
                                (widget.document?.latestRejectedReason != null && widget.document!.latestRejectedReason!.isNotEmpty);

                            String? newStatus = widget.document?.status;
                            String? newRejectionReason = widget.document?.rejectionReason;

                            if (wasRejected && hasNewLocal) {
                              newStatus = 'replaced';
                              newRejectionReason = null;
                            }

                            DriverDocument driverDocument = DriverDocument(
                              id: widget.document?.id,
                              documentName: _documentNameController.text,
                              documentNumber: isImageOnlyDocument ? "" : _documentNumberController.text,
                              documentExpiryDate: isImageOnlyDocument ? "" : _documentExpiryDateController.text,
                              documentLocalFilePath: hasNewLocal
                                  ? documentFileName
                                  : widget.document?.documentLocalFilePath,
                              documentRemoteFilePath: widget.document?.documentRemoteFilePath,
                              status: newStatus,
                              rejectionReason: newRejectionReason,
                              latestRejectedReason: widget.document?.rejectionReason ?? widget.document?.latestRejectedReason,
                              hasPendingReplacement: widget.document?.hasPendingReplacement ?? false,
                              pendingRequestId: widget.document?.pendingRequestId,
                              pendingReplacement: widget.document?.pendingReplacement,
                            );
                            widget.thisAppModel.saveEditDriverDocument(driverDocument, widget.documentIndex);
                            Navigator.pop(context);
                          }
                        },
                );
              },
            ),

            // Delete Button (only if editing an existing doc)
            if (widget.document != null) ...[
              SizedBox(height: 16.h),
              BeepGoSecondaryButton(
                text: "حذف المستند",
                icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 20),
                onPressed: () async {
                  showDialog(
                    context: context,
                    builder: (context) {
                      return AlertDialog(
                        title: const Text('هل أنت متأكد؟', textAlign: TextAlign.right),
                        content: const Text('هل تريد حذف هذا المستند؟', textAlign: TextAlign.right),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('لا'),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.pop(context);
                              widget.thisAppModel.deleteDriverDocument(widget.documentIndex);
                              Navigator.pop(context);
                            },
                            child: const Text('نعم'),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ],
            SizedBox(height: 24.h),
          ],
        ),
      ),
    );
  }

  Widget buildDocumentImageField() {
    final bool hasLocalFile = documentFileName != null && checkFileExist(documentFileName!);
    final bool hasRemoteFile = widget.document?.documentRemoteFilePath != null && widget.document!.documentRemoteFilePath!.isNotEmpty;
    final bool hasAnyImage = hasLocalFile || hasRemoteFile;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!hasAnyImage) ...[
          // Missing Warning Chip
          Center(
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline_rounded, color: Colors.red, size: 16),
                  SizedBox(width: 6.w),
                  const Text(
                    "يرجى إضافة صورة المستند",
                    style: TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: 16.h),
        ],
        
        InkWell(
          onTap: () => _showImageSourceDialog(context),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            height: 200.h,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppTheme.beepgoBackground,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: !hasAnyImage ? Colors.red.withOpacity(0.3) : AppTheme.lightGrey,
                width: 1.5,
              ),
            ),
            child: hasLocalFile
                ? Stack(
                    children: [
                      PositionExpanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.file(
                            File(documentFileName!),
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: FloatingActionButton.small(
                          heroTag: "delete_img",
                          backgroundColor: Colors.red,
                          onPressed: () {
                            setState(() {
                              documentFileName = null;
                            });
                          },
                          child: const Icon(Icons.delete_outline, color: Colors.white),
                        ),
                      ),
                    ],
                  )
                : hasRemoteFile
                    ? Stack(
                        children: [
                          PositionExpanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: CachedNetworkImage(
                                imageUrl: widget.document!.documentRemoteFilePath!,
                                fit: BoxFit.cover,
                                errorWidget: (context, url, error) => const Center(
                                  child: Icon(Icons.broken_image, size: 48, color: Colors.grey),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 10,
                            right: 10,
                            child: FloatingActionButton.small(
                              heroTag: "change_img",
                              backgroundColor: AppTheme.beepgoDarkNavy,
                              onPressed: () => _showImageSourceDialog(context),
                              child: const Icon(Icons.edit, color: Colors.white),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: EdgeInsets.all(12.w),
                            decoration: BoxDecoration(
                              color: AppTheme.beepgoDarkNavy.withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.add_photo_alternate_outlined,
                              color: AppTheme.beepgoDarkNavy,
                              size: 32,
                            ),
                          ),
                          SizedBox(height: 12.h),
                          const Text(
                            "إضافة صورة المستند",
                            style: TextStyle(
                              color: AppTheme.beepgoDarkNavy,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              fontFamily: 'Cairo',
                            ),
                          ),
                          SizedBox(height: 4.h),
                          const Text(
                            "حد أقصى 5MB (PNG, JPG)",
                            style: TextStyle(
                              color: AppTheme.normalGrey,
                              fontSize: 12,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
          ),
        ),
      ],
    );
  }

  void _showImageSourceDialog(BuildContext context) {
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
                  pickDocumentImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: AppTheme.beepgoDarkNavy),
                title: const Text('معرض الصور', style: TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Cairo')),
                onTap: () async {
                  Navigator.pop(context);
                  pickDocumentImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> pickDocumentImage(ImageSource source) async {
    final pickedFile = await _picker.pickImage(
      source: source,
      imageQuality: 50,
    );

    if (pickedFile == null) return;

    final int bytes = await pickedFile.length();
    final validation = SupportAttachmentHelper.validateImage(
      filePath: pickedFile.path,
      sizeBytes: bytes,
    );
    if (!validation.isValid) {
      if (!mounted) return;
      final msg = validation.errorMessage ?? "صيغة أو حجم الصورة غير مدعوم";
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg, style: const TextStyle(fontFamily: 'Cairo')),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    // copy image to app persistent directory
    String folder = await createFolder('driver_documents');
    File file = File(pickedFile.path);
    String fileName = "${DateTime.now().millisecondsSinceEpoch}_${basename(file.path)}";
    File newImage = await file.copy('$folder/$fileName');

    setState(() {
      if (kDebugMode) {
        logDebug(newImage.path);
      }
      documentFileName = newImage.path;
    });
  }

  Future<String> createFolder(String folderName) async {
    final baseDir = await getApplicationDocumentsDirectory();
    final dir = Directory('${baseDir.path}/$folderName');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir.path;
  }

  bool checkFileExist(String s) {
    File file = File(s);
    return file.existsSync();
  }
}

// Simple Helper to layout children fully expanded inside Stack
class PositionExpanded extends StatelessWidget {
  final Widget child;
  const PositionExpanded({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: child,
    );
  }
}
