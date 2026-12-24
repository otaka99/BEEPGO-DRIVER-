import 'dart:io';

import 'package:beepgo_driver/utils/stop_skip_helper.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

typedef SkipStopSubmitCallback = Future<Map<String, dynamic>> Function({
  required int plannedTripId,
  int? plannedTripDetailId,
  int? stopId,
  required String reasonCode,
  String? reasonText,
  required double lat,
  required double lng,
  required String photoPath,
});

typedef SkipStopSubmitWithRequestIdCallback = Future<Map<String, dynamic>> Function({
  required int plannedTripId,
  int? plannedTripDetailId,
  int? stopId,
  required String reasonCode,
  String? reasonText,
  required double lat,
  required double lng,
  required String photoPath,
  required String clientRequestId,
});

/// D-02R Modal Bottom Sheet allowing Driver to submit a Stop Skip Request
/// for Operations approval with canonical reason, live GPS coordinates,
/// and mandatory fresh camera-only photo evidence.
class SkipStopBottomSheet extends StatefulWidget {
  final int plannedTripId;
  final int? plannedTripDetailId;
  final int? stopId;
  final String stopName;
  final bool isLastStop;
  final double? initialLat;
  final double? initialLng;
  /// When true (e.g., resubmission after rejection), ignores any passed
  /// `initialLat`/`initialLng` and starts completely empty until fresh GPS
  /// and fresh camera photo are captured.
  final bool requireFreshEvidence;
  final Future<String?> Function()? onCaptureCameraPhoto;
  final Future<Position?> Function()? onRefreshGps;
  final SkipStopSubmitCallback? onSubmit;
  final SkipStopSubmitWithRequestIdCallback? onSubmitWithRequestId;

  const SkipStopBottomSheet({
    super.key,
    required this.plannedTripId,
    this.plannedTripDetailId,
    this.stopId,
    required this.stopName,
    required this.isLastStop,
    this.initialLat,
    this.initialLng,
    this.requireFreshEvidence = false,
    this.onCaptureCameraPhoto,
    this.onRefreshGps,
    this.onSubmit,
    this.onSubmitWithRequestId,
  }) : assert(
          onSubmit != null || onSubmitWithRequestId != null,
          'Either onSubmit or onSubmitWithRequestId must be provided',
        );

  static Future<Map<String, dynamic>?> show(
    BuildContext context, {
    required int plannedTripId,
    int? plannedTripDetailId,
    int? stopId,
    required String stopName,
    required bool isLastStop,
    double? initialLat,
    double? initialLng,
    bool requireFreshEvidence = false,
    Future<String?> Function()? onCaptureCameraPhoto,
    Future<Position?> Function()? onRefreshGps,
    SkipStopSubmitCallback? onSubmit,
    SkipStopSubmitWithRequestIdCallback? onSubmitWithRequestId,
  }) {
    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: SkipStopBottomSheet(
          plannedTripId: plannedTripId,
          plannedTripDetailId: plannedTripDetailId,
          stopId: stopId,
          stopName: stopName,
          isLastStop: isLastStop,
          initialLat: initialLat,
          initialLng: initialLng,
          requireFreshEvidence: requireFreshEvidence,
          onCaptureCameraPhoto: onCaptureCameraPhoto,
          onRefreshGps: onRefreshGps,
          onSubmit: onSubmit,
          onSubmitWithRequestId: onSubmitWithRequestId,
        ),
      ),
    );
  }

  @override
  State<SkipStopBottomSheet> createState() => _SkipStopBottomSheetState();
}

class _SkipStopBottomSheetState extends State<SkipStopBottomSheet> {
  final TextEditingController _otherController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  String? _selectedReasonCode;
  String? _photoPath;
  double? _lat;
  double? _lng;
  late String _clientRequestId;
  bool _isCapturingPhoto = false;
  bool _isRefreshingGps = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  String _generateClientRequestId() {
    final nowMicros = DateTime.now().microsecondsSinceEpoch;
    return 'skip-${widget.plannedTripId}-${widget.plannedTripDetailId ?? 0}-$nowMicros';
  }

  @override
  void initState() {
    super.initState();
    _clientRequestId = _generateClientRequestId();
    // On resubmission (requireFreshEvidence == true), start completely empty:
    // never reuse previous photo or previous location.
    if (!widget.requireFreshEvidence) {
      _lat = widget.initialLat;
      _lng = widget.initialLng;
    }
    _otherController.addListener(() {
      if (mounted) {
        setState(() {
          if (_errorMessage != null) _errorMessage = null;
        });
      }
    });
  }

