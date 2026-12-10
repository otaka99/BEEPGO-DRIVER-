import 'package:ezbusdriver/services/token_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ThrowingSecureStorage extends FlutterSecureStorage {
  const _ThrowingSecureStorage();

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw Exception('Keystore decryption error');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TokenStorage', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
    });

    test('migrates legacy apiToken from SharedPreferences to secure storage',
        () async {
      SharedPreferences.setMockInitialValues({'apiToken': 'legacy-tok-123'});
      final storage = TokenStorage();

      final token = await storage.readToken();

      expect(token, equals('legacy-tok-123'));

      // Verify legacy copy was removed from SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(TokenStorage.tokenKey), isNull);

      // Verify token is now persisted in secure storage
      final secondRead = await storage.readToken();
      expect(secondRead, equals('legacy-tok-123'));
    });

    test('reads normally from secure storage without touching SharedPreferences',
        () async {
      FlutterSecureStorage.setMockInitialValues({'apiToken': 'secure-tok-456'});
      SharedPreferences.setMockInitialValues({'apiToken': 'stale-legacy'});
      final storage = TokenStorage();

      final token = await storage.readToken();

      expect(token, equals('secure-tok-456'));
    });

    test('writeToken stores in secure storage and removes prefs copy',
        () async {
      SharedPreferences.setMockInitialValues({'apiToken': 'old-prefs-tok'});
      final storage = TokenStorage();

      await storage.writeToken('new-secure-tok');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(TokenStorage.tokenKey), isNull);
      expect(await storage.readToken(), equals('new-secure-tok'));
    });

    test('deleteToken clears both secure storage and SharedPreferences',
        () async {
      FlutterSecureStorage.setMockInitialValues({'apiToken': 'secure-tok'});
      SharedPreferences.setMockInitialValues({'apiToken': 'legacy-tok'});
      final storage = TokenStorage();

      await storage.deleteToken();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(TokenStorage.tokenKey), isNull);
      expect(await storage.readToken(), isNull);
    });

    test('returns null on secure storage read exception', () async {
      final storage = TokenStorage(secureStorage: const _ThrowingSecureStorage());

      final token = await storage.readToken();

      expect(token, isNull);
    });
  });
}
