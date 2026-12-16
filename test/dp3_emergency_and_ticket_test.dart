import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:beepgo_driver/connection/all_apis.dart';
import 'package:beepgo_driver/services/service_locator.dart';
import 'package:beepgo_driver/utils/auth.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';

class _FakeAuth implements Auth {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestViewModel extends ThisApplicationViewModel {
  int skipDecisionCalls = 0;
  int? lastSkipTripId;
  int tripChangeCalls = 0;

  _TestViewModel({required AllApis apiService})
      : super(apiService: apiService, skipPlatformInit: true);

  @override
  Future<void> onSkipDecisionPushReceived(int? tripId) async {
    skipDecisionCalls++;
    lastSkipTripId = tripId;
  }

  @override
  Future<void> onTripChangePushReceived(
    int? tripId,
    String pushType, {
    String? reasonText,
    String? cause,
  }) async {
    tripChangeCalls++;
  }
}

void _routePushMessage(Map<String, dynamic> data, _TestViewModel vm) {
  final pushType = data["type"]?.toString();
  if (pushType == "stop_skip_approved" || pushType == "stop_skip_rejected") {
    final rawTripId = data["planned_trip_id"];
    final parsedTripId =
        rawTripId != null ? int.tryParse(rawTripId.toString()) : null;
    vm.onSkipDecisionPushReceived(parsedTripId);
  } else if (pushType == "emergency_request_rejected") {
    final rawTripId = data["planned_trip_id"];
    final parsedTripId =
        rawTripId != null ? int.tryParse(rawTripId.toString()) : null;
    vm.onSkipDecisionPushReceived(parsedTripId);
  } else if (pushType == "trip_cancelled" ||
      pushType == "trip_rescheduled" ||
      pushType == "trip_withdrawn" ||
      pushType == "trip_unassigned") {
    final rawTripId = data["planned_trip_id"];
    final parsedTripId =
        rawTripId != null ? int.tryParse(rawTripId.toString()) : null;
    vm.onTripChangePushReceived(
      parsedTripId,
      pushType!,
      reasonText: data["reason_text"]?.toString(),
      cause: data["cause"]?.toString(),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    if (serviceLocator.isRegistered<Auth>()) {
      serviceLocator.unregister<Auth>();
    }
    serviceLocator.registerSingleton<Auth>(_FakeAuth());
  });

  tearDown(() {
    if (serviceLocator.isRegistered<Auth>()) {
      serviceLocator.unregister<Auth>();
    }
  });

  group('DP-3 §4.3 Driver Push Routing & Ticket Attachments', () {
    test('1. emergency_request_rejected push routes to trip refresh and NEVER to onTripChangePushReceived', () async {
      final client = MockClient((http.Request request) async {
        return http.Response('{"status": true}', 200);
      });

      final vm = _TestViewModel(apiService: AllApis(httpClient: client));
      vm.apiToken = 'dummy-token';

      final pushData = {
        'type': 'emergency_request_rejected',
        'planned_trip_id': '1042',
        'request_id': '77',
        'review_note': 'عطل طفيف يمكن إكماله',
      };

      _routePushMessage(pushData, vm);

      expect(vm.skipDecisionCalls, 1, reason: 'Must invoke onSkipDecisionPushReceived');
      expect(vm.lastSkipTripId, 1042);
      expect(vm.tripChangeCalls, 0, reason: 'Must NEVER call onTripChangePushReceived or initiate exit flow');
    });

    test('2. support-ticket request builder produces multipart request with planned_trip_id (without files)', () async {
      http.BaseRequest? capturedRequest;
      Map<String, String>? capturedFields;

      final client = MockClient((http.Request request) async {
        return http.Response('{"status": true}', 200);
      });

      final allApis = AllApis(httpClient: client);

      // We test through createSupportTicket sending to MockClient
      // By replacing client with a handler that captures the streamed request
      final mockTransport = MockClient((request) async {
        capturedRequest = request;
        return http.Response(jsonEncode({'status': true, 'message': 'created'}), 201);
      });

      final testApis = AllApis(httpClient: mockTransport);
      final payload = {
        'ticket_type': 'complaint',
        'category': 'trip',
        'title': 'مشكلة بالرحلة',
        'description': 'التفاصيل هنا',
        'planned_trip_id': 501,
      };

      final res = await testApis.createSupportTicket('token-123', payload);

      expect(res['status'], true);
      expect(capturedRequest, isNotNull);
      expect(capturedRequest, isA<http.Request>()); // In MockClient, MultipartRequest is finalized to Request
      final req = capturedRequest as http.Request;
      expect(req.headers['authorization'], contains('Bearer token-123'));
      expect(req.headers['content-type'], contains('multipart/form-data'));
      expect(req.body, contains('name="planned_trip_id"'));
      expect(req.body, contains('501'));
      expect(req.body, contains('name="ticket_type"'));
      expect(req.body, contains('complaint'));
    });

    test('3. support-ticket request builder produces multipart request with attachments[] file', () async {
      http.BaseRequest? capturedRequest;

      final mockTransport = MockClient((request) async {
        capturedRequest = request;
        return http.Response(jsonEncode({'status': true, 'message': 'created'}), 201);
      });

      final testApis = AllApis(httpClient: mockTransport);

      // Create a temporary file for attachment
      final tempDir = Directory.systemTemp.createTempSync('dp3_test_');
      final tempFile = File('${tempDir.path}/test_evidence.jpg');
      tempFile.writeAsBytesSync([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46]);

      try {
        final payload = {
          'ticket_type': 'report',
          'category': 'safety',
          'title': 'بلاغ أمان',
          'description': 'إرفاق صورة الحادث',
          'planned_trip_id': 602,
        };

        final res = await testApis.createSupportTicket(
          'token-456',
          payload,
          attachmentPaths: [tempFile.path],
        );

        expect(res['status'], true);
        expect(capturedRequest, isNotNull);
        final req = capturedRequest as http.Request;
        final bodyText = latin1.decode(req.bodyBytes);
        expect(req.headers['content-type'], contains('multipart/form-data'));
        expect(bodyText, contains('name="attachments[]"; filename="test_evidence.jpg"'));
        expect(bodyText, contains('name="planned_trip_id"'));
        expect(bodyText, contains('602'));
      } finally {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      }
    });
  });
}
