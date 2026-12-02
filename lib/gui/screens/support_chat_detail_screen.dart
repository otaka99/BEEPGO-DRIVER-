import 'dart:io';

import 'package:flutter/material.dart';
import 'package:ezbusdriver/gui/design/bg_design.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../../utils/app_theme.dart';
import '../../utils/support_attachment_helper.dart';
import '../../view_models/this_application_view_model.dart';
import '../../model/driver_support_ticket_item.dart';
import '../languages/l10n/app_localizations.dart';

typedef SupportImagePickerFn = Future<XFile?> Function(ImageSource source);
typedef SupportAttachmentImageBuilder = Widget Function(
  BuildContext context,
  SupportTicketAttachment attachment,
  String resolvedUrl,
  String? authToken,
);

class SupportChatDetailScreen extends StatefulWidget {
  final int ticketId;
  final String title;
  final String status;
  final SupportImagePickerFn? imagePickerOverride;
  final SupportAttachmentImageBuilder? attachmentImageBuilder;

  const SupportChatDetailScreen({
    super.key,
    required this.ticketId,
    required this.title,
    required this.status,
    this.imagePickerOverride,
    this.attachmentImageBuilder,
  });

  @override
  State<SupportChatDetailScreen> createState() => _SupportChatDetailScreenState();
}

