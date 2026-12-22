import 'package:beepgo_driver/model/stop_skip_request.dart';
import 'package:flutter/material.dart';

/// Persistent D-02R banner shown while a stop skip request is pending Operations approval.
class PendingSkipBanner extends StatelessWidget {
  final PendingSkipRequestSummary request;
  final bool isWithdrawing;
  final VoidCallback? onWithdraw;

  const PendingSkipBanner({
    super.key,
    required this.request,
    this.isWithdrawing = false,
    this.onWithdraw,
  });

  @override
  Widget build(BuildContext context) {
    final stopName = request.stopName ?? '';
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        key: const ValueKey('pending_skip_request_banner'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF4E5),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF5A114), width: 1.3),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.hourglass_top_rounded,
              color: Color(0xFFF5A114),
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'بانتظار موافقة العمليات',
                    style: TextStyle(
                      color: Color(0xFF082C69),
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (stopName.isNotEmpty)
                    Text(
                      'طلب تخطي محطة: $stopName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF082C69),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              key: const ValueKey('pending_skip_withdraw_btn'),
              onPressed: isWithdrawing ? null : onWithdraw,
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFDC2626),
                backgroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: const BorderSide(color: Color(0xFFFECACA)),
                ),
              ),
              child: isWithdrawing
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text(
                      'سحب الطلب',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
