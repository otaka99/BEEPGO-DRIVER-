import 'dart:convert';

import 'package:beepgo_driver/connection/all_apis.dart';
import 'package:beepgo_driver/connection/utils.dart';
import 'package:beepgo_driver/model/loading_state.dart';
import 'package:beepgo_driver/services/service_locator.dart';
import 'package:beepgo_driver/utils/auth.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuth implements Auth {
  bool signOutCalled = false;

  @override
  Future<void> signOut() async {
    signOutCalled = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Account deletion 3-day grace contract', () {
    late _FakeAuth fakeAuth;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (call) async => ['none'],
      );
      fakeAuth = _FakeAuth();
      if (serviceLocator.isRegistered<Auth>()) {
        serviceLocator.unregister<Auth>();
      }
      serviceLocator.registerSingleton<Auth>(fakeAuth);
    });

    test('AllApis.requestDeleteAccount handles 200 with delete_after', () async {
      final api = AllApis(
        httpClient: MockClient((req) async {
          expect(req.url.path, endsWith('api/users/request-delete-driver'));
          return http.Response(
            jsonEncode({
              'status': 'ok',
              'delete_after': '2026-12-19T12:00:00Z',
            }),
            200,
          );
        }),
      );

      final result = await api.requestDeleteAccount('driver-token');
      expect(result, equals(''));
    });

    test('AllApis.requestDeleteAccount remains compatible when delete_after is absent',
        () async {
      final api = AllApis(
        httpClient: MockClient((req) async {
          return http.Response(jsonEncode({'status': 'ok'}), 200);
        }),
      );

      final result = await api.requestDeleteAccount('driver-token');
      expect(result, equals(''));
    });

    test(
        'authWithOurServer handles HTTP 403 account_pending_deletion cleanly without retry',
        () async {
      int loginCalls = 0;
      final api = AllApis(
        httpClient: MockClient((req) async {
          loginCalls++;
          return http.Response(
            jsonEncode({
              'code': 'account_pending_deletion',
              'message': 'Account scheduled for deletion',
              'delete_after': '2026-12-19T12:00:00Z',
            }),
            403,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final vm = ThisApplicationViewModel(
        apiService: api,
        skipPlatformInit: true,
      );
      vm.deviceData = {'model': 'test-device'};
      vm.firebaseToken = 'fcm-test';
      vm.signInLoadingState = LoadingState();

      await vm.authWithOurServer(null, 'firebase-id-token', true);

      expect(loginCalls, equals(1));
      expect(fakeAuth.signOutCalled, isTrue);
      expect(vm.apiToken, isNull);
      expect(vm.signInLoadingState?.loadError, equals(1));
      expect(vm.signInLoadingState?.error, equals('account_pending_deletion'));
      expect(vm.signInLoadingState?.loadState, equals(ScreenState.FINISH));
    });
  });
}