class _SupportChatDetailScreenState extends State<SupportChatDetailScreen> {
  final _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();
  DriverSupportTicketItem? _ticket;
  bool _isLoading = true;
  bool _isSending = false;
  String? _error;
  String? _selectedImagePath;
  int? _selectedImageBytes;
  String? _sendError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadTicketDetails();
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadTicketDetails() async {
    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final ticket = await vm.getSupportTicketDetailsEndpoint(widget.ticketId);

    if (mounted) {
      setState(() {
        _ticket = ticket;
        _isLoading = false;
        if (ticket == null) {
          _error = "تعذر تحميل تفاصيل الشكوى";
        }
      });
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      Future.delayed(const Duration(milliseconds: 100), () {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  String _getTranslatedStatus(AppLocalizations? loc, String rawStatus) {
    switch (rawStatus.toLowerCase()) {
      case 'new':
      case 'open':
      case 'مفتوحة':
        return loc?.open ?? "جديدة";
      case 'waiting_driver':
        return "بانتظار السائق";
      case 'replied':
      case 'تم الرد':
        return "تم الرد";
      case 'resolved':
        return "تم الحل";
      case 'in_review':
      case 'under_review':
      case 'under review':
      case 'قيد المراجعة':
        return loc?.underReview ?? "قيد المراجعة";
      case 'closed':
      case 'مغلقة':
        return loc?.closed ?? "مغلقة";
      default:
        return rawStatus;
    }
  }

  Color _getStatusColor(String rawStatus) {
    switch (rawStatus.toLowerCase()) {
      case 'new':
      case 'open':
      case 'مفتوحة':
        return Colors.orange;
      case 'waiting_driver':
        return Colors.deepOrange;
      case 'replied':
      case 'resolved':
      case 'تم الرد':
        return Colors.green;
      case 'in_review':
      case 'under_review':
      case 'under review':
      case 'قيد المراجعة':
        return Colors.blue;
      case 'closed':
      case 'مغلقة':
        return Colors.grey;
      default:
        return Colors.orange;
    }
  }

  void _showToast(String msg) {
    try {
      Fluttertoast.showToast(
        msg: msg,
        toastLength: Toast.LENGTH_LONG,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: AppTheme.beepgoDarkNavy,
        textColor: Colors.white,
      ).then((_) {}, onError: (_) {});
    } catch (_) {}
  }

  Future<void> _showAttachmentSourcePicker() async {
    if (_isSending) return;
    final currentStatus = (_ticket?.status ?? widget.status).toLowerCase();
    if (currentStatus == 'closed') {
      _showToast("تم إغلاق الشكوى من قبل الإدارة");
      return;
    }

    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18.r)),
      ),
      builder: (ctx) => SafeArea(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 16.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "إرفاق صورة",
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.beepgoDarkNavy,
                    fontFamily: 'Cairo',
                  ),
                ),
                SizedBox(height: 8.h),
                ListTile(
                  key: const Key('support_pick_camera'),
                  leading: const Icon(Icons.camera_alt_outlined, color: AppTheme.primary),
                  title: Text("التقاط بالكاميرا", style: TextStyle(fontFamily: 'Cairo', fontSize: 14.sp)),
                  onTap: () => Navigator.pop(ctx, ImageSource.camera),
                ),
                ListTile(
                  key: const Key('support_pick_gallery'),
                  leading: const Icon(Icons.photo_library_outlined, color: AppTheme.primary),
                  title: Text("اختيار من المعرض", style: TextStyle(fontFamily: 'Cairo', fontSize: 14.sp)),
                  onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (source == null || !mounted) return;
    await _pickImageFromSource(source);
  }

  Future<void> _pickImageFromSource(ImageSource source) async {
    try {
      final XFile? picked = widget.imagePickerOverride != null
          ? await widget.imagePickerOverride!(source)
          : await _imagePicker.pickImage(
              source: source,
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
        setState(() {
          _sendError = msg;
        });
        _showToast(msg);
        return;
      }

      setState(() {
        _selectedImagePath = picked.path;
        _selectedImageBytes = bytes;
        _sendError = null;
      });
    } catch (e) {
      if (!mounted) return;
      const errMsg = "تعذر اختيار الصورة، حاول مرة أخرى";
      setState(() {
        _sendError = errMsg;
      });
      _showToast(errMsg);
    }
  }

  void _clearSelectedImage() {
    if (_isSending) return;
    setState(() {
      _selectedImagePath = null;
      _selectedImageBytes = null;
      _sendError = null;
    });
  }

  void _handleSend(AppLocalizations? loc) async {
    final text = _messageController.text.trim();
    final imagePath = _selectedImagePath;
    if ((text.isEmpty && imagePath == null) || _isSending) return;

    final currentStatus = (_ticket?.status ?? widget.status).toLowerCase();
    if (currentStatus == 'closed') {
      _showToast("تم إغلاق الشكوى من قبل الإدارة");
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSending = true;
      _sendError = null;
    });

    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    String? latestError;
    bool closedByServer = false;
    bool success = await vm.replyToSupportTicketEndpoint(
      widget.ticketId,
      text,
      imagePath: imagePath,
      onError: (errorMsg, isClosed) {
        latestError = errorMsg;
        closedByServer = isClosed;
        _showToast(errorMsg);

        if (isClosed) {
          _loadTicketDetails();
        }
      },
    );

    if (!mounted) return;
    setState(() {
      _isSending = false;
      if (!success && !closedByServer) {
        _sendError = latestError ?? "تعذر إرسال الرسالة، حاول مرة أخرى";
      }
    });

    if (success) {
      _messageController.clear();
      setState(() {
        _selectedImagePath = null;
        _selectedImageBytes = null;
        _sendError = null;
      });
      await _loadTicketDetails();
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final currentStatus = (_ticket?.status ?? widget.status).toLowerCase();
    final isClosed = currentStatus == 'closed';
    final statusColor = _getStatusColor(currentStatus);

    final displayTitle = (_ticket?.title != null && _ticket!.title!.isNotEmpty)
        ? _ticket!.title!
        : (widget.title.isNotEmpty ? widget.title : "تفاصيل المحادثة");
    final displayCode = _ticket?.displayCode ?? 'DRV-${widget.ticketId.toString().padLeft(6, '0')}';

    return Scaffold(
      backgroundColor: BgColors.bg,
      appBar: AppBar(
        backgroundColor: BgColors.card,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leadingWidth: 56,
        leading: const Padding(
          padding: EdgeInsetsDirectional.only(start: 12),
          child: Center(child: BgBackButton()),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: BgColors.border),
        ),
        title: Column(
          children: [
            Text(
              "$displayTitle ($displayCode)",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: BgColors.navy,
                fontSize: 14.sp,
                fontWeight: FontWeight.bold,
                fontFamily: BgText.fontFamily,
              ),
            ),
            SizedBox(height: 2.h),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6.r),
              ),
              child: Text(
                _getTranslatedStatus(loc, currentStatus),
                style: TextStyle(
                  color: statusColor,
                  fontSize: 11.sp,
                  fontWeight: FontWeight.bold,
                  fontFamily: BgText.fontFamily,
                ),
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Messages list or Loading/Error state
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: AppTheme.beepgoAccentYellow))
                  : _error != null
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _error!,
                                style: TextStyle(color: Colors.redAccent, fontSize: 14.sp, fontFamily: 'Cairo'),
                              ),
                              SizedBox(height: 12.h),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.beepgoDarkNavy),
                                onPressed: _loadTicketDetails,
                                child: const Text("إعادة المحاولة", style: TextStyle(color: Colors.white)),
                              ),
                            ],
                          ),
                        )
                      : _buildConversationList(),
            ),

            // Closed banner OR Message Input Bar
            if (isClosed)
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1F2),
                  border: Border(top: BorderSide(color: Colors.redAccent.withOpacity(0.2))),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.lock_outline, color: Colors.redAccent, size: 20),
                    SizedBox(width: 8.w),
                    Text(
                      "تم إغلاق الشكوى من قبل الإدارة",
                      style: TextStyle(
                        color: Colors.redAccent,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
              )
            else
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 6,
                      offset: const Offset(0, -2),
                    )
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_sendError != null)
                      Container(
                        key: const Key('support_send_error_banner'),
                        margin: EdgeInsets.only(bottom: 8.h),
                        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1F2),
                          borderRadius: BorderRadius.circular(8.r),
                          border: Border.all(color: Colors.redAccent.withOpacity(0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline, color: Colors.redAccent, size: 18),
                            SizedBox(width: 6.w),
                            Expanded(
                              child: Text(
                                _sendError!,
                                textDirection: TextDirection.rtl,
                                style: TextStyle(
                                  color: Colors.redAccent,
                                  fontSize: 11.sp,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ),
                            if (_selectedImagePath != null || _messageController.text.trim().isNotEmpty)
                              TextButton(
                                key: const Key('support_retry_send_button'),
                                onPressed: _isSending ? null : () => _handleSend(loc),
                                child: Text(
                                  "إعادة المحاولة",
                                  style: TextStyle(
                                    color: AppTheme.beepgoDarkNavy,
                                    fontSize: 11.sp,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (_selectedImagePath != null)
                      Container(
                        key: const Key('support_selected_image_preview'),
                        margin: EdgeInsets.only(bottom: 8.h),
                        padding: EdgeInsets.all(8.w),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10.r),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8.r),
                              child: _buildLocalPreviewThumbnail(_selectedImagePath!),
                            ),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _selectedImagePath!.split(RegExp(r'[\\/]')).last,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppTheme.beepgoDarkNavy,
                                      fontSize: 12.sp,
                                      fontWeight: FontWeight.w600,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                  if (_selectedImageBytes != null)
                                    Text(
                                      "${(_selectedImageBytes! / 1024).toStringAsFixed(0)} KB",
                                      style: TextStyle(
                                        color: AppTheme.normalGrey,
                                        fontSize: 10.sp,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            IconButton(
                              key: const Key('support_remove_image_button'),
                              tooltip: "إزالة الصورة",
                              icon: const Icon(Icons.close, size: 18, color: Colors.redAccent),
                              onPressed: _isSending ? null : _clearSelectedImage,
                            ),
                          ],
                        ),
                      ),
                    Row(
                      children: [
                        IconButton(
                          key: const Key('support_attach_image_button'),
                          tooltip: "إرفاق صورة",
                          icon: Icon(
                            Icons.add_photo_alternate_outlined,
                            color: _isSending ? AppTheme.normalGrey : AppTheme.beepgoDarkNavy,
                          ),
                          onPressed: _isSending ? null : _showAttachmentSourcePicker,
                        ),
                        Expanded(
                          child: TextField(
                            key: const Key('support_message_input'),
                            controller: _messageController,
                            textAlign: TextAlign.right,
                            textDirection: TextDirection.rtl,
                            maxLines: null,
                            decoration: InputDecoration(
                              hintText: loc?.typeYourMessage ?? "اكتب رسالتك...",
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                            ),
                          ),
                        ),
                        _isSending
                            ? SizedBox(
                                key: const Key('support_sending_indicator'),
                                width: 24.w,
                                height: 24.h,
                                child: const CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primary),
                              )
                            : IconButton(
                                key: const Key('support_send_button'),
                                icon: const Icon(Icons.send, color: AppTheme.primary),
                                onPressed: () => _handleSend(loc),
                              ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildConversationList() {
    final messages = _ticket?.messages ?? [];
    if (messages.isEmpty) {
      return Center(
        child: Text(
          "لا توجد رسائل حالياً",
          style: TextStyle(color: AppTheme.normalGrey, fontSize: 14.sp, fontFamily: 'Cairo'),
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final msg = messages[index];
        return _buildMessageBubble(msg);
      },
    );
  }

  Widget _buildMessageBubble(SupportTicketMessage msg) {
    final isDriver = msg.isDriver;

    String dateStr = '';
    if (msg.createdAt != null && msg.createdAt!.isNotEmpty) {
      try {
        DateTime dt = DateTime.parse(msg.createdAt!);
        dateStr = DateFormat('yyyy-MM-dd HH:mm').format(dt);
      } catch (_) {
        dateStr = msg.createdAt!;
      }
    }

    return Align(
      alignment: isDriver ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(bottom: 12.h),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: isDriver ? AppTheme.beepgoDarkNavy : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(14.r),
            topRight: Radius.circular(14.r),
            bottomLeft: isDriver ? Radius.circular(14.r) : Radius.circular(2.r),
            bottomRight: isDriver ? Radius.circular(2.r) : Radius.circular(14.r),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 4,
              offset: const Offset(0, 2),
            )
          ],
          border: isDriver ? null : Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: isDriver ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isDriver) ...[
                  const Icon(Icons.admin_panel_settings, size: 14, color: AppTheme.primary),
                  SizedBox(width: 4.w),
                  Text(
                    "الدعم الفني",
                    style: TextStyle(
                      color: AppTheme.primary,
                      fontSize: 10.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ] else ...[
                  Text(
                    "أنت",
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.7),
                      fontSize: 10.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ],
              ],
            ),
            SizedBox(height: 4.h),
            if (msg.message.trim().isNotEmpty &&
                !(msg.attachments.isNotEmpty && msg.message.trim() == 'مرفق من السائق')) ...[
              Text(
                msg.message,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: isDriver ? Colors.white : AppTheme.beepgoDarkNavy,
                  fontSize: 13.sp,
                  height: 1.4,
                  fontFamily: 'Cairo',
                ),
              ),
            ],
            if (msg.attachments.isNotEmpty) ...[
              SizedBox(height: 6.h),
              ...msg.attachments.where((a) => a.isImage).map(
                    (att) => _buildAttachmentThumbnail(att, isDriver),
                  ),
            ],
            if (dateStr.isNotEmpty) ...[
              SizedBox(height: 6.h),
              Text(
                dateStr,
                style: TextStyle(
                  color: isDriver ? Colors.white.withOpacity(0.6) : AppTheme.normalGrey,
                  fontSize: 9.sp,
                  fontFamily: 'Cairo',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLocalPreviewThumbnail(String path) {
    final file = File(path);
    if (!file.existsSync()) {
      return Container(
        width: 52.w,
        height: 52.w,
        color: Colors.grey.shade300,
        child: const Icon(Icons.image_outlined, color: AppTheme.beepgoDarkNavy),
      );
    }
    return Image.file(
      file,
      width: 52.w,
      height: 52.w,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        width: 52.w,
        height: 52.w,
        color: Colors.grey.shade300,
        child: const Icon(Icons.image_outlined, color: AppTheme.beepgoDarkNavy),
      ),
    );
  }

  Widget _buildAttachmentThumbnail(SupportTicketAttachment att, bool isDriver) {
    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    final authToken = vm.apiToken;
    final resolvedUrl = att.resolveUrl();

    Widget buildImageContent({BoxFit fit = BoxFit.cover}) {
      if (widget.attachmentImageBuilder != null) {
        return widget.attachmentImageBuilder!(context, att, resolvedUrl, authToken);
      }
      if (resolvedUrl.isEmpty) {
        return _buildImageErrorPlaceholder(isDriver);
      }
      return Image.network(
        resolvedUrl,
        fit: fit,
        headers: (authToken != null && authToken.isNotEmpty)
            ? {'Authorization': 'Bearer $authToken'}
            : null,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            width: 190.w,
            height: 140.h,
            alignment: Alignment.center,
            color: isDriver ? Colors.white10 : const Color(0xFFF1F5F9),
            child: const CircularProgressIndicator(strokeWidth: 2),
          );
        },
        errorBuilder: (_, __, ___) => _buildImageErrorPlaceholder(isDriver),
      );
    }

    return Padding(
      padding: EdgeInsets.only(top: 4.h),
      child: GestureDetector(
        key: Key('support_attachment_thumb_${att.id}'),
        onTap: () => _openAttachmentFullPreview(att, resolvedUrl, authToken),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10.r),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 210.w,
              maxHeight: 170.h,
              minWidth: 120.w,
              minHeight: 80.h,
            ),
            child: buildImageContent(),
          ),
        ),
      ),
    );
  }

  Widget _buildImageErrorPlaceholder(bool isDriver) {
    return Container(
      width: 180.w,
      height: 110.h,
      color: isDriver ? Colors.white12 : const Color(0xFFF1F5F9),
      alignment: Alignment.center,
      padding: EdgeInsets.all(8.w),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.broken_image_outlined,
            color: isDriver ? Colors.white70 : AppTheme.normalGrey,
            size: 28,
          ),
          SizedBox(height: 4.h),
          Text(
            "تعذر تحميل الصورة",
            style: TextStyle(
              color: isDriver ? Colors.white70 : AppTheme.normalGrey,
              fontSize: 11.sp,
              fontFamily: 'Cairo',
            ),
          ),
        ],
      ),
    );
  }

  void _openAttachmentFullPreview(
    SupportTicketAttachment att,
    String resolvedUrl,
    String? authToken,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.all(12.w),
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4.0,
                child: widget.attachmentImageBuilder != null
                    ? widget.attachmentImageBuilder!(ctx, att, resolvedUrl, authToken)
                    : Image.network(
                        resolvedUrl,
                        fit: BoxFit.contain,
                        headers: (authToken != null && authToken.isNotEmpty)
                            ? {'Authorization': 'Bearer $authToken'}
                            : null,
                        errorBuilder: (_, __, ___) => _buildImageErrorPlaceholder(true),
                      ),
              ),
            ),
            Positioned(
              top: 8.h,
              right: 8.w,
              child: IconButton(
                key: const Key('support_preview_close_button'),
                icon: const Icon(Icons.close, color: Colors.white, size: 28),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

