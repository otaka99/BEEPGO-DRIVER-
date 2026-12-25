
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';

import 'app_theme.dart';

class Auth {
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;

  static const Duration _signInTimeout = Duration(seconds: 20);

  Future<String?> signIn(String email, String password) async {
    UserCredential userCredential = await _firebaseAuth
        .signInWithEmailAndPassword(
            email: AppTheme.cleanEmail(email), password: password)
        .timeout(
          _signInTimeout,
          onTimeout: () => throw TimeoutException(
            'انتهت مهلة تسجيل الدخول. تحقق من اتصال الإنترنت وحاول مرة أخرى.',
          ),
        );
    String? token = await userCredential.user?.getIdToken(false).timeout(
      _signInTimeout,
      onTimeout: () => throw TimeoutException(
        'انتهت مهلة تسجيل الدخول. تحقق من اتصال الإنترنت وحاول مرة أخرى.',
      ),
    );
    return token;
  }

  Future<String?> createUser(String? email, String? password) async {
    UserCredential userCredential = await _firebaseAuth
        .createUserWithEmailAndPassword(
            email: AppTheme.cleanEmail(email), password: password!);
    String? token = await userCredential.user?.getIdToken(true);
    return token;
  }

  Future<String?> currentUser() async {
    User? userCredential = _firebaseAuth.currentUser;
    return (userCredential != null)
        ? userCredential.uid
        : null;
  }

  Future<void> signOut() async {
    return _firebaseAuth.signOut();
  }

  Future<void> sendPasswordResetEmail(String email) {
    return _firebaseAuth.sendPasswordResetEmail(
        email: AppTheme.cleanEmail(email));
  }

}
