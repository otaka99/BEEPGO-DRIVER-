import 'package:url_launcher/url_launcher.dart';

const Set<String> _allowedExternalSchemes = {'https', 'tel', 'mailto'};

bool isAllowedExternalUri(Uri? uri) {
  if (uri == null) return false;
  return _allowedExternalSchemes.contains(uri.scheme.toLowerCase());
}

Future<bool> launchSafeExternalUrl(String? rawUrl) async {
  if (rawUrl == null || rawUrl.trim().isEmpty) return false;
  final uri = Uri.tryParse(rawUrl.trim());
  if (!isAllowedExternalUri(uri)) return false;
  try {
    if (await canLaunchUrl(uri!)) {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  } catch (_) {}
  return false;
}
