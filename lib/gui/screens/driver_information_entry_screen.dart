import 'dart:io';

import 'package:flutter/material.dart';
import 'package:ezbusdriver/utils/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../services/service_locator.dart';
import '../../view_models/this_application_view_model.dart';
import '../widgets/form_error.dart';
import 'add_edit_document_screen.dart';
import 'driver_under_review_screen.dart';
import '../widgets/beepgo_auth_widgets.dart';
import '../../model/driver_document.dart';
import '../../model/rejected_document.dart';

class DriverInformationEntryScreen extends StatefulWidget {
  final bool isCorrectionMode;
  const DriverInformationEntryScreen({super.key, this.isCorrectionMode = false});

  @override
  DriverInformationEntryScreenState createState() => DriverInformationEntryScreenState();
}

class DriverInformationEntryScreenState extends State<DriverInformationEntryScreen> {
  ThisApplicationViewModel thisApplicationViewModel = serviceLocator<ThisApplicationViewModel>();
  int activeStep = 0;
  int upperBound = 1;
  
  final List<GlobalKey<FormState>> _formKeys = [
    GlobalKey<FormState>(),
    GlobalKey<FormState>(),
  ];

  TextEditingController? _firstNameController,
      _lastNameController,
      _phoneNumberController,
      _addressController,
      _licenseController,
      _vehicleLicenseController;

  String? selectedDriverType;
  String? selectedVehicleType;

  List<String> errors = [];
  String? responseMessage;

  @override
  void initState() {
    _firstNameController = TextEditingController();
    _lastNameController = TextEditingController();
    _phoneNumberController = TextEditingController();
    _addressController = TextEditingController();
    _licenseController = TextEditingController();
    _vehicleLicenseController = TextEditingController();

    loadDriverDataToGui(thisApplicationViewModel);
    thisApplicationViewModel.getDriverDataFromServer();
    if (widget.isCorrectionMode || thisApplicationViewModel.driverData.documentReviewState == 'correction_required') {
      activeStep = 1;
    }
    super.initState();
  }

  @override
  void dispose() {
    _firstNameController?.dispose();
    _lastNameController?.dispose();
    _phoneNumberController?.dispose();
    _addressController?.dispose();
    _licenseController?.dispose();
    _vehicleLicenseController?.dispose();
    super.dispose();
  }

  bool isExpired(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return false;
    try {
      DateTime expiry = DateTime.parse(dateStr);
      return expiry.isBefore(DateTime.now());
    } catch (e) {
      return false;
    }
  }

  bool isDocumentValid(DriverDocument? doc) {
    if (doc == null) return false;
    bool hasRemote = doc.documentRemoteFilePath != null && doc.documentRemoteFilePath!.isNotEmpty;
    bool hasLocal = doc.documentLocalFilePath != null &&
        doc.documentLocalFilePath!.isNotEmpty &&
        File(doc.documentLocalFilePath!).existsSync();
    return hasRemote || hasLocal;
  }

  // Returns matched document and its index in the documents list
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

