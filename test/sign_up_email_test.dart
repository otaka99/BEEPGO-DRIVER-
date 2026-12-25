import 'package:beepgo_driver/connection/all_apis.dart';
import 'package:beepgo_driver/connection/response/auth_response.dart';
import 'package:beepgo_driver/model/loading_state.dart';
import 'package:beepgo_driver/model/user.dart';
import 'package:beepgo_driver/services/service_locator.dart';
import 'package:beepgo_driver/utils/app_theme.dart';
import 'package:beepgo_driver/utils/auth.dart';
import 'package:beepgo_driver/utils/auth_error_messages.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuth implements Auth {
  bool emailInUse = false;
  String? signInError;

  @override
  Future<String?> createUser(String? email, String? password) async {
    if (emailInUse) throw FirebaseAuthException(code: 'email-already-in-use');
    return 'new-login';
  }

  @override
  Future<String?> signIn(String email, String password) async {
    if (signInError != null) throw FirebaseAuthException(code: signInError!);
    return 'old-login';
  }

  @override
  Future<void> signOut() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeApis extends AllApis {
  int? existingRole; // null = the login has no BeepGo account
  final List<String> created = [];

  @override
  Future<AuthResponse?> loginViaToken(
      String token, String deviceName, String firebaseToken) async {
    if (existingRole == null) {
      throw ApiException('The role field is required.', statusCode: 422, body: {
        'errors': {
          'role': ['The role field is required.']
        }
      });
    }
    return AuthResponse(user: DbUser(id: 1, role: existingRole), token: 'server');
  }

  @override
  Future<AuthResponse?> createUser(
      String name, String token, String deviceName, String firebaseToken) async {
    created.add(token);
    return AuthResponse(user: DbUser(id: 2, role: 2, name: name), token: 'server');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('valid emails are accepted, spaces and hidden marks are removed', () {
    for (final email in [
      'name@gmail.com', 'name@gmail.com ', ' name@gmail.com', 'name@gmail.com\u200f',
      'name+a@gmail.com', 'name_x@hotmail.com', 'name-x@yahoo.com', 'n@mail.co.uk',
    ]) {
      expect(AppTheme.isValidEmail(email), isTrue, reason: '[$email]');
    }
    expect(AppTheme.cleanEmail(' name@gmail.com\u200f '), 'name@gmail.com');
    for (final email in ['', null, 'name', 'name@gmail', 'na me@gmail.com', 'a@b@c.com']) {
      expect(AppTheme.isValidEmail(email), isFalse, reason: '[$email]');
    }
  });

  group('sign up', () {
    late _FakeAuth auth;
    late _FakeApis apis;
    late ThisApplicationViewModel vm;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'), (_) async => ['wifi']);
      await serviceLocator.reset();
      auth = _FakeAuth();
      apis = _FakeApis();
      serviceLocator.registerSingleton<Auth>(auth);
      vm = ThisApplicationViewModel(apiService: apis, skipPlatformInit: true);
      vm.deviceData = {'model': 'test-device'};
      vm.signInLoadingState = LoadingState();
      vm.signUpLoadingState = LoadingState();
    });

    Future<String?> signUp() => vm.signUp('Name', 'name@gmail.com', 'Passw0rd!');
    String shown() => authErrorToArabic(vm.signUpLoadingState!.error);

    test('a new email registers as before', () async {
      expect(await signUp(), 'server');
      expect(apis.created, ['new-login']);
    });

    test('a half finished registration is completed', () async {
      auth.emailInUse = true;
      expect(await signUp(), 'server');
      expect(apis.created, ['old-login']);
    });

    test("a customer's login is never registered as a captain", () async {
      auth.emailInUse = true;
      apis.existingRole = 1;
      expect(await signUp(), isNull);
      expect(apis.created, isEmpty);
      expect(shown(), contains('وليس حساب كابتن'));
      expect(vm.signUpLoadingState!.inLoading(), isFalse);
    });

    test('a wrong password says the email is already registered', () async {
      auth.emailInUse = true;
      auth.signInError = 'wrong-password';
      expect(await signUp(), isNull);
      expect(apis.created, isEmpty);
      expect(shown(), contains('مسجّل بالفعل'));
    });
  });
}
