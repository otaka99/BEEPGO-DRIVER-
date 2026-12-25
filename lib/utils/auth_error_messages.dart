import 'package:firebase_auth/firebase_auth.dart';
import '../connection/all_apis.dart';

/// Maps Firebase Auth error codes/messages to user-friendly Egyptian Arabic strings,
/// falling back to [ApiErrorMapper.toFriendlyMessage] for non-Firebase errors.
String authErrorToArabic(Object? error) {
  if (error == null) {
    return ApiErrorMapper.toFriendlyMessage(error);
  }

  String code = '';
  if (error is FirebaseAuthException) {
    code = error.code;
  } else {
    final raw = error.toString();
    final match = RegExp(r'\[firebase_auth/([^\]]+)\]').firstMatch(raw);
    if (match != null) {
      code = match.group(1) ?? '';
    } else {
      code = raw;
    }
  }

  final normalized = code.toLowerCase();
  if (normalized.contains('email-already-in-use')) {
    return 'البريد الإلكتروني ده مسجّل بالفعل. جرّب تسجيل الدخول أو استخدم إيميل تاني.';
  }
  if (normalized.contains('account_pending_deletion')) {
    return 'هذا الحساب قيد الحذف النهائي خلال 3 أيام ولا يمكن تسجيل الدخول إليه خلال هذه الفترة.';
  }
  if (normalized.contains('invalid-email')) {
    return 'البريد الإلكتروني غير صحيح.';
  }
  if (normalized.contains('weak-password')) {
    return 'كلمة المرور ضعيفة. استخدم 6 أحرف على الأقل.';
  }
  if (normalized.contains('user-not-found') ||
      normalized.contains('wrong-password') ||
      normalized.contains('invalid-credential')) {
    return 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
  }
  if (normalized.contains('too-many-requests')) {
    return 'محاولات كتير. استنى شوية وحاول تاني.';
  }
  if (normalized.contains('network-request-failed')) {
    return 'لا يوجد اتصال بالإنترنت. تحقق من الشبكة وحاول مرة أخرى.';
  }

  return ApiErrorMapper.toFriendlyMessage(error);
}