  @override
  void dispose() {
    _otherController.dispose();
    super.dispose();
  }

  bool get _hasValidGps =>
      _lat != null &&
      _lng != null &&
      !_lat!.isNaN &&
      !_lng!.isNaN &&
      !(_lat == 0.0 && _lng == 0.0);

  StopSkipValidation get _validation => StopSkipValidation.validate(
        reasonCode: _selectedReasonCode,
        reasonText: _otherController.text,
        photoPath: _photoPath,
        lat: _lat,
        lng: _lng,
      );

  Future<void> _captureCameraPhoto() async {
    if (_isCapturingPhoto || _isSubmitting) return;
    setState(() {
      _isCapturingPhoto = true;
      _errorMessage = null;
    });
    try {
      String? capturedPath;
      if (widget.onCaptureCameraPhoto != null) {
        capturedPath = await widget.onCaptureCameraPhoto!();
      } else {
        // Strict D-02R rule: live camera capture ONLY (never gallery).
        final XFile? picked = await _picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 75,
          maxWidth: 1600,
        );
        capturedPath = picked?.path;
      }

      if (!mounted) return;
      if (capturedPath != null && capturedPath.trim().isNotEmpty) {
        setState(() {
          _photoPath = capturedPath!.trim();
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'تعذر فتح الكاميرا أو التقاط الصورة. يرجى السماح بصلاحية الكاميرا والمحاولة مرة أخرى.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isCapturingPhoto = false;
        });
      }
    }
  }

  Future<void> _refreshGps() async {
    if (_isRefreshingGps || _isSubmitting) return;
    setState(() {
      _isRefreshingGps = true;
      _errorMessage = null;
    });
    try {
      Position? pos;
      if (widget.onRefreshGps != null) {
        pos = await widget.onRefreshGps!();
      } else {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 8),
          ),
        );
      }

      if (!mounted) return;
      if (pos != null) {
        setState(() {
          _lat = pos!.latitude;
          _lng = pos.longitude;
        });
      } else {
        setState(() {
          _errorMessage = 'تعذر قراءة إحداثيات GPS الحالية. تأكد من تفعيل الموقع.';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'تعذر قراءة إحداثيات GPS الحالية. تأكد من تفعيل الموقع.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshingGps = false;
        });
      }
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final validation = _validation;
    if (!validation.isValid) {
      setState(() {
        _errorMessage = validation.errorMessage;
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final Map<String, dynamic> res;
      if (widget.onSubmitWithRequestId != null) {
        res = await widget.onSubmitWithRequestId!(
          plannedTripId: widget.plannedTripId,
          plannedTripDetailId: widget.plannedTripDetailId,
          stopId: widget.stopId,
          reasonCode: _selectedReasonCode!,
          reasonText: _selectedReasonCode == 'other' ? _otherController.text.trim() : null,
          lat: _lat!,
          lng: _lng!,
          photoPath: _photoPath!,
          clientRequestId: _clientRequestId,
        );
      } else {
        res = await widget.onSubmit!(
          plannedTripId: widget.plannedTripId,
          plannedTripDetailId: widget.plannedTripDetailId,
          stopId: widget.stopId,
          reasonCode: _selectedReasonCode!,
          reasonText: _selectedReasonCode == 'other' ? _otherController.text.trim() : null,
          lat: _lat!,
          lng: _lng!,
          photoPath: _photoPath!,
        );
      }

      if (!mounted) return;
      if (res['success'] == true) {
        Navigator.of(context).pop(res);
      } else {
        final code = res['code']?.toString();
        setState(() {
          _isSubmitting = false;
          if (code == 'SKIP_EVIDENCE_NOT_FRESH') {
            // Clear reused photo and rotate client_request_id so captain captures fresh evidence.
            _photoPath = null;
            _clientRequestId = _generateClientRequestId();
            _errorMessage = res['message']?.toString() ??
                'لا يمكن إعادة استخدام نفس الصورة السابقة. يرجى التقاط صورة جديدة للموقع.';
          } else {
            _errorMessage = res['message']?.toString() ?? 'تعذر إرسال طلب تخطي المحطة.';
          }
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'حدث خطأ أثناء إرسال الطلب. يرجى المحاولة مرة أخرى.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final validation = _validation;
    final currentPhotoPath = _photoPath;
    final photoFileName = currentPhotoPath?.split(RegExp(r'[/\\]')).last;
    final hasRealPhotoFile =
        currentPhotoPath != null && File(currentPhotoPath).existsSync();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF4E5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.alt_route,
                        color: Color(0xFFF5A114),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'إرسال طلب تخطي المحطة',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF082C69),
                            ),
                          ),
                          Text(
                            widget.stopName,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF5B6B82),
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                if (widget.isLastStop) ...[
                  const SizedBox(height: 12),
                  Container(
                    key: const ValueKey('skip_final_stop_warning'),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF4E5),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFF5A114)),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.warning_amber_rounded,
                            color: Color(0xFFF5A114), size: 20),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'تنبيه المحطة الأخيرة: عند موافقة فريق العمليات على تخطي المحطة الأخيرة، سيتم إيقاف المسار للمراجعة ولن يتم إنهاء أو إغلاق الرحلة مالياً تلقائياً.',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF082C69),
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                const Text(
                  '1. اختر سبب تعذر الوصول (إجباري)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF082C69),
                  ),
                ),
                const SizedBox(height: 8),
                ...kCanonicalStopSkipReasons.map((option) {
                  final selected = _selectedReasonCode == option.code;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      key: ValueKey('skip_reason_${option.code}'),
                      onTap: _isSubmitting
                          ? null
                          : () {
                              setState(() {
                                _selectedReasonCode = option.code;
                                _errorMessage = null;
                              });
                            },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xFFEEF1F6)
                              : const Color(0xFFF7F8FC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected
                                ? const Color(0xFF082C69)
                                : const Color(0xFFE2E8F0),
                            width: selected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              selected
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              color: selected
                                  ? const Color(0xFF082C69)
                                  : const Color(0xFF94A3B8),
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    option.titleAr,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF082C69),
                                    ),
                                  ),
                                  Text(
                                    option.subtitleAr,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: Color(0xFF5B6B82),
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
                }),
                if (_selectedReasonCode == 'other') ...[
                  const SizedBox(height: 4),
                  TextField(
                    key: const ValueKey('skip_reason_other_input'),
                    controller: _otherController,
                    maxLines: 2,
                    maxLength: 500,
                    enabled: !_isSubmitting,
                    decoration: InputDecoration(
                      labelText: 'توضيح السبب (إجباري)',
                      hintText: 'اكتب سبب تعذر الوصول بوضوح...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                const Text(
                  '2. توثيق الموقع بالصورة (كاميرا فقط)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF082C69),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F8FC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _photoPath != null
                          ? const Color(0xFF16A34A)
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_photoPath != null) ...[
                        if (hasRealPhotoFile)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              File(_photoPath!),
                              height: 130,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                            ),
                          ),
                        if (hasRealPhotoFile) const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.check_circle,
                                color: Color(0xFF16A34A), size: 18),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'تم التقاط الصورة: ${photoFileName ?? ''}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF16A34A),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],
                      OutlinedButton.icon(
                        key: const ValueKey('skip_capture_photo_btn'),
                        onPressed:
                            (_isCapturingPhoto || _isSubmitting) ? null : _captureCameraPhoto,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF082C69),
                          side: const BorderSide(color: Color(0xFF082C69), width: 1.5),
                          minimumSize: const Size(double.infinity, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: _isCapturingPhoto
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.photo_camera_outlined),
                        label: Text(
                          _photoPath == null
                              ? 'التقاط صورة جديدة بالكاميرا (إجباري)'
                              : 'إعادة التقاط الصورة بالكاميرا',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: _hasValidGps
                        ? const Color(0xFFE8F8F0)
                        : const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _hasValidGps
                          ? const Color(0xFFBBF7D0)
                          : const Color(0xFFFECACA),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _hasValidGps ? Icons.gps_fixed : Icons.gps_off,
                        color: _hasValidGps
                            ? const Color(0xFF16A34A)
                            : const Color(0xFFDC2626),
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _hasValidGps
                              ? 'إحداثيات GPS جاهزة (${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)})'
                              : 'يلزم تحديث موقع GPS الحالي قبل الإرسال',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _hasValidGps
                                ? const Color(0xFF16A34A)
                                : const Color(0xFFDC2626),
                          ),
                        ),
                      ),
                      TextButton(
                        key: const ValueKey('skip_refresh_gps_btn'),
                        onPressed:
                            (_isRefreshingGps || _isSubmitting) ? null : _refreshGps,
                        child: _isRefreshingGps
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('تحديث GPS'),
                      ),
                    ],
                  ),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    key: const ValueKey('skip_error_banner'),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFDC2626),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                ElevatedButton(
                  key: const ValueKey('skip_submit_btn'),
                  onPressed: (_isSubmitting || !validation.isValid) ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF5A114),
                    disabledBackgroundColor: const Color(0xFFE2E8F0),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size(double.infinity, 52),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'إرسال طلب تخطي المحطة',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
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
