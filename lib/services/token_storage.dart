import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TokenStorage {
  static const String tokenKey = 'apiToken';
  static const String installedFlagKey = 'tokenStorageInstalled';

  final FlutterSecureStorage _secureStorage;

  TokenStorage({FlutterSecureStorage? secureStorage})
      : _secureStorage = secureStorage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(),
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock_this_device,
              ),
            );

  Future<String?> readToken() async {
    final prefs = await SharedPreferences.getInstance();

    if (prefs.getBool(installedFlagKey) != true) {
      try {
        await _secureStorage.delete(key: tokenKey);
      } catch (_) {}
      await prefs.setBool(installedFlagKey, true);
    }

    try {
      final secureToken = await _secureStorage.read(key: tokenKey);
      if (secureToken != null && secureToken.isNotEmpty) {
        return secureToken;
      }
    } catch (_) {
      // Continue to legacy SharedPreferences fallback.
    }

    final legacyToken = prefs.getString(tokenKey);
    if (legacyToken != null && legacyToken.isNotEmpty) {
      try {
        await _secureStorage.write(key: tokenKey, value: legacyToken);
        await prefs.remove(tokenKey);
      } catch (_) {
        // Keep the prefs copy if secure write fails.
      }
      return legacyToken;
    }

    return null;
  }

  Future<void> writeToken(String token) async {
    try {
      await _secureStorage.write(key: tokenKey, value: token);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(installedFlagKey, true);
      await prefs.remove(tokenKey);
    } catch (_) {
      // Swallow: token stays in memory for this session.
    }
  }

  Future<void> deleteToken() async {
    try {
      await _secureStorage.delete(key: tokenKey);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(tokenKey);
    } catch (_) {}
  }
}
