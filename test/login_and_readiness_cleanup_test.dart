import 'dart:async';
import 'dart:convert';

import 'package:beepgo_driver/connection/all_apis.dart';
import 'package:beepgo_driver/connection/response/auth_response.dart';
import 'package:beepgo_driver/model/loading_state.dart';
import 'package:beepgo_driver/model/setting.dart';
import 'package:beepgo_driver/model/user.dart';
import 'package:beepgo_driver/services/service_locator.dart';
import 'package:beepgo_driver/services/trip_readiness_alarm_service.dart';
import 'package:beepgo_driver/utils/auth.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuth implements Auth {
  @override
  Future<String?> signIn(String email, String password) async =>
      'firebase-id-token';

  @override
  Future<void> signOut() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeLoginApis extends AllApis {
  int loginViaTokenCalls = 0;
  int verifyUserCalls = 0;
  int sendTripReadinessCalls = 0;

  @override
  Future<AuthResponse?> loginViaToken(
    String token,
    String deviceName,
    String firebaseToken,
  ) async {
    loginViaTokenCalls++;
    return AuthResponse(
      user: DbUser(id: 7, role: 2, name: 'Test Driver'),
      token: 'server-tok',
      settings: Setting(otpRequired: false),
    );
  }

  @override
  Future<AuthResponse?> verifyUser(String token, String deviceName) async {
    verifyUserCalls++;
    return AuthResponse(
      user: DbUser(id: 7, role: 2, name: 'Test Driver'),
      token: token,
      settings: Setting(otpRequired: false),
    );
  }

  @override
  Future<Map<String, dynamic>> sendTripReadiness(
    String token,
    int plannedTripId,
    String status, {
    String? reason,
    int ringsCount = 1,
  }) {
    sendTripReadinessCalls++;
    // Never completes — if login awaited this, the test would time out.
    return Completer<Map<String, dynamic>>().future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Bug B: fast login and sign-out readiness cleanup', () {
    setUp(() {
      TripReadinessAlarmService().resetForTesting();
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

    test(
        'signIn does not await readiness syncs and skips redundant verifyUser',
        () async {
      SharedPreferences.setMockInitialValues({
        'beepgo_trip_readiness_state_99': jsonEncode({
          'status': 'confirmed',
          'sync_pending': true,
          'rings_count': 1,
          'scheduled_start': DateTime.now()
              .subtract(const Duration(hours: 2))
              .toIso8601String(),
        }),
      });

      final fakeApis = _FakeLoginApis();
      final vm = ThisApplicationViewModel(
        apiService: fakeApis,
        skipPlatformInit: true,
      );
      vm.deviceData = {'model': 'test-device'};
      vm.firebaseToken = 'fcm-tok';
      vm.signInLoadingState = LoadingState();

      final token = await vm
          .signIn('driver@beepgo.net', 'secret123')
          .timeout(const Duration(seconds: 2));

      expect(token, equals('server-tok'));
      expect(vm.isLoggedIn, isTrue);
      expect(fakeApis.loginViaTokenCalls, equals(1));
      expect(fakeApis.verifyUserCalls, equals(0));
      expect(fakeApis.sendTripReadinessCalls, equals(0));
    });

    test('signOut clears beepgo_trip_readiness_state_* SharedPreferences keys',
        () async {
      SharedPreferences.setMockInitialValues({
        'beepgo_trip_readiness_state_101': jsonEncode({'status': 'pending'}),
        'beepgo_trip_readiness_state_202': jsonEncode({'status': 'confirmed'}),
        'beepgo_trip_readiness_tracked_ids': ['101', '202'],
        'tokenStorageInstalled': true,
      });

      final fakeApis = _FakeLoginApis();
      final vm = ThisApplicationViewModel(
        apiService: fakeApis,
        skipPlatformInit: true,
      );
      vm.deviceData = {'model': 'test-device'};
      vm.signOutLoadingState = LoadingState();

      await vm.signOut();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('beepgo_trip_readiness_state_101'), isNull);
      expect(prefs.getString('beepgo_trip_readiness_state_202'), isNull);
      expect(prefs.getStringList('beepgo_trip_readiness_tracked_ids'), isNull);
      expect(prefs.getBool('tokenStorageInstalled'), isTrue);
    });
  });
}
