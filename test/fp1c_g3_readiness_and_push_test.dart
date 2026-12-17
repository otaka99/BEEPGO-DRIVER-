import 'dart:convert';

import 'package:beepgo_driver/connection/all_apis.dart';
import 'package:beepgo_driver/gui/screens/my_data_screen.dart';
import 'package:beepgo_driver/model/trip.dart';
import 'package:beepgo_driver/model/user.dart';
import 'package:beepgo_driver/services/service_locator.dart';
import 'package:beepgo_driver/services/trip_readiness_alarm_service.dart';
import 'package:beepgo_driver/utils/auth.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class _FakeAuth implements Auth {
  @override
  Future<void> signOut() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _ScheduledAlarmRecord {
  final int id;
  final String? title;
  final String? body;
  final tz.TZDateTime scheduledDate;
  final NotificationDetails notificationDetails;
  final String? payload;

  _ScheduledAlarmRecord({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledDate,
    required this.notificationDetails,
    required this.payload,
  });
}

class _FakeLocalNotificationsPlugin implements FlutterLocalNotificationsPlugin {
  int initializeCount = 0;
  DidReceiveNotificationResponseCallback? onResponse;
  DidReceiveBackgroundNotificationResponseCallback? onBackgroundResponse;

  final Map<int, _ScheduledAlarmRecord> activeScheduled = {};
  final List<_ScheduledAlarmRecord> allScheduleCalls = [];
  final List<int> cancelledIds = [];

  @override
  Future<bool?> initialize(
    InitializationSettings initializationSettings, {
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
        onDidReceiveBackgroundNotificationResponse,
  }) async {
    initializeCount++;
    onResponse = onDidReceiveNotificationResponse;
    onBackgroundResponse = onDidReceiveBackgroundNotificationResponse;
    return true;
  }

