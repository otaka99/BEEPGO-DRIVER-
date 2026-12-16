import 'package:beepgo_driver/services/token_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSecureStorage extends FlutterSecureStorage {
  final Map<String, String> store;
  bool throwOnRead;
  bool throwOnWrite;
  bool throwOnDelete;

  _FakeSecureStorage({
    Map<String, String>? initialValues,
    this.throwOnRead = false,
    this.throwOnWrite = false,
    this.throwOnDelete = false,
  }) : store = Map<String, String>.from(initialValues ?? {});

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
    if (throwOnRead) throw Exception('Keystore read error');
    return store[key];
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (throwOnWrite) throw Exception('Keystore write error');
    if (value == null) {
      store.remove(key);
    } else {
      store[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (throwOnDelete) throw Exception('Keystore delete error');
    store.remove(key);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TokenStorage', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('first-run guard deletes pre-existing secure token when flag is absent and sets flag',
        () async {
      final fake = _FakeSecureStorage(initialValues: {'apiToken': 'stale-keychain-tok'});
      final storage = TokenStorage(secureStorage: fake);

      final token = await storage.readToken();

      expect(token, isNull);
      expect(fake.store.containsKey(TokenStorage.tokenKey), isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(TokenStorage.installedFlagKey), isTrue);
    });

    test('upgrade path: flag absent + token only in prefs returns token and migrates it',
        () async {
      SharedPreferences.setMockInitialValues({'apiToken': 'legacy-upgrade-tok'});
      final fake = _FakeSecureStorage();
      final storage = TokenStorage(secureStorage: fake);

      final token = await storage.readToken();

      expect(token, equals('legacy-upgrade-tok'));
      expect(fake.store[TokenStorage.tokenKey], equals('legacy-upgrade-tok'));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(TokenStorage.tokenKey), isNull);
      expect(prefs.getBool(TokenStorage.installedFlagKey), isTrue);
    });

    test('reads normally from secure storage when flag is set', () async {
      SharedPreferences.setMockInitialValues({
        TokenStorage.installedFlagKey: true,
        'apiToken': 'stale-legacy',
      });
      final fake = _FakeSecureStorage(initialValues: {'apiToken': 'secure-tok-456'});
      final storage = TokenStorage(secureStorage: fake);

      final token = await storage.readToken();

      expect(token, equals('secure-tok-456'));
    });

    test('read throws -> falls back to prefs token and migrates it', () async {
      SharedPreferences.setMockInitialValues({
        TokenStorage.installedFlagKey: true,
        'apiToken': 'fallback-prefs-tok',
      });
      final fake = _FakeSecureStorage(throwOnRead: true);
      final storage = TokenStorage(secureStorage: fake);

      final token = await storage.readToken();

      expect(token, equals('fallback-prefs-tok'));
      expect(fake.store[TokenStorage.tokenKey], equals('fallback-prefs-tok'));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(TokenStorage.tokenKey), isNull);
    });

    test('migration write throws -> returns legacy token and keeps prefs copy',
        () async {
      SharedPreferences.setMockInitialValues({
        TokenStorage.installedFlagKey: true,
        'apiToken': 'legacy-keep-me',
      });
      final fake = _FakeSecureStorage(throwOnWrite: true);
      final storage = TokenStorage(secureStorage: fake);

      final token = await storage.readToken();

      expect(token, equals('legacy-keep-me'));
      expect(fake.store.containsKey(TokenStorage.tokenKey), isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(TokenStorage.tokenKey), equals('legacy-keep-me'));
    });

    test('fresh install (flag absent) -> writeToken(\'t\') -> readToken() returns \'t\'',
        () async {
      final fake = _FakeSecureStorage();
      final storage = TokenStorage(secureStorage: fake);

      await storage.writeToken('t');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(TokenStorage.installedFlagKey), isTrue);
      expect(await storage.readToken(), equals('t'));
    });

    test('writeToken stores in secure storage and removes prefs copy', () async {
      SharedPreferences.setMockInitialValues({'apiToken': 'old-prefs-tok'});
      final fake = _FakeSecureStorage();
      final storage = TokenStorage(secureStorage: fake);

      await storage.writeToken('new-secure-tok');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(TokenStorage.tokenKey), isNull);
      expect(prefs.getBool(TokenStorage.installedFlagKey), isTrue);
      expect(await storage.readToken(), equals('new-secure-tok'));
    });

    test('deleteToken clears both secure storage and SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({
        TokenStorage.installedFlagKey: true,
        'apiToken': 'legacy-tok',
      });
      final fake = _FakeSecureStorage(initialValues: {'apiToken': 'secure-tok'});
      final storage = TokenStorage(secureStorage: fake);

      await storage.deleteToken();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(TokenStorage.tokenKey), isNull);
      expect(fake.store.containsKey(TokenStorage.tokenKey), isFalse);
      expect(await storage.readToken(), isNull);
    });

    test('writeToken and deleteToken with throwing storage do not throw',
        () async {
      SharedPreferences.setMockInitialValues({
        TokenStorage.installedFlagKey: true,
        'apiToken': 'legacy-to-delete',
      });
      final fake = _FakeSecureStorage(throwOnWrite: true, throwOnDelete: true);
      final storage = TokenStorage(secureStorage: fake);

      await expectLater(storage.writeToken('session-tok'), completes);
      await expectLater(storage.deleteToken(), completes);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(TokenStorage.tokenKey), isNull);
    });
  });
}
