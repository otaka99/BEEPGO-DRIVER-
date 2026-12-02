class SupportAttachmentValidationResult {
  final bool isValid;
  final String? errorMessage;

  const SupportAttachmentValidationResult._({
    required this.isValid,
    this.errorMessage,
  });

  const SupportAttachmentValidationResult.valid()
      : this._(isValid: true, errorMessage: null);

  const SupportAttachmentValidationResult.invalid(String message)
      : this._(isValid: false, errorMessage: message);
}

class SupportAttachmentHelper {
  static const int maxAttachmentBytes = 10 * 1024 * 1024; // 10 MB
  static const Set<String> allowedImageExtensions = {
    'jpg',
    'jpeg',
    'png',
    'webp',
    'gif',
  };

  static String extractExtension(String pathOrName) {
    final trimmed = pathOrName.trim();
    if (trimmed.isEmpty) return '';
    final dotIdx = trimmed.lastIndexOf('.');
    if (dotIdx < 0 || dotIdx == trimmed.length - 1) return '';
    return trimmed.substring(dotIdx + 1).toLowerCase();
  }

  static SupportAttachmentValidationResult validateImage({
    required String filePath,
    required int sizeBytes,
  }) {
    if (filePath.trim().isEmpty) {
      return const SupportAttachmentValidationResult.invalid(
        'لم يتم تحديد ملف صورة صالح.',
      );
    }

    final ext = extractExtension(filePath);
    if (!allowedImageExtensions.contains(ext)) {
      return const SupportAttachmentValidationResult.invalid(
        'صيغة الملف غير مدعومة. يسمح برفع الصور فقط (JPG, PNG, WEBP, GIF).',
      );
    }

    if (sizeBytes <= 0) {
      return const SupportAttachmentValidationResult.invalid(
        'ملف الصورة فارغ أو غير صالح.',
      );
    }

    if (sizeBytes > maxAttachmentBytes) {
      return const SupportAttachmentValidationResult.invalid(
        'حجم الصورة يتجاوز الحد الأقصى المسموح به (10 ميجابايت).',
      );
    }

    return const SupportAttachmentValidationResult.valid();
  }

  static bool isImageAttachment({String? mimeType, String? fileName}) {
    final mime = (mimeType ?? '').trim().toLowerCase();
    if (mime.startsWith('image/')) {
      return true;
    }
    if (fileName != null && fileName.isNotEmpty) {
      return allowedImageExtensions.contains(extractExtension(fileName));
    }
    return false;
  }

  static String resolveAttachmentUrl({
    required String serverUrl,
    String? driverDownloadUrl,
    int? ticketId,
    int? attachmentId,
  }) {
    final raw = (driverDownloadUrl ?? '').trim();
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return raw;
    }

    final relativePath = raw.isNotEmpty
        ? (raw.startsWith('/') ? raw.substring(1) : raw)
        : (ticketId != null && attachmentId != null
            ? 'api/drivers/support-tickets/$ticketId/attachments/$attachmentId/download'
            : '');

    if (relativePath.isEmpty) return '';

    final normalizedBase =
        serverUrl.endsWith('/') ? serverUrl.substring(0, serverUrl.length - 1) : serverUrl;
    return '$normalizedBase/$relativePath';
  }
}