  bool get isSubmitEnabled {
    final docs = thisApplicationViewModel.driverData.documents;
    final licMatch = findMatchingDocument("license", docs);
    final idMatch = findMatchingDocument("national_id", docs);
    final crimMatch = findMatchingDocument("criminal", docs);
    final photoMatch = findMatchingDocument("photo", docs);
    final drugMatch = findMatchingDocument("drug_test", docs);

    bool hasLicense = licMatch != null && isDocumentValid(licMatch["document"] as DriverDocument) && !isExpired((licMatch["document"] as DriverDocument).documentExpiryDate);
    bool hasId = idMatch != null && isDocumentValid(idMatch["document"] as DriverDocument) && !isExpired((idMatch["document"] as DriverDocument).documentExpiryDate);
    bool hasCriminal = crimMatch != null && isDocumentValid(crimMatch["document"] as DriverDocument) && !isExpired((crimMatch["document"] as DriverDocument).documentExpiryDate);
    bool hasPhoto = photoMatch != null && isDocumentValid(photoMatch["document"] as DriverDocument) && !isExpired((photoMatch["document"] as DriverDocument).documentExpiryDate);
    bool hasDrugTest = drugMatch != null && isDocumentValid(drugMatch["document"] as DriverDocument);
    
    bool allRequiredPresent = false;
    if (selectedDriverType == 'with_vehicle') {
      final vehMatch = findMatchingDocument("vehicle", docs);
      bool hasVehicle = vehMatch != null && isDocumentValid(vehMatch["document"] as DriverDocument) && !isExpired((vehMatch["document"] as DriverDocument).documentExpiryDate);
      allRequiredPresent = hasLicense && hasId && hasVehicle && hasCriminal && hasPhoto && hasDrugTest;
    } else {
      allRequiredPresent = hasLicense && hasId && hasCriminal && hasPhoto && hasDrugTest;
    }

    if (!allRequiredPresent) return false;

    final hasUnresolvedRejected = docs?.any((d) => (d is DriverDocument) && d.status == 'rejected') ?? false;
    if (hasUnresolvedRejected) return false;

    return true;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ThisApplicationViewModel>(
      builder: (context, thisAppModel, child) {
        if (thisAppModel.saveDriverDataLoadingState.loadError == 1) {
          errors.clear();
          if (thisAppModel.saveDriverDataLoadingState.error != null) {
            errors.add(thisAppModel.saveDriverDataLoadingState.error!);
          }
        }
        return BeepGoAuthScaffold(
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            title: const Text(
              "بيانات السائق",
              style: TextStyle(
                color: AppTheme.beepgoDarkNavy,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
            ),
            centerTitle: true,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OnboardingStepHeader(
                step: activeStep + 1,
                totalSteps: upperBound + 1,
                title: activeStep == 0 ? "البيانات الأساسية" : "المستندات القانونية",
              ),
              SizedBox(height: 24.h),
              
              // Wizard Body inside a modern rounded container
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
                child: wizardBody(thisAppModel),
              ),
              
              if (errors.isNotEmpty) ...[
                SizedBox(height: 16.h),
                FormError(errors: errors),
              ],
              
              SizedBox(height: 32.h),
              
              // Bottom actions
              Row(
                children: [
                  if (activeStep != 0) ...[
                    Expanded(
                      child: BeepGoSecondaryButton(
                        text: "السابق",
                        onPressed: () {
                          if (activeStep > 0) {
                            setState(() {
                              activeStep--;
                            });
                          }
                        },
                      ),
                    ),
                    SizedBox(width: 16.w),
                  ] else ...[
                    Expanded(
                      child: BeepGoSecondaryButton(
                        text: "حفظ",
                        onPressed: () {
                          setState(() {
                            errors.clear();
                          });
                          if (_formKeys[activeStep].currentState == null || _formKeys[activeStep].currentState!.validate()) {
                            updateDriverData(thisAppModel);
                            thisAppModel.saveDriverDataEndpoint(0);
                          }
                        },
                      ),
                    ),
                    SizedBox(width: 16.w),
                  ],
                  
                  Expanded(
                    child: BeepGoPrimaryButton(
                      text: activeStep != upperBound ? "التالي" : "إرسال للمراجعة",
                      isLoading: thisAppModel.saveDriverDataLoadingState.inLoading(),
                      onPressed: () {
                        if (activeStep < upperBound) {
                          setState(() {
                            errors.clear();
                          });
                          if (_formKeys[activeStep].currentState == null || _formKeys[activeStep].currentState!.validate()) {
                            updateDriverData(thisAppModel);
                            setState(() {
                              activeStep++;
                            });
                          }
                        } else if (activeStep == upperBound) {
                          setState(() {
                            errors.clear();
                          });
                          updateDriverData(thisAppModel);
                          
                           // Validate required documents
                          final docs = thisAppModel.driverData.documents;
                          
                          DriverDocument? getDoc(String key) {
                            final match = findMatchingDocument(key, docs);
                            return match != null ? (match["document"] as DriverDocument) : null;
                          }

                          List<String> missingDocs = [];
                          List<String> invalidFileDocs = [];

                          final reqConfigs = [
                            {"key": "license", "name": "رخصة القيادة"},
                            if (selectedDriverType == 'with_vehicle') {"key": "vehicle", "name": "رخصة المركبة"},
                            {"key": "national_id", "name": "بطاقة الرقم القومي"},
                            {"key": "criminal", "name": "صحيفة الحالة الجنائية"},
                            {"key": "drug_test", "name": "تحليل المخدرات"},
                            {"key": "photo", "name": "صورة شخصية"},
                          ];

                          for (var cfg in reqConfigs) {
                            final key = cfg["key"]!;
                            final name = cfg["name"]!;
                            final d = getDoc(key);
                            if (d == null) {
                              missingDocs.add(name);
                            } else if (!isDocumentValid(d)) {
                              invalidFileDocs.add("تعذر الوصول إلى ملف $name، يرجى اختياره مرة أخرى");
                            }
                          }
                          
                          final isCorrection = widget.isCorrectionMode || thisAppModel.driverData.documentReviewState == 'correction_required';
                          
                          if (missingDocs.isNotEmpty) {
                            setState(() {
                              errors.add("يرجى رفع المستندات المطلوبة: ${missingDocs.join('، ')}");
                            });
                            return;
                          }
                          if (invalidFileDocs.isNotEmpty) {
                            setState(() {
                              errors.addAll(invalidFileDocs);
                            });
                            return;
                          }

                          if (isCorrection) {
                            final hasUnresolvedRejected = thisAppModel.driverData.documents?.any((d) {
                              if (d is DriverDocument && d.status == 'rejected') {
                                bool hasNewFile = d.documentLocalFilePath != null &&
                                    d.documentLocalFilePath!.isNotEmpty &&
                                    File(d.documentLocalFilePath!).existsSync();
                                return !hasNewFile && !d.hasPendingReplacement;
                              }
                              return false;
                            }) ?? false;

                            if (hasUnresolvedRejected) {
                              setState(() {
                                errors.add("يرجى إعادة رفع جميع المستندات المرفوضة قبل الإرسال للمراجعة.");
                              });
                              return;
                            }
                          }
                          
                          thisAppModel.saveDriverDataEndpoint(1, onSuccess: () {
                            if (mounted) {
                              Navigator.pushAndRemoveUntil(
                                context,
                                MaterialPageRoute(builder: (context) => const DriverUnderReviewScreen()),
                                (route) => false,
                              );
                            }
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget wizardBody(ThisApplicationViewModel thisAppModel) {
    switch (activeStep) {
      case 0:
        return driverInformation(thisAppModel);
      case 1:
        return legalDocuments(thisAppModel);
      default:
        return Container();
    }
  }

  Widget driverInformation(ThisApplicationViewModel thisAppModel) {
    return Form(
      key: _formKeys[activeStep],
      child: Column(
        children: [
          BeepGoTextField(
            controller: _firstNameController,
            label: "الاسم الأول",
            hint: "أدخل الاسم الأول",
            prefixIcon: const Icon(Icons.person_outline, color: AppTheme.normalGrey),
            validator: (value) => validateText(value, "الاسم الأول"),
          ),
          SizedBox(height: 16.h),
          BeepGoTextField(
            controller: _lastNameController,
            label: "الاسم الأخير",
            hint: "أدخل الاسم الأخير",
            prefixIcon: const Icon(Icons.person_outline, color: AppTheme.normalGrey),
            validator: (value) => validateText(value, "الاسم الأخير"),
          ),
          SizedBox(height: 16.h),
          BeepGoTextField(
            controller: _addressController,
            label: "العنوان",
            hint: "مثال: شارع الهرم، الجيزة",
            prefixIcon: const Icon(Icons.location_on_outlined, color: AppTheme.normalGrey),
            validator: (value) => validateText(value, "العنوان"),
          ),
          SizedBox(height: 16.h),
          BeepGoTextField(
            controller: _phoneNumberController,
            label: "رقم الهاتف",
            hint: "01012345678",
            keyboardType: TextInputType.phone,
            prefixIcon: const Icon(Icons.phone_outlined, color: AppTheme.normalGrey),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return validateText(value, "رقم الهاتف");
              }
              if (value.length <= 5 || int.tryParse(value) == null) {
                return 'يرجى إدخال رقم هاتف صحيح';
              }
              return null;
            },
          ),
          SizedBox(height: 16.h),
          BeepGoTextField(
            controller: _licenseController,
            label: "رقم رخصة القيادة",
            hint: "DL-458276",
            prefixIcon: const Icon(Icons.card_membership_outlined, color: AppTheme.normalGrey),
            validator: (value) => validateText(value, "رقم رخصة القيادة"),
          ),
          SizedBox(height: 16.h),
          BeepGoDropdownField<String>(
            label: "نوع التسجيل",
            hint: "اختر نوع التسجيل",
            value: selectedDriverType,
            items: const [
              DropdownMenuItem(
                value: 'without_vehicle',
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text('سائق بدون سيارة', textDirection: TextDirection.rtl),
                ),
              ),
              DropdownMenuItem(
                value: 'with_vehicle',
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text('سائق بسيارة', textDirection: TextDirection.rtl),
                ),
              ),
            ],
            prefixIcon: const Icon(Icons.person_outline, color: AppTheme.normalGrey),
            onChanged: (value) {
              setState(() {
                selectedDriverType = value;
              });
            },
            validator: (value) {
              if (value == null || value.isEmpty) {
                return "نوع التسجيل مطلوب";
              }
              return null;
            },
          ),
          if (selectedDriverType == 'with_vehicle') ...[
            SizedBox(height: 16.h),
            BeepGoDropdownField<String>(
              label: "نوع المركبة",
              hint: "اختر نوع المركبة",
              value: selectedVehicleType,
              items: const [
                DropdownMenuItem(
                  value: 'bus',
                  child: Align(alignment: Alignment.centerRight, child: Text('باص')),
                ),
                DropdownMenuItem(
                  value: 'mini_bus',
                  child: Align(alignment: Alignment.centerRight, child: Text('ميني باص')),
                ),
                DropdownMenuItem(
                  value: 'coaster',
                  child: Align(alignment: Alignment.centerRight, child: Text('كوستر')),
                ),
                DropdownMenuItem(
                  value: 'hiace',
                  child: Align(alignment: Alignment.centerRight, child: Text('هاي إس')),
                ),
                DropdownMenuItem(
                  value: 'car',
                  child: Align(alignment: Alignment.centerRight, child: Text('سيارة')),
                ),
                DropdownMenuItem(
                  value: 'other',
                  child: Align(alignment: Alignment.centerRight, child: Text('أخرى')),
                ),
              ],
              prefixIcon: const Icon(Icons.directions_bus_outlined, color: AppTheme.normalGrey),
              onChanged: (value) {
                setState(() {
                  selectedVehicleType = value;
                });
              },
              validator: (value) {
                if (selectedDriverType == 'with_vehicle' && (value == null || value.isEmpty)) {
                  return "نوع المركبة مطلوب";
                }
                return null;
              },
            ),
            SizedBox(height: 16.h),
            BeepGoTextField(
              controller: _vehicleLicenseController,
              label: "رقم لوحة المركبة",
              hint: "أدخل رقم لوحة المركبة",
              prefixIcon: const Icon(Icons.subtitles_outlined, color: AppTheme.normalGrey),
              textInputAction: TextInputAction.done,
              validator: (value) {
                if (selectedDriverType == 'with_vehicle' && (value == null || value.trim().isEmpty)) {
                  return "رقم لوحة المركبة مطلوب";
                }
                return null;
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget legalDocuments(ThisApplicationViewModel thisAppModel) {
    // Required documents list based on selected driver type
    final requiredDocConfigs = [
      {
        "key": "license",
        "name": "رخصة القيادة",
        "missingSubtitle": "مستند إلزامي للتفعيل",
        "expiredSubtitle": "يرجى رفع نسخة سارية",
        "icon": Icons.card_membership_outlined,
      },
      if (selectedDriverType == 'with_vehicle')
        {
          "key": "vehicle",
          "name": "رخصة المركبة",
          "missingSubtitle": "مستند إلزامي للتفعيل",
          "expiredSubtitle": "يرجى رفع نسخة سارية",
          "icon": Icons.directions_car_filled_outlined,
        },
      {
        "key": "national_id",
        "name": "بطاقة الرقم القومي",
        "missingSubtitle": "مستند إلزامي للتفعيل",
        "expiredSubtitle": "يرجى رفع نسخة سارية",
        "icon": Icons.badge_outlined,
      },
      {
        "key": "criminal",
        "name": "صحيفة الحالة الجنائية",
        "missingSubtitle": "مستند إلزامي للتفعيل",
        "expiredSubtitle": "يرجى رفع نسخة سارية",
        "icon": Icons.security_outlined,
      },
      {
        "key": "drug_test",
        "name": "تحليل المخدرات",
        "missingSubtitle": "مستند إلزامي للتفعيل",
        "expiredSubtitle": "يرجى رفع نسخة سارية",
        "icon": Icons.science_outlined,
      },
      {
        "key": "photo",
        "name": "صورة شخصية",
        "missingSubtitle": "خلفية بيضاء واضحة",
        "expiredSubtitle": "يرجى رفع صورة شخصية سارية",
        "icon": Icons.account_circle_outlined,
      },
    ];

    List<Widget> cards = [];

    for (var config in requiredDocConfigs) {
      final key = config["key"] as String;
      final match = findMatchingDocument(key, thisAppModel.driverData.documents);
      DriverDocument? doc;
      int? docIndex;
      
      if (match != null) {
        doc = match["document"] as DriverDocument;
        docIndex = match["index"] as int;
      }

      String subtitle = config["missingSubtitle"] as String;
      String statusText = "مطلوب";
      Color statusColor = Colors.orange;
      IconData statusIcon = Icons.warning_amber_rounded;
      bool isInteractive = true;

      final rejFromList = thisAppModel.driverData.rejectedDocuments?.firstWhere(
        (r) {
          final rName = (r.documentName ?? "").toLowerCase();
          if (key == "license") return rName.contains("رخصة القيادة") || rName.contains("قيادة");
          if (key == "national_id") return rName.contains("بطاقة") || rName.contains("قومي");
          if (key == "vehicle") return rName.contains("رخصة المركبة") || rName.contains("مركبة");
          if (key == "criminal") return rName.contains("جنائية") || rName.contains("فيش");
          if (key == "drug_test") return rName.contains("مخدرات") || rName.contains("تحليل");
          if (key == "photo") return rName.contains("صورة");
          return false;
        },
        orElse: () => RejectedDocument(),
      );

      final bool hasValidFile = isDocumentValid(doc);
      final bool docIsExpired = doc?.documentExpiryDate != null && doc!.documentExpiryDate!.isNotEmpty && isExpired(doc.documentExpiryDate);

      final bool isPending = doc?.hasPendingReplacement == true || doc?.status == 'pending';
      final bool isLocallyReplaced = doc?.status == 'replaced';
      final bool isRejected = (doc?.status == 'rejected' || (rejFromList?.documentName != null && !isPending)) && !isLocallyReplaced && doc?.status != 'approved';
      final bool isApproved = doc?.status == 'approved' || (doc != null && doc.documentRemoteFilePath != null && doc.documentRemoteFilePath!.isNotEmpty && !isRejected && !isPending && !isLocallyReplaced);

      // Check if replacement is ready for submission
      bool isReplacementReady = false;
      if (isLocallyReplaced && !isPending) {
        if (key == "license" || key == "national_id" || key == "vehicle") {
          if (!docIsExpired &&
              doc?.documentExpiryDate != null && doc!.documentExpiryDate!.trim().isNotEmpty &&
              doc.documentNumber != null && doc.documentNumber!.trim().isNotEmpty) {
            isReplacementReady = true;
          }
        } else {
          isReplacementReady = true;
        }
      }

      // Check if locally completed for initial onboarding
      bool isLocallyCompleted = false;
      if (!isRejected && !isLocallyReplaced && doc != null && hasValidFile && !isPending && !isApproved) {
        if (key == "license" || key == "national_id" || key == "vehicle") {
          if (!docIsExpired &&
              doc.documentExpiryDate != null && doc.documentExpiryDate!.trim().isNotEmpty &&
              doc.documentNumber != null && doc.documentNumber!.trim().isNotEmpty) {
            isLocallyCompleted = true;
          }
        } else {
          // criminal, drug_test, photo are image-only
          isLocallyCompleted = true;
        }
      }

      final bool isUploading = thisAppModel.saveDriverDataLoadingState.inLoading();
      final bool hasUploadFailed = thisAppModel.saveDriverDataLoadingState.loadError == 1;

      if (isUploading && doc != null && hasValidFile && !isApproved) {
        subtitle = "جاري رفع ملف المستند...";
        statusText = "جاري الرفع";
        statusColor = const Color(0xFF2563EB); // Blue
        statusIcon = Icons.cloud_upload_outlined;
        isInteractive = false;
      } else if (hasUploadFailed && doc != null && doc.documentLocalFilePath != null && doc.documentLocalFilePath!.isNotEmpty) {
        subtitle = "فشل في رفع المستند، انقر لإعادة المحاولة";
        statusText = "فشل الرفع";
        statusColor = Colors.red;
        statusIcon = Icons.refresh_rounded;
        isInteractive = true;
      } else if (isPending) {
        subtitle = "تم رفع النسخة الجديدة وهي في انتظار مراجعة الإدارة.";
        statusText = "قيد المراجعة";
        statusColor = const Color(0xFFD97706); // Amber
        statusIcon = Icons.hourglass_top_rounded;
        isInteractive = false;
      } else if (isReplacementReady) {
        subtitle = "تم اختيار المستند البديل بنجاح وجاهز للإرسال";
        statusText = "تم الاستبدال";
        statusColor = Colors.green;
        statusIcon = Icons.check_circle_outline_rounded;
        isInteractive = true;
      } else if (isRejected) {
        final reasonText = doc?.rejectionReason ?? doc?.latestRejectedReason ?? rejFromList?.rejectionReason ?? "غير محدد";
        subtitle = "سبب الرفض: $reasonText";
        statusText = "مرفوض";
        statusColor = Colors.red;
        statusIcon = Icons.cancel_outlined;
        isInteractive = true;
      } else if (docIsExpired) {
        subtitle = config["expiredSubtitle"] as String;
        statusText = "منتهي";
        statusColor = Colors.red;
        statusIcon = Icons.warning_amber_rounded;
        isInteractive = true;
      } else if (isApproved) {
        subtitle = "مستند معتمد من الإدارة";
        statusText = "معتمد";
        statusColor = Colors.green;
        statusIcon = Icons.check_circle_outline_rounded;
        isInteractive = !widget.isCorrectionMode;
      } else if (doc != null && doc.documentRemoteFilePath != null && doc.documentRemoteFilePath!.isNotEmpty) {
        subtitle = "تم رفع المستند بنجاح على الخادم";
        statusText = "تم الرفع";
        statusColor = Colors.green;
        statusIcon = Icons.cloud_done_outlined;
        isInteractive = !widget.isCorrectionMode;
      } else if (isLocallyCompleted) {
        subtitle = "تم اختيار الملف بنجاح وجاهز للإرسال";
        statusText = "تم الاختيار";
        statusColor = const Color(0xFF0D9488); // Teal
        statusIcon = Icons.file_present_rounded;
        isInteractive = true;
      } else {
        subtitle = config["missingSubtitle"] as String;
        statusText = "مطلوب";
        statusColor = Colors.orange;
        statusIcon = Icons.warning_amber_rounded;
        isInteractive = true;
      }

      cards.add(
        buildDocumentCard(
          name: config["name"] as String,
          subtitle: subtitle,
          statusText: statusText,
          statusColor: statusColor,
          statusIcon: statusIcon,
          docIcon: config["icon"] as IconData,
          isInteractive: isInteractive,
          onTap: isInteractive ? () async {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => AddEditDocumentScreen(
                  thisAppModel,
                  document: doc,
                  documentIndex: docIndex,
                  prefilledName: doc?.documentName ?? (config["name"] as String),
                ),
              ),
            );
            if (mounted) {
              setState(() {});
            }
          } : null,
        ),
      );
      cards.add(SizedBox(height: 12.h));
    }

    final isCorrection = widget.isCorrectionMode || thisAppModel.driverData.documentReviewState == 'correction_required';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isCorrection
              ? "يرجى تصحيح وإعادة رفع المستندات المرفوضة أدناه للمراجعة."
              : "يرجى استكمال رفع المستندات التالية لتفعيل حسابك والبدء في تلقي الرحلات.",
          style: TextStyle(
            color: isCorrection ? Colors.red.shade700 : AppTheme.normalGrey,
            fontSize: 14.sp,
            fontWeight: isCorrection ? FontWeight.bold : FontWeight.normal,
            fontFamily: 'Cairo',
          ),
          textAlign: TextAlign.start,
        ),
        SizedBox(height: 20.h),
        ...cards,
      ],
    );
  }

  Widget buildDocumentCard({
    required String name,
    required String subtitle,
    required String statusText,
    required Color statusColor,
    required IconData statusIcon,
    required IconData docIcon,
    required bool isInteractive,
    required VoidCallback? onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: statusColor.withOpacity(0.4),
          width: 1.5,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: Row(
              children: [
                // Right: Document type Icon
                Container(
                  padding: EdgeInsets.all(10.w),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(docIcon, color: statusColor, size: 24),
                ),
                SizedBox(width: 14.w),
                // Middle: Document Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          color: AppTheme.beepgoDarkNavy,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          fontFamily: 'Cairo',
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: statusColor == Colors.green ? AppTheme.normalGrey : statusColor,
                          fontSize: 12,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                // Left: Status Badge
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, color: statusColor, size: 14),
                      SizedBox(width: 4.w),
                      Text(
                        statusText,
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String? validateText(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return "$fieldName مطلوب";
    }
    return null;
  }

  void updateDriverData(ThisApplicationViewModel thisAppModel) {
    thisAppModel.driverData.firstName = _firstNameController!.text;
    thisAppModel.driverData.lastName = _lastNameController!.text;
    thisAppModel.driverData.email = thisAppModel.currentUser?.email ?? thisAppModel.driverData.email;
    thisAppModel.driverData.phoneNumber = _phoneNumberController!.text;
    thisAppModel.driverData.licenseNumber = _licenseController!.text;
    thisAppModel.driverData.address = _addressController!.text;
    thisAppModel.driverData.driverType = selectedDriverType;
    thisAppModel.driverData.vehicleType = selectedDriverType == 'with_vehicle' ? selectedVehicleType : null;
    thisAppModel.driverData.vehicleLicenseNumber = selectedDriverType == 'with_vehicle' ? _vehicleLicenseController!.text : null;

    if (selectedDriverType == 'without_vehicle') {
      if (thisAppModel.driverData.documents != null) {
        thisAppModel.driverData.documents!.removeWhere((doc) {
          if (doc is DriverDocument) {
            String name = (doc.documentName ?? "").toLowerCase();
            return name.contains("رخصة المركبة") || name.contains("رخصة مركبة") || name.contains("vehicle") || name.contains("car");
          }
          return false;
        });
      }
    }
  }

  void loadDriverDataToGui(ThisApplicationViewModel thisAppModel) {
    _firstNameController!.text = thisAppModel.driverData.firstName ?? "";
    _lastNameController!.text = thisAppModel.driverData.lastName ?? "";
    _phoneNumberController!.text = thisAppModel.driverData.phoneNumber ?? "";
    _addressController!.text = thisAppModel.driverData.address ?? "";
    _licenseController!.text = thisAppModel.driverData.licenseNumber ?? "";
    selectedDriverType = thisAppModel.driverData.driverType;
    selectedVehicleType = thisAppModel.driverData.vehicleType;
    _vehicleLicenseController!.text = thisAppModel.driverData.vehicleLicenseNumber ?? "";
    responseMessage = thisAppModel.driverData.responseMessage ?? "";
  }
}