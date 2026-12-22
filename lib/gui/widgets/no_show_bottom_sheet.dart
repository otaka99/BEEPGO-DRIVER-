import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_driver/utils/app_theme.dart';
import 'package:beepgo_driver/utils/station_workflow_helper.dart';
import '../languages/l10n/app_localizations.dart';

class NoShowBottomSheet extends StatefulWidget {
  final String passengerName;
  final DateTime? noShowAvailableAt;
  final DateTime Function()? nowProvider;

  const NoShowBottomSheet({
    super.key,
    required this.passengerName,
    this.noShowAvailableAt,
    this.nowProvider,
  });

  static Future<Map<String, String>?> show(
    BuildContext context, {
    required String passengerName,
    DateTime? noShowAvailableAt,
    DateTime Function()? nowProvider,
  }) {
    return showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => NoShowBottomSheet(
        passengerName: passengerName,
        noShowAvailableAt: noShowAvailableAt,
        nowProvider: nowProvider,
      ),
    );
  }

  @override
  State<NoShowBottomSheet> createState() => _NoShowBottomSheetState();
}

class _NoShowBottomSheetState extends State<NoShowBottomSheet> {
  String _selectedCode = 'customer_not_present';
  final TextEditingController _reasonTextController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  Timer? _countdownTimer;

  DateTime get _now => (widget.nowProvider ?? DateTime.now)();

  int get _secondsUntilCustomerNotPresent {
    final availableAt = widget.noShowAvailableAt;
    if (availableAt == null) return 0;
    final diff = availableAt.difference(_now).inSeconds;
    return diff > 0 ? diff : 0;
  }

  bool get _isCustomerNotPresentLocked => _secondsUntilCustomerNotPresent > 0;

  @override
  void initState() {
    super.initState();
    if (_isCustomerNotPresentLocked) {
      _selectedCode = '';
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        if (!_isCustomerNotPresentLocked) {
          timer.cancel();
        }
        setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _reasonTextController.dispose();
    super.dispose();
  }

  bool get _isSubmitValid {
    if (_selectedCode.isEmpty) return false;
    if (_selectedCode == 'customer_not_present' && _isCustomerNotPresentLocked) {
      return false;
    }
    if (_selectedCode == 'other') {
      return _reasonTextController.text.trim().isNotEmpty;
    }
    return true;
  }

  String _formatCountdown(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  IconData _iconForReason(String code) {
    switch (code) {
      case 'customer_not_present':
        return Icons.person_off_outlined;
      case 'animal':
        return Icons.pets_outlined;
      case 'excess_baggage':
        return Icons.luggage_outlined;
      case 'extra_passenger':
        return Icons.group_add_outlined;
      case 'payment_refused':
        return Icons.money_off_outlined;
      case 'other':
      default:
        return Icons.edit_note_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final int lockedSeconds = _secondsUntilCustomerNotPresent;
    final bool isNotPresentLocked = lockedSeconds > 0;

    return Container(
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 20.h),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40.w,
                      height: 4.h,
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(2.r),
                      ),
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    l10n?.noShow ?? (isArabic ? 'لم يصعد / رفض الركوب' : 'No-Show / Reject'),
                    style: TextStyle(
                      color: AppTheme.beepgoDarkNavy,
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    widget.passengerName,
                    style: TextStyle(
                      color: AppTheme.normalGrey,
                      fontSize: 14.sp,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  SizedBox(height: 16.h),
                  ...kCanonicalNoShowReasons.map((option) {
                    final label = isArabic
                        ? option.labelAr
                        : (option.code == 'customer_not_present'
                            ? (l10n?.customerNotPresent ?? option.labelEn)
                            : (option.code == 'other'
                                ? (l10n?.otherReason ?? option.labelEn)
                                : option.labelEn));
                    final bool disabled =
                        option.code == 'customer_not_present' && isNotPresentLocked;
                    final String? subtitle = disabled
                        ? (isArabic
                            ? 'متاح بعد انتهاء مهلة الانتظار (${_formatCountdown(lockedSeconds)})'
                            : 'Available after wait window (${_formatCountdown(lockedSeconds)})')
                        : null;
                    return Padding(
                      padding: EdgeInsets.only(bottom: 10.h),
                      child: _buildReasonOption(
                        code: option.code,
                        label: label,
                        icon: _iconForReason(option.code),
                        disabled: disabled,
                        subtitle: subtitle,
                      ),
                    );
                  }),
                  if (_selectedCode == 'other') ...[
                    SizedBox(height: 6.h),
                    TextFormField(
                      key: const ValueKey('no_show_other_input'),
                      controller: _reasonTextController,
                      onChanged: (_) => setState(() {}),
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: l10n?.enterReason ?? (isArabic ? 'اكتب السبب...' : 'Enter reason...'),
                        hintStyle: TextStyle(
                          color: AppTheme.normalGrey.withValues(alpha: 0.6),
                          fontSize: 13.sp,
                          fontFamily: 'Cairo',
                        ),
                        fillColor: const Color(0xFFF8FAFC),
                        filled: true,
                        contentPadding: EdgeInsets.all(12.w),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: const BorderSide(color: AppTheme.beepgoDarkNavy, width: 1.5),
                        ),
                      ),
                    ),
                  ],
                  SizedBox(height: 20.h),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      key: const ValueKey('no_show_confirm_btn'),
                      onPressed: _isSubmitValid
                          ? () {
                              Navigator.pop(context, {
                                'reason_code': _selectedCode,
                                'reason_text': _reasonTextController.text.trim(),
                              });
                            }
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFDC2626),
                        disabledBackgroundColor: const Color(0xFFDC2626).withValues(alpha: 0.4),
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                      ),
                      child: Text(
                        l10n?.noShow ?? (isArabic ? 'تأكيد عدم الصعود' : 'Confirm No-Show'),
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
          ),
        ),
      ),
    );
  }

  Widget _buildReasonOption({
    required String code,
    required String label,
    required IconData icon,
    bool disabled = false,
    String? subtitle,
  }) {
    final bool isSelected = !disabled && _selectedCode == code;

    return InkWell(
      key: ValueKey('no_show_option_$code'),
      onTap: disabled
          ? null
          : () {
              setState(() {
                _selectedCode = code;
              });
            },
      borderRadius: BorderRadius.circular(12.r),
      child: Opacity(
        opacity: disabled ? 0.55 : 1.0,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
          decoration: BoxDecoration(
            color: disabled
                ? const Color(0xFFF1F5F9)
                : (isSelected ? const Color(0xFFEEF1F6) : Colors.white),
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(
              color: isSelected ? const Color(0xFF082C69) : const Color(0xFFE2E8F0),
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: isSelected ? const Color(0xFF082C69) : AppTheme.normalGrey,
                size: 22.sp,
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: isSelected ? const Color(0xFF082C69) : AppTheme.beepgoDarkNavy,
                        fontSize: 14.sp,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    if (subtitle != null) ...[
                      SizedBox(height: 2.h),
                      Text(
                        subtitle,
                        key: ValueKey('no_show_countdown_$code'),
                        style: TextStyle(
                          color: const Color(0xFF5B6B82),
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Radio<String>(
                value: code,
                groupValue: _selectedCode,
                activeColor: const Color(0xFF082C69),
                onChanged: disabled
                    ? null
                    : (val) {
                        if (val != null) {
                          setState(() {
                            _selectedCode = val;
                          });
                        }
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