  @override
  Future<void> zonedSchedule(
    int id,
    String? title,
    String? body,
    tz.TZDateTime scheduledDate,
    NotificationDetails notificationDetails, {
    required AndroidScheduleMode androidScheduleMode,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    final record = _ScheduledAlarmRecord(
      id: id,
      title: title,
      body: body,
      scheduledDate: scheduledDate,
      notificationDetails: notificationDetails,
      payload: payload,
    );
    activeScheduled[id] = record;
    allScheduleCalls.add(record);
  }

  @override
  Future<void> cancel(int id, {String? tag}) async {
    cancelledIds.add(id);
    activeScheduled.remove(id);
  }

  @override
  T? resolvePlatformSpecificImplementation<
      T extends FlutterLocalNotificationsPlatform>() {
    return null;
  }

  Future<void> simulateTap({
    required String payload,
    String? actionId,
    bool inBackground = false,
  }) async {
    final response = NotificationResponse(
      notificationResponseType: actionId != null
          ? NotificationResponseType.selectedNotificationAction
          : NotificationResponseType.selectedNotification,
      actionId: actionId,
      payload: payload,
    );
    if (inBackground && onBackgroundResponse != null) {
      onBackgroundResponse!(response);
      await Future<void>.delayed(const Duration(milliseconds: 10));
    } else if (onResponse != null) {
      onResponse!(response);
      await Future<void>.delayed(const Duration(milliseconds: 10));
    } else {
      await TripReadinessAlarmService().handleNotificationResponse(
        response,
        isBackground: inBackground,
      );
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

http.Response _jsonResp(Map<String, dynamic> body, [int statusCode = 200]) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    statusCode,
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );
}

Map<String, dynamic> _tripJson({
  required int id,
  required String plannedDate,
  required String startTime,
  int? driverId = 50,
  String? startedAt,
  String? movementStartedAt,
  String? endedAt,
  bool cancelled = false,
  String status = 'scheduled',
}) {
  return {
    'id': id,
    'driver_id': driverId,
    'planned_date': plannedDate,
    'started_at': startedAt,
    'movement_started_at': movementStartedAt,
    'ended_at': endedAt,
    'cancelled': cancelled,
    'status': status,
    'planned_trip_detail': [
      {
        'id': id * 100 + 1,
        'planned_timestamp': startTime,
        'stop': {
          'id': 1,
          'name': 'محطة الانطلاق',
          'lat': '30.0444',
          'lng': '31.2357',
        },
      },
      {
        'id': id * 100 + 2,
        'planned_timestamp': '12:00:00',
        'stop': {
          'id': 2,
          'name': 'محطة الوصول',
          'lat': '30.0561',
          'lng': '31.2394',
        },
      },
    ],
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    tz.initializeTimeZones();
  });

  late _FakeLocalNotificationsPlugin fakePlugin;
  late TripReadinessAlarmService alarmService;
  late List<Map<String, dynamic>> serverTripsPayload;
  late List<Map<String, dynamic>> readinessApiCalls;
  late List<int> startTripApiCalls;
  late int getDriverDataApiCalls;
  late bool failReadinessEndpoint;
  late int? customReadinessStatusCode;
  late Map<String, dynamic>? customReadinessErrorBody;
  late MockClient mockHttpClient;
  late AllApis allApis;
  late ThisApplicationViewModel vm;
  late DateTime fakeNow;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    if (serviceLocator.isRegistered<Auth>()) {
      serviceLocator.unregister<Auth>();
    }
    serviceLocator.registerSingleton<Auth>(_FakeAuth());

    alarmService = TripReadinessAlarmService();
    await alarmService.resetForTesting();

    fakeNow = DateTime(2026, 11, 25, 6, 0, 0);
    alarmService.clock = () => fakeNow;

    fakePlugin = _FakeLocalNotificationsPlugin();
    await alarmService.initialize(
      plugin: fakePlugin,
      forceReinitialize: true,
    );

    serverTripsPayload = [];
    readinessApiCalls = [];
    startTripApiCalls = [];
    getDriverDataApiCalls = 0;
    failReadinessEndpoint = false;
    customReadinessStatusCode = null;
    customReadinessErrorBody = null;

    mockHttpClient = MockClient((http.Request request) async {
      final path = request.url.path;

      if (path.contains('api/drivers/get-driver-trips')) {
        return _jsonResp({'trips': serverTripsPayload});
      }

      if (path.contains('/readiness') && path.contains('api/drivers/trips/')) {
        final segments = request.url.pathSegments;
        final tripsIdx = segments.indexOf('trips');
        final tripId =
            tripsIdx >= 0 && tripsIdx + 1 < segments.length
                ? int.tryParse(segments[tripsIdx + 1])
                : null;
        final decoded =
            jsonDecode(request.body) as Map<String, dynamic>;
        readinessApiCalls.add({
          'planned_trip_id': tripId,
          'status': decoded['status'],
          'reason': decoded['reason'],
          'rings_count': decoded['rings_count'],
        });
        if (customReadinessStatusCode != null) {
          return _jsonResp(
            customReadinessErrorBody ??
                {'message': 'تم تسجيل حالة الجاهزية مسبقاً.'},
            customReadinessStatusCode!,
          );
        }
        if (failReadinessEndpoint) {
          return _jsonResp({'message': 'Server Error'}, 500);
        }
        return _jsonResp({
          'success': true,
          'status': decoded['status'],
        });
      }

      if (path.contains('start-end-trip') ||
          path.contains('/start-movement') ||
          path.contains('/start')) {
        startTripApiCalls.add(1);
        return _jsonResp({'success': true});
      }

      if (path.contains('api/drivers/get-driver-info') ||
          path.contains('api/drivers/get-driver-data')) {
        getDriverDataApiCalls++;
        return _jsonResp({
          'user': {
            'id': 50,
            'name': 'كابتن أحمد',
            'email': 'captain50@beepgo.test',
            'role': 2,
            'status_id': 1,
          },
          'driver_data': {
            'first_name': 'أحمد',
            'last_name': 'علي',
            'working_status': 'active',
            'can_use_driver_app': true,
            'document_review_state': 'approved',
            'documents': [
              {
                'id': 77,
                'document_name': 'رخصة القيادة',
                'document_number': 'DL-778899',
                'expiry_date': '2027-05-01',
                'remote_file_path': 'uploads/drivers/dl_77.jpg',
                'status': 'update_requested',
                'rejection_reason': 'الصورة غير واضحة',
              },
            ],
          },
        });
      }

      return _jsonResp({'success': true});
    });

    allApis = AllApis(httpClient: mockHttpClient);
    vm = ThisApplicationViewModel(
      apiService: allApis,
      skipPlatformInit: true,
    );
    vm.apiToken = 'driver-50-token';
    vm.currentUser = DbUser(id: 50, name: 'كابتن أحمد', role: 2, statusID: 1);
    alarmService.setApiService(allApis, vm.apiToken!, driverId: 50);
  });

  tearDown(() async {
    await alarmService.resetForTesting();
    if (serviceLocator.isRegistered<Auth>()) {
      serviceLocator.unregister<Auth>();
    }
  });

  group('FP-1C G3 (B1 & B7): Readiness Alarms and Document-Update Push Routing', () {
    test(
      '1. Trip-list sync schedules T-60, T-60+2, T-60+4 and T-15 for an unstarted assigned trip; nothing for started, cancelled, or other-driver trips',
      () async {
        serverTripsPayload = [
          // Unstarted trip assigned to driver #50 at 08:00:00
          _tripJson(
            id: 901,
            plannedDate: '2026-11-25',
            startTime: '08:00:00',
            driverId: 50,
          ),
          // Started trip -> must not schedule alarms
          _tripJson(
            id: 902,
            plannedDate: '2026-11-25',
            startTime: '09:00:00',
            driverId: 50,
            startedAt: '2026-11-25T05:55:00',
            status: 'moving_to_stop',
          ),
          // Cancelled trip -> must not schedule alarms
          _tripJson(
            id: 903,
            plannedDate: '2026-11-25',
            startTime: '10:00:00',
            driverId: 50,
            cancelled: true,
            status: 'cancelled',
          ),
        ];

        // Notice trip #902 is started; to verify #901 scheduling when no other trip is ongoing,
        // first test with #901, an ended trip #902, a cancelled trip #903, and another driver's trip #904:
        serverTripsPayload = [
          _tripJson(
            id: 901,
            plannedDate: '2026-11-25',
            startTime: '08:00:00',
            driverId: 50,
          ),
          _tripJson(
            id: 902,
            plannedDate: '2026-11-25',
            startTime: '09:00:00',
            driverId: 50,
            startedAt: '2026-11-25T05:00:00',
            endedAt: '2026-11-25T05:50:00',
            status: 'completed',
          ),
          _tripJson(
            id: 903,
            plannedDate: '2026-11-25',
            startTime: '10:00:00',
            driverId: 50,
            cancelled: true,
            status: 'cancelled',
          ),
          _tripJson(
            id: 904,
            plannedDate: '2026-11-25',
            startTime: '11:00:00',
            driverId: 999, // Not assigned to driver #50
          ),
        ];

        await vm.getDriverTripsEndpoint();

        // Trip #901 must schedule 4 notifications: 9011 (T-60), 9012 (T-60+2), 9013 (T-60+4), 9015 (start ring at T-30)
        expect(
          alarmService.scheduledNotificationIdsByTrip[901],
          equals([9011, 9012, 9013, 9015]),
        );
        expect(fakePlugin.activeScheduled.keys, containsAll([9011, 9012, 9013, 9015]));

        expect(fakePlugin.activeScheduled[9011]!.scheduledDate.hour, equals(7));
        expect(fakePlugin.activeScheduled[9011]!.scheduledDate.minute, equals(0));
        expect(fakePlugin.activeScheduled[9011]!.payload, equals('readiness_t60:901'));

        expect(fakePlugin.activeScheduled[9012]!.scheduledDate.hour, equals(7));
        expect(fakePlugin.activeScheduled[9012]!.scheduledDate.minute, equals(2));
        expect(fakePlugin.activeScheduled[9012]!.payload, equals('readiness_t60:901'));

        expect(fakePlugin.activeScheduled[9013]!.scheduledDate.hour, equals(7));
        expect(fakePlugin.activeScheduled[9013]!.scheduledDate.minute, equals(4));
        expect(fakePlugin.activeScheduled[9013]!.payload, equals('readiness_t60:901'));

        expect(fakePlugin.activeScheduled[9015]!.scheduledDate.hour, equals(7));
        expect(fakePlugin.activeScheduled[9015]!.scheduledDate.minute, equals(30));
        expect(fakePlugin.activeScheduled[9015]!.payload, equals('movement_start:901'));

        // Nothing scheduled for ended (#902), cancelled (#903), or other-driver (#904) trips
        expect(alarmService.scheduledNotificationIdsByTrip.containsKey(902), isFalse);
        expect(alarmService.scheduledNotificationIdsByTrip.containsKey(903), isFalse);
        expect(alarmService.scheduledNotificationIdsByTrip.containsKey(904), isFalse);

        // Also verify a started trip directly schedules nothing
        final startedTrip = Trip.fromJson(
          _tripJson(
            id: 905,
            plannedDate: '2026-11-25',
            startTime: '09:30:00',
            driverId: 50,
            startedAt: '2026-11-25T05:55:00',
          ),
        );
        await alarmService.scheduleTripAlarms(startedTrip);
        expect(alarmService.scheduledNotificationIdsByTrip.containsKey(905), isFalse);
      },
    );

    test(
      '2. trip_cancelled / trip_withdrawn / trip_unassigned cancel all alarms for that trip; trip_rescheduled reschedules at the new time',
      () async {
        serverTripsPayload = [
          _tripJson(id: 910, plannedDate: '2026-11-25', startTime: '08:00:00'),
          _tripJson(id: 911, plannedDate: '2026-11-25', startTime: '08:30:00'),
          _tripJson(id: 912, plannedDate: '2026-11-25', startTime: '09:00:00'),
          _tripJson(id: 913, plannedDate: '2026-11-25', startTime: '09:30:00'),
        ];

        await vm.getDriverTripsEndpoint();
        expect(alarmService.scheduledNotificationIdsByTrip.containsKey(910), isTrue);
        expect(alarmService.scheduledNotificationIdsByTrip.containsKey(911), isTrue);
        expect(alarmService.scheduledNotificationIdsByTrip.containsKey(912), isTrue);
        expect(alarmService.scheduledNotificationIdsByTrip.containsKey(913), isTrue);

        // 1) trip_cancelled for #910
        serverTripsPayload.removeWhere((t) => t['id'] == 910);
        await vm.onTripChangePushReceived(910, 'trip_cancelled');
        expect(alarmService.scheduledNotificationIdsByTrip.containsKey(910), isFalse);
        expect(fakePlugin.activeScheduled.containsKey(9101), isFalse);
        expect(fakePlugin.activeScheduled.containsKey(9102), isFalse);
        expect(fakePlugin.activeScheduled.containsKey(9103), isFalse);
        expect(fakePlugin.activeScheduled.containsKey(9105), isFalse);

        // 2) trip_withdrawn for #911
        serverTripsPayload.removeWhere((t) => t['id'] == 911);
        await vm.onTripChangePushReceived(911, 'trip_withdrawn');
        expect(alarmService.scheduledNotificationIdsByTrip.containsKey(911), isFalse);
        expect(fakePlugin.activeScheduled.containsKey(9111), isFalse);

        // 3) trip_unassigned for #912
        serverTripsPayload.removeWhere((t) => t['id'] == 912);
        await vm.onTripChangePushReceived(912, 'trip_unassigned');
        expect(alarmService.scheduledNotificationIdsByTrip.containsKey(912), isFalse);
        expect(fakePlugin.activeScheduled.containsKey(9121), isFalse);

        // 4) trip_rescheduled for #913: moved from 09:30:00 to 11:00:00
        serverTripsPayload = [
          _tripJson(id: 913, plannedDate: '2026-11-25', startTime: '11:00:00'),
        ];
        await vm.onTripChangePushReceived(913, 'trip_rescheduled');

        expect(
          alarmService.scheduledNotificationIdsByTrip[913],
          equals([9131, 9132, 9133, 9135]),
        );
        // T-60 at 10:00, T-60+2 at 10:02, T-60+4 at 10:04, start ring (T-30) at 10:30
        expect(fakePlugin.activeScheduled[9131]!.scheduledDate.hour, equals(10));
        expect(fakePlugin.activeScheduled[9131]!.scheduledDate.minute, equals(0));
        expect(fakePlugin.activeScheduled[9132]!.scheduledDate.hour, equals(10));
        expect(fakePlugin.activeScheduled[9132]!.scheduledDate.minute, equals(2));
        expect(fakePlugin.activeScheduled[9133]!.scheduledDate.hour, equals(10));
        expect(fakePlugin.activeScheduled[9133]!.scheduledDate.minute, equals(4));
        expect(fakePlugin.activeScheduled[9135]!.scheduledDate.hour, equals(10));
        expect(fakePlugin.activeScheduled[9135]!.scheduledDate.minute, equals(30));
      },
    );

    test(
      '3. «جاهز» sends one confirmed call and cancels follow-up rings; «مش هقدر» + reason sends one declined call with reason',
      () async {
        serverTripsPayload = [
          _tripJson(id: 920, plannedDate: '2026-11-25', startTime: '08:00:00'),
          _tripJson(id: 921, plannedDate: '2026-11-25', startTime: '09:00:00'),
        ];
        await vm.getDriverTripsEndpoint();

        int? declineSheetRequestedForTrip;
        alarmService.onDeclineReasonRequested = (int tripId) {
          declineSheetRequestedForTrip = tripId;
        };

        // A) Tap «جاهز» (action_ready) on trip #920
        await fakePlugin.simulateTap(
          payload: 'readiness_t60:920',
          actionId: 'action_ready',
        );

        expect(readinessApiCalls.length, equals(1));
        expect(readinessApiCalls.first['planned_trip_id'], equals(920));
        expect(readinessApiCalls.first['status'], equals('confirmed'));

        // Follow-up T-60 rings (9201, 9202, 9203) are cancelled, while T-15 (9205) stays scheduled
        expect(fakePlugin.activeScheduled.containsKey(9201), isFalse);
        expect(fakePlugin.activeScheduled.containsKey(9202), isFalse);
        expect(fakePlugin.activeScheduled.containsKey(9203), isFalse);
        expect(fakePlugin.activeScheduled.containsKey(9205), isTrue);
        expect(alarmService.scheduledNotificationIdsByTrip[920], equals([9205]));

        // B) Tap «مش هقدر» (action_unable) on trip #921 -> opens reason sheet -> submit reason
        await fakePlugin.simulateTap(
          payload: 'readiness_t60:921',
          actionId: 'action_unable',
        );
        expect(declineSheetRequestedForTrip, equals(921));
        // Rings cancelled immediately when «مش هقدر» is tapped
        expect(fakePlugin.activeScheduled.containsKey(9211), isFalse);
        expect(fakePlugin.activeScheduled.containsKey(9212), isFalse);
        expect(fakePlugin.activeScheduled.containsKey(9213), isFalse);

        // Submit decline reason from the predefined list
        final submitted = await alarmService.submitDeclineReason(
          921,
          'عطل بالمركبة',
        );
        expect(submitted, isTrue);

        expect(readinessApiCalls.length, equals(2));
        expect(readinessApiCalls.last['planned_trip_id'], equals(921));
        expect(readinessApiCalls.last['status'], equals('declined'));
        expect(readinessApiCalls.last['reason'], equals('عطل بالمركبة'));
      },
    );

    test(
      '4. No response after 3rd ring (T-60+6m) sends exactly one no_response call (ringsCount 3); repeated resumes send no duplicate; never called after confirmed or declined',
      () async {
        // Trip #930: no response
        // Trip #931: confirmed at T-60+1m
        // Trip #932: declined at T-60+1m
        // All 3 trips start at 08:00:00 -> T-60 = 07:00, Ring 2 = 07:02, Ring 3 = 07:04, T-60+6m cutoff = 07:06
        serverTripsPayload = [
          _tripJson(id: 930, plannedDate: '2026-11-25', startTime: '08:00:00'),
          _tripJson(id: 931, plannedDate: '2026-11-25', startTime: '08:00:00'),
          _tripJson(id: 932, plannedDate: '2026-11-25', startTime: '08:00:00'),
        ];
        await vm.getDriverTripsEndpoint();

        // At 07:01:00, confirm #931 and decline #932
        fakeNow = DateTime(2026, 11, 25, 7, 1, 0);
        await fakePlugin.simulateTap(
          payload: 'readiness_t60:931',
          actionId: 'action_ready',
        );
        await alarmService.submitDeclineReason(932, 'ظرف صحي');
        expect(readinessApiCalls.length, equals(2));

        // At 07:05:00 (after 3rd ring at 07:04, but before T-60+6m at 07:06) -> no no_response yet
        fakeNow = DateTime(2026, 11, 25, 7, 5, 0);
        await vm.onAppResumed();
        expect(
          readinessApiCalls.where((c) => c['status'] == 'no_response'),
          isEmpty,
        );

        // At 07:06:00 (T-60+6m) -> resume triggers exactly one no_response for #930 with rings_count = 3
        fakeNow = DateTime(2026, 11, 25, 7, 6, 0);
        await vm.onAppResumed();

        final noResponseCalls =
            readinessApiCalls.where((c) => c['status'] == 'no_response').toList();
        expect(noResponseCalls.length, equals(1));
        expect(noResponseCalls.first['planned_trip_id'], equals(930));
        expect(noResponseCalls.first['rings_count'], equals(3));

        // Repeated resumes and trip-list refreshes after T-60+6m must not send any duplicate
        fakeNow = DateTime(2026, 11, 25, 7, 8, 0);
        await vm.onAppResumed();
        await vm.getDriverTripsEndpoint();
        fakeNow = DateTime(2026, 11, 25, 7, 12, 0);
        await vm.onAppResumed();

        final afterRepeatNoResponseCalls =
            readinessApiCalls.where((c) => c['status'] == 'no_response').toList();
        expect(afterRepeatNoResponseCalls.length, equals(1));
      },
    );

    test(
      '5. start ring: «ابدأ التحرك» asks the app to start + open the map; the service itself makes no start call',
      () async {
        serverTripsPayload = [
          _tripJson(id: 940, plannedDate: '2026-11-25', startTime: '08:00:00'),
        ];
        await vm.getDriverTripsEndpoint();

        final startedFromRing = <int>[];
        alarmService.onOpenTripForMovementRequested = (int tripId) {
          startedFromRing.add(tripId);
        };

        await fakePlugin.simulateTap(
          payload: 'movement_start:940',
          actionId: 'action_start_movement',
        );

        expect(startedFromRing, equals([940]));
        expect(startTripApiCalls, isEmpty);
        expect(fakePlugin.activeScheduled.containsKey(9405), isFalse);
      },
    );

    test(
      '5b. start ring body tap shows the in-app prompt and starts nothing',
      () async {
        final prompts = <int>[];
        final started = <int>[];
        alarmService.onStartPromptRequested = (int tripId) => prompts.add(tripId);
        alarmService.onOpenTripForMovementRequested = (int tripId) => started.add(tripId);

        await fakePlugin.simulateTap(payload: 'movement_start:942');

        expect(prompts, equals([942]));
        expect(started, isEmpty);
        expect(startTripApiCalls, isEmpty);
      },
    );

    test(
      '5c. a start ring scheduled by an older build (movement_t15) still works',
      () async {
        final started = <int>[];
        alarmService.onOpenTripForMovementRequested = (int tripId) => started.add(tripId);

        await fakePlugin.simulateTap(payload: 'movement_t15:943', actionId: 'action_start_movement');

        expect(started, equals([943]));
        expect(startTripApiCalls, isEmpty);
      },
    );

    test(
      '6. document_update_requested push refreshes driver data and requests navigation to document screen focused on document_id',
      () async {
        final navigatedDocEvents = <Map<String, dynamic>>[];
        alarmService.onDocumentUpdateFromNotificationRequested =
            (int? docId, String? docName, String? reason) {
          navigatedDocEvents.add({
            'document_id': docId,
            'document_name': docName,
            'reason': reason,
          });
        };

        // 1) Push handler invocation (foreground / opened / initial)
        await vm.onDocumentUpdateRequestedPushReceived({
          'type': 'document_update_requested',
          'document_id': '77',
          'document_name': 'رخصة القيادة',
          'reason': 'الصورة غير واضحة',
        });

        expect(getDriverDataApiCalls, equals(1));
        expect(vm.driverDataRefreshCount, equals(1));
        expect(vm.lastRequestedDocumentUpdateId, equals(77));
        expect(navigatedDocEvents.length, equals(1));
        expect(navigatedDocEvents.first['document_id'], equals(77));
        expect(navigatedDocEvents.first['document_name'], equals('رخصة القيادة'));
        expect(navigatedDocEvents.first['reason'], equals('الصورة غير واضحة'));

        // Verify MyDataScreen accepts the focused document_id
        const screen = MyDataScreen(
          initialDocumentId: 77,
          initialDocumentName: 'رخصة القيادة',
          updateRequestReason: 'الصورة غير واضحة',
        );
        expect(screen.initialDocumentId, equals(77));

        // 2) Local notification tap in foreground also routes to the same handler
        await fakePlugin.simulateTap(
          payload: jsonEncode({
            'type': 'document_update_requested',
            'document_id': 77,
            'document_name': 'رخصة القيادة',
            'reason': 'الصورة غير واضحة',
          }),
        );
        expect(navigatedDocEvents.length, equals(2));
        expect(navigatedDocEvents.last['document_id'], equals(77));
      },
    );

    test(
      '7. Logout cancels all readiness and movement alarms',
      () async {
        serverTripsPayload = [
          _tripJson(id: 950, plannedDate: '2026-11-25', startTime: '08:00:00'),
          _tripJson(id: 951, plannedDate: '2026-11-25', startTime: '09:30:00'),
        ];
        await vm.getDriverTripsEndpoint();

        expect(alarmService.scheduledNotificationIdsByTrip.containsKey(950), isTrue);
        expect(alarmService.scheduledNotificationIdsByTrip.containsKey(951), isTrue);
        expect(fakePlugin.activeScheduled.length, equals(8));

        await vm.signOut();

        expect(alarmService.scheduledNotificationIdsByTrip, isEmpty);
        expect(fakePlugin.activeScheduled, isEmpty);
        expect(
          fakePlugin.cancelledIds,
          containsAll([9501, 9502, 9503, 9505, 9511, 9512, 9513, 9515]),
        );
      },
    );

    test(
      '8. [R1] Stored cold-start launch response with action_ready delivered after setApiService sends one confirmed call; delivered twice sends still one call; not logged in sends zero calls',
      () async {
        serverTripsPayload = [
          _tripJson(id: 960, plannedDate: '2026-11-25', startTime: '08:00:00'),
        ];
        await vm.getDriverTripsEndpoint();

        // A) Not logged in -> launch response is dropped and zero API calls are made
        alarmService.clearAuth();
        alarmService.storePendingLaunchResponse(
          const NotificationResponse(
            notificationResponseType:
                NotificationResponseType.selectedNotificationAction,
            actionId: 'action_ready',
            payload: 'readiness_t60:960',
          ),
        );
        final handledWhenLoggedOut = await alarmService
            .consumeAndHandlePendingLaunchResponse(isLoggedIn: false);
        expect(handledWhenLoggedOut, isFalse);
        expect(alarmService.pendingLaunchResponse, isNull);
        expect(readinessApiCalls, isEmpty);

        // Calling consume again after drop -> still zero calls
        alarmService.setApiService(allApis, vm.apiToken!, driverId: 50);
        final handledAfterDrop = await alarmService
            .consumeAndHandlePendingLaunchResponse(isLoggedIn: true);
        expect(handledAfterDrop, isFalse);
        expect(readinessApiCalls, isEmpty);

        // B) Logged in -> stored launch response delivered after setApiService sends 1 confirmed call
        alarmService.storePendingLaunchResponse(
          const NotificationResponse(
            notificationResponseType:
                NotificationResponseType.selectedNotificationAction,
            actionId: 'action_ready',
            payload: 'readiness_t60:960',
          ),
        );
        final handledFirst = await alarmService
            .consumeAndHandlePendingLaunchResponse(isLoggedIn: true);
        expect(handledFirst, isTrue);
        expect(readinessApiCalls.length, equals(1));
        expect(readinessApiCalls.first['planned_trip_id'], equals(960));
        expect(readinessApiCalls.first['status'], equals('confirmed'));
        expect(fakePlugin.activeScheduled.containsKey(9601), isFalse);
        expect(fakePlugin.activeScheduled.containsKey(9602), isFalse);
        expect(fakePlugin.activeScheduled.containsKey(9603), isFalse);

        // Delivered twice -> still one call
        final handledSecond = await alarmService
            .consumeAndHandlePendingLaunchResponse(isLoggedIn: true);
        expect(handledSecond, isFalse);
        expect(readinessApiCalls.length, equals(1));
      },
    );

    test(
      '9. [R2] Schedule trip X, simulate app restart (resetForTesting keeping prefs) -> cancelAllAlarms() cancels ids X*10+{1,2,3,5} and removes all readiness prefs keys',
      () async {
        serverTripsPayload = [
          _tripJson(id: 970, plannedDate: '2026-11-25', startTime: '08:00:00'),
        ];
        await vm.getDriverTripsEndpoint();
        expect(
          fakePlugin.activeScheduled.keys,
          containsAll([9701, 9702, 9703, 9705]),
        );

        final prefsBefore = await SharedPreferences.getInstance();
        expect(
          prefsBefore.getStringList('beepgo_trip_readiness_tracked_ids'),
          contains('970'),
        );
        expect(
          prefsBefore.getString('beepgo_trip_readiness_state_970'),
          isNotNull,
        );

        // Simulate app restart: clear in-memory maps while keeping SharedPreferences
        await alarmService.resetForTesting(keepPrefs: true);
        alarmService.clock = () => fakeNow;
        await alarmService.initialize(
          plugin: fakePlugin,
          forceReinitialize: true,
        );
        expect(alarmService.scheduledNotificationIdsByTrip, isEmpty);

        // Now call cancelAllAlarms() after restart
        fakePlugin.cancelledIds.clear();
        await alarmService.cancelAllAlarms();

        expect(
          fakePlugin.cancelledIds,
          containsAll([9701, 9702, 9703, 9705]),
        );
        expect(fakePlugin.activeScheduled, isEmpty);

        final prefsAfter = await SharedPreferences.getInstance();
        expect(
          prefsAfter.getStringList('beepgo_trip_readiness_tracked_ids'),
          isNull,
        );
        expect(
          prefsAfter.getString('beepgo_trip_readiness_state_970'),
          isNull,
        );
        expect(
          prefsAfter
              .getKeys()
              .where((k) => k.startsWith('beepgo_trip_readiness_')),
          isEmpty,
        );
      },
    );

    test(
      '10. [R2] After simulated app restart, syncAlarmsForTrips([]) cancels persisted trip X',
      () async {
        serverTripsPayload = [
          _tripJson(id: 975, plannedDate: '2026-11-25', startTime: '08:00:00'),
        ];
        await vm.getDriverTripsEndpoint();
        expect(
          fakePlugin.activeScheduled.keys,
          containsAll([9751, 9752, 9753, 9755]),
        );

        // Simulate app restart keeping SharedPreferences
        await alarmService.resetForTesting(keepPrefs: true);
        alarmService.clock = () => fakeNow;
        await alarmService.initialize(
          plugin: fakePlugin,
          forceReinitialize: true,
        );
        alarmService.setApiService(allApis, vm.apiToken!, driverId: 50);
        expect(alarmService.scheduledNotificationIdsByTrip, isEmpty);

        // Sync with empty trip list after restart -> must cancel trip #975 alarms
        fakePlugin.cancelledIds.clear();
        await alarmService.syncAlarmsForTrips([]);

        expect(
          fakePlugin.cancelledIds,
          containsAll([9751, 9752, 9753, 9755]),
        );
        expect(fakePlugin.activeScheduled, isEmpty);
        final prefsAfter = await SharedPreferences.getInstance();
        expect(
          prefsAfter.getString('beepgo_trip_readiness_state_975'),
          isNull,
        );
      },
    );

    test(
      '11. [R3] respondReadiness(confirmed) with failing API saves confirmed + sync_pending true; next sync retries once; success clears sync_pending; no_response is never sent',
      () async {
        final trip980 = Trip.fromJson(
          _tripJson(id: 980, plannedDate: '2026-11-25', startTime: '08:00:00'),
        );
        serverTripsPayload = [
          _tripJson(id: 980, plannedDate: '2026-11-25', startTime: '08:00:00'),
        ];
        await vm.getDriverTripsEndpoint();

        // 1) Make API fail (offline / 500) when captain confirms at 07:01
        fakeNow = DateTime(2026, 11, 25, 7, 1, 0);
        failReadinessEndpoint = true;

        final okFirst = await alarmService.respondReadiness(980, 'confirmed');
        expect(okFirst, isFalse);
        expect(readinessApiCalls.length, equals(1));

        // Local state is 'confirmed' with sync_pending == true
        expect(
          await alarmService.getRecordedReadinessStatus(980),
          equals('confirmed'),
        );
        expect(await alarmService.isReadinessSyncPending(980), isTrue);

        // 2) Advance past T-60+6m (07:06) while still offline -> no_response must NEVER be sent
        fakeNow = DateTime(2026, 11, 25, 7, 7, 0);
        await alarmService.checkAndReportOverdueNoResponses(trips: [trip980]);
        expect(
          readinessApiCalls.where((c) => c['status'] == 'no_response'),
          isEmpty,
        );

        // 3) Network recovers -> next syncAlarmsForTrips retries once and clears sync_pending
        failReadinessEndpoint = false;
        await alarmService.syncAlarmsForTrips([trip980]);

        expect(readinessApiCalls.length, equals(2));
        expect(readinessApiCalls.last['planned_trip_id'], equals(980));
        expect(readinessApiCalls.last['status'], equals('confirmed'));
        expect(await alarmService.isReadinessSyncPending(980), isFalse);
        expect(
          readinessApiCalls.where((c) => c['status'] == 'no_response'),
          isEmpty,
        );

        // 4) Subsequent sync does NOT retry again once sync_pending is false
        await alarmService.syncAlarmsForTrips([trip980]);
        expect(readinessApiCalls.length, equals(2));

        // 5) Also verify HTTP 409 / 422 "already recorded" clears sync_pending
        final trip981 = Trip.fromJson(
          _tripJson(id: 981, plannedDate: '2026-11-25', startTime: '09:00:00'),
        );
        await alarmService.scheduleTripAlarms(trip981);
        failReadinessEndpoint = true;
        await alarmService.respondReadiness(
          981,
          'declined',
          reason: 'ظرف طارئ',
        );
        expect(await alarmService.isReadinessSyncPending(981), isTrue);

        failReadinessEndpoint = false;
        customReadinessStatusCode = 409;
        customReadinessErrorBody = {
          'message': 'تم تسجيل حالة الجاهزية مسبقاً.',
        };
        await alarmService.retryPendingReadinessSyncs(trips: [trip981]);
        expect(await alarmService.isReadinessSyncPending(981), isFalse);
      },
    );

    test(
      '12. [R4] Background trip_rescheduled path cancels trip X alarm IDs and clears its readiness state',
      () async {
        serverTripsPayload = [
          _tripJson(id: 985, plannedDate: '2026-11-25', startTime: '08:00:00'),
        ];
        await vm.getDriverTripsEndpoint();
        expect(
          fakePlugin.activeScheduled.keys,
          containsAll([9851, 9852, 9853, 9855]),
        );
        expect(
          await alarmService.getRecordedReadinessStatus(985),
          equals('pending'),
        );

        // Background handler calls cancelTripAlarms / handleTripPushEvent('trip_rescheduled', 985) without updatedTrip
        fakePlugin.cancelledIds.clear();
        await alarmService.handleTripPushEvent('trip_rescheduled', 985);

        expect(
          fakePlugin.cancelledIds,
          containsAll([9851, 9852, 9853, 9855]),
        );
        expect(fakePlugin.activeScheduled, isEmpty);
        expect(
          alarmService.scheduledNotificationIdsByTrip.containsKey(985),
          isFalse,
        );
        expect(await alarmService.getRecordedReadinessStatus(985), isNull);
      },
    );

    test(
      '13. [R5] Foreground document_update_requested push refreshes data without calling navigation callback; opened/initial paths navigate',
      () async {
        final navigatedDocIds = <int?>[];
        alarmService.onDocumentUpdateFromNotificationRequested =
            (int? docId, String? docName, String? reason) {
          navigatedDocIds.add(docId);
        };

        // 1) Foreground push path (navigate: false) -> refreshes driver data, does NOT navigate
        await vm.onDocumentUpdateRequestedPushReceived(
          {
            'type': 'document_update_requested',
            'document_id': '77',
            'document_name': 'رخصة القيادة',
            'reason': 'الصورة غير واضحة',
          },
          navigate: false,
        );
        expect(getDriverDataApiCalls, equals(1));
        expect(navigatedDocIds, isEmpty);

        // 2) Opened / initial push path (navigate: true default) -> refreshes driver data AND navigates
        await vm.onDocumentUpdateRequestedPushReceived({
          'type': 'document_update_requested',
          'document_id': '77',
          'document_name': 'رخصة القيادة',
          'reason': 'الصورة غير واضحة',
        });
        expect(getDriverDataApiCalls, equals(2));
        expect(navigatedDocIds, equals([77]));
      },
    );

    test(
      '14. [R6] Empty actionId (body tap) on readiness_t60:X cancels no rings, sends no API call, and fires readiness-choice callback',
      () async {
        serverTripsPayload = [
          _tripJson(id: 990, plannedDate: '2026-11-25', startTime: '08:00:00'),
        ];
        await vm.getDriverTripsEndpoint();

        final choiceRequestedForTrips = <int>[];
        final declineRequestedForTrips = <int>[];
        alarmService.onReadinessChoiceRequested = (int tripId) {
          choiceRequestedForTrips.add(tripId);
        };
        alarmService.onDeclineReasonRequested = (int tripId) {
          declineRequestedForTrips.add(tripId);
        };

        fakePlugin.cancelledIds.clear();

        // Simulate tapping the notification body (actionId is null / empty)
        await fakePlugin.simulateTap(
          payload: 'readiness_t60:990',
          actionId: null,
        );

        // Must fire readiness-choice callback, NOT decline callback
        expect(choiceRequestedForTrips, equals([990]));
        expect(declineRequestedForTrips, isEmpty);

        // Must send no API call and cancel no rings; status stays pending
        expect(readinessApiCalls, isEmpty);
        expect(fakePlugin.cancelledIds, isEmpty);
        expect(
          fakePlugin.activeScheduled.keys,
          containsAll([9901, 9902, 9903, 9905]),
        );
        expect(
          await alarmService.getRecordedReadinessStatus(990),
          equals('pending'),
        );
      },
    );
    test(
      '15. [Trial] Trip moved later after it was first seen (04:50 -> 16:50): no_response follows the NEW time, never the old one',
      () async {
        // First seen at 04:50 -> its old no_response cutoff would be 03:56
        serverTripsPayload = [
          _tripJson(id: 995, plannedDate: '2026-11-25', startTime: '04:50:00'),
        ];
        fakeNow = DateTime(2026, 11, 25, 2, 0, 0);
        await vm.getDriverTripsEndpoint();
        await vm.onAppResumed();

        // Operations moves the trip to 16:50 before the old readiness time
        serverTripsPayload = [
          _tripJson(id: 995, plannedDate: '2026-11-25', startTime: '16:50:00'),
        ];
        await vm.getDriverTripsEndpoint();

        // 04:00 is past the old cutoff (03:56) but hours before the new rings (15:50)
        fakeNow = DateTime(2026, 11, 25, 4, 0, 0);
        await vm.onAppResumed();
        expect(
          readinessApiCalls.where((c) => c['status'] == 'no_response'),
          isEmpty,
        );

        // After the new rings (cutoff 15:56) it is reported once
        fakeNow = DateTime(2026, 11, 25, 15, 57, 0);
        await vm.onAppResumed();
        expect(
          readinessApiCalls.where((c) => c['status'] == 'no_response').length,
          equals(1),
        );
      },
    );
  });
}
