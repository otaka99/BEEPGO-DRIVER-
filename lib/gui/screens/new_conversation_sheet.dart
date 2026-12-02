import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../utils/app_theme.dart';
import '../design/bg_design.dart';
import '../languages/l10n/app_localizations.dart';

class NewConversationSheet extends StatefulWidget {
  const NewConversationSheet({super.key});

  @override
  State<NewConversationSheet> createState() => _NewConversationSheetState();
}

class _NewConversationSheetState extends State<NewConversationSheet> {
  final _formKey = GlobalKey<FormState>();
  String? _selectedCategory;
  final _subjectController = TextEditingController();
  final _detailsController = TextEditingController();

  @override
  void dispose() {
    _subjectController.dispose();
    _detailsController.dispose();
    super.dispose();
  }

  void _handleSubmit(AppLocalizations? loc) {
    if (_formKey.currentState!.validate()) {
      FocusScope.of(context).unfocus();
      Fluttertoast.showToast(
        msg: loc?.sendingMessagesWillBeEnabledLater ?? "سيتم تفعيل إرسال المحادثات بعد ربط خدمة الدعم.",
        toastLength: Toast.LENGTH_LONG,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: AppTheme.beepgoDarkNavy,
        textColor: Colors.white,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    final categories = [
      {"key": "trip", "label": loc?.tripIssue ?? "مشكلة في رحلة"},
      {"key": "account", "label": loc?.accountIssue ?? "مشكلة في الحساب"},
      {"key": "vehicle", "label": loc?.vehicleIssue ?? "مشكلة في المركبة"},
      {"key": "documents", "label": loc?.documentsIssue ?? "مشكلة في المستندات"},
      {"key": "technical", "label": loc?.technicalIssue ?? "مشكلة تقنية"},
      {"key": "other", "label": loc?.otherIssue ?? "أخرى"},
    ];

    return Padding(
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
              // Sheet Header
              Text(
                loc?.startNewConversation ?? "بدء محادثة جديدة",
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.beepgoDarkNavy,
                  fontFamily: 'Cairo',
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 16.h),

              // Category Selector
              DropdownButtonFormField<String>(
                value: _selectedCategory,
                decoration: InputDecoration(
                  labelText: loc?.issueType ?? "نوع المشكلة",
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                ),
                items: categories.map((c) {
                  return DropdownMenuItem<String>(
                    value: c["key"],
                    child: Text(c["label"]!),
                  );
                }).toList(),
                onChanged: (val) => setState(() => _selectedCategory = val),
                validator: (val) => val == null || val.isEmpty ? (loc?.selectIssueType ?? "يرجى اختيار نوع المشكلة") : null,
              ),
              SizedBox(height: 12.h),

              // Subject Field
              TextFormField(
                controller: _subjectController,
                decoration: InputDecoration(
                  labelText: loc?.subjectLabel ?? "عنوان المشكلة",
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                ),
                validator: (val) => val == null || val.trim().isEmpty ? (loc?.fieldRequired ?? "هذا الحقل مطلوب") : null,
              ),
              SizedBox(height: 12.h),

              // Details Field
              TextFormField(
                controller: _detailsController,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: loc?.detailsLabel ?? "تفاصيل المشكلة",
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                ),
                validator: (val) => val == null || val.trim().isEmpty ? (loc?.fieldRequired ?? "هذا الحقل مطلوب") : null,
              ),
              SizedBox(height: 20.h),

              // Submit Button
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: BgColors.navy,
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                ),
                onPressed: () => _handleSubmit(loc),
                child: Text(
                  loc?.send ?? "إرسال",
                  style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
              SizedBox(height: 20.h),
            ],
          ),
        ),
      ),
    );
  }
}
