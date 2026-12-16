import 'package:beepgo_driver/connection/all_apis.dart';
import 'package:beepgo_driver/connection/response/auth_response.dart';
import 'package:beepgo_driver/model/loading_state.dart';
import 'package:beepgo_driver/model/user.dart';
import 'package:beepgo_driver/services/service_locator.dart';
import 'package:beepgo_driver/utils/auth.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuth implements Auth {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeAuthApis extends AllApis {
  String? lastLoginFcmToken;
  String? lastCreateUserFcmToken;

  @override
  Future<AuthResponse?> loginViaToken(
    String? token,
    String deviceName,
    String firebaseToken,
  ) async {
    lastLoginFcmToken = firebaseToken;
    return AuthResponse(
      user: DbUser(id: 1, role: 2, name: 'Test Driver'),
      token: 'server-tok',
    );
  }

  @override
  Future<AuthResponse?> createUser(
    String name,
    String? token,
    String deviceName,
    String firebaseToken,
  ) async {
    lastCreateUserFcmToken = firebaseToken;
    return AuthResponse(
      user: DbUser(id: 1, role: 2, name: name),
      token: 'server-tok',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ThisApplicationViewModel FCM token null safety', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (call) async => ['none'],
      );
      if (serviceLocator.isRegistered<Auth>()) {
        serviceLocator.unregister<Auth>();
      }
      serviceLocator.registerSingleton<Auth>(_FakeAuth());
    });

    test('authWithOurServer (signIn=true) handles firebaseToken == null without LateInitializationError',
        () async {
      final fakeApis = _FakeAuthApis();
      final vm = ThisApplicationViewModel(
        apiService: fakeApis,
        skipPlatformInit: true,
      );
      vm.deviceData = {'model': 'test-device'};
      vm.signInLoadingState = LoadingState();

      expect(vm.firebaseToken, isNull);
      await vm.authWithOurServer(null, 'firebase-id-token', true);

      expect(fakeApis.lastLoginFcmToken, equals(''));
    });

    test('authWithOurServer (signIn=false) handles firebaseToken == null without LateInitializationError',
        () async {
      final fakeApis = _FakeAuthApis();
      final vm = ThisApplicationViewModel(
        apiService: fakeApis,
        skipPlatformInit: true,
      );
      vm.deviceData = {'model': 'test-device'};
      vm.signUpLoadingState = LoadingState();

      expect(vm.firebaseToken, isNull);
      await vm.authWithOurServer('Driver', 'firebase-id-token', false);

      expect(fakeApis.lastCreateUserFcmToken, equals(''));
    });

    test('authWithOurServer passes existing firebaseToken when already populated',
        () async {
      final fakeApis = _FakeAuthApis();
      final vm = ThisApplicationViewModel(
        apiService: fakeApis,
        skipPlatformInit: true,
      );
      vm.deviceData = {'model': 'test-device'};
      vm.signInLoadingState = LoadingState();
      vm.firebaseToken = 'fcm-abc-123';

      await vm.authWithOurServer(null, 'firebase-id-token', true);

      expect(fakeApis.lastLoginFcmToken, equals('fcm-abc-123'));
    });
  });
}
