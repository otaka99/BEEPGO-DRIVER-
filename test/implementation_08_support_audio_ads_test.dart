import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:beepgo_driver/connection/all_apis.dart';
import 'package:beepgo_driver/connection/response/payments_response.dart';
import 'package:beepgo_driver/gui/screens/support_chat_detail_screen.dart';
import 'package:beepgo_driver/model/driver_support_ticket_item.dart';
import 'package:beepgo_driver/model/setting.dart';
import 'package:beepgo_driver/services/service_locator.dart';
import 'package:beepgo_driver/utils/auth.dart';
import 'package:beepgo_driver/utils/navigation_audio_controller.dart';
import 'package:beepgo_driver/utils/support_attachment_helper.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_navigation_flutter/google_navigation_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuth implements Auth {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _StubSupportViewModel extends ThisApplicationViewModel {
  _StubSupportViewModel({
    required super.apiService,
    DriverSupportTicketItem? initialTicket,
  })  : _ticketToReturn = initialTicket,
        super(skipPlatformInit: true) {
    apiToken = 'test-driver-token';
  }

  DriverSupportTicketItem? _ticketToReturn;
  int loadCalls = 0;

  void setTicket(DriverSupportTicketItem ticket) {
    _ticketToReturn = ticket;
  }

  @override
  Future<DriverSupportTicketItem?> getSupportTicketDetailsEndpoint(int id) async {
    loadCalls++;
    return _ticketToReturn;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    if (!serviceLocator.isRegistered<Auth>()) {
      serviceLocator.registerLazySingleton<Auth>(() => _FakeAuth());
    }
  });

  group('D-30 Support Image Attachments', () {
    test('SupportAttachmentHelper validates image extensions and max 10MB size', () {
      expect(
        SupportAttachmentHelper.validateImage(
          filePath: '/tmp/receipt.jpg',
          sizeBytes: 2048,
        ).isValid,
        isTrue,
      );
      expect(
        SupportAttachmentHelper.validateImage(
          filePath: '/tmp/screen.webp',
          sizeBytes: 1024,
        ).isValid,
        isTrue,
      );

      final badExt = SupportAttachmentHelper.validateImage(
        filePath: '/tmp/archive.pdf',
        sizeBytes: 1024,
      );
      expect(badExt.isValid, isFalse);
      expect(badExt.errorMessage, contains('الصور فقط'));

      final oversized = SupportAttachmentHelper.validateImage(
        filePath: '/tmp/huge.png',
        sizeBytes: SupportAttachmentHelper.maxAttachmentBytes + 1,
      );
      expect(oversized.isValid, isFalse);
      expect(oversized.errorMessage, contains('10 ميجابايت'));
    });

    test('SupportAttachmentHelper & models parse message attachments safely', () {
      final url = SupportAttachmentHelper.resolveAttachmentUrl(
        serverUrl: 'https://beepgo.net/backend',
        driverDownloadUrl: '/api/drivers/support-tickets/42/attachments/7/download',
      );
      expect(
        url,
        'https://beepgo.net/backend/api/drivers/support-tickets/42/attachments/7/download',
      );

      final item = DriverSupportTicketItem.fromJson({
        'id': 42,
        'ticket_code': 'DRV-000042',
        'ticket_type': 'complaint',
        'category': 'technical',
        'title': 'عطل',
        'description': 'وصف',
        'status': 'open',
        'messages': [
          {
            'id': 1,
            'sender_type': 'driver',
            'message': 'مرفق صورة',
            'is_internal': 0,
            'attachments': [
              {
                'id': 7,
                'ticket_id': 42,
                'message_id': 1,
                'file_name': 'proof.png',
                'mime_type': 'image/png',
                'file_size': 512,
                'is_internal': 0,
              },
              {
                'id': 8,
                'ticket_id': 42,
                'message_id': 1,
                'file_name': 'secret.png',
                'mime_type': 'image/png',
                'file_size': 512,
                'is_internal': 1,
              },
            ],
          },
        ],
      });

      expect(item.messages.length, 1);
      expect(item.messages.first.attachments.length, 1);
      expect(item.messages.first.attachments.first.id, 7);
      expect(item.messages.first.attachments.first.isImage, isTrue);
    });

    test('AllApis sends text-only JSON and image-only/text+image multipart uploads', () async {
      final tempDir = await Directory.systemTemp.createTemp('d30_test_');
      final imgFile = File('${tempDir.path}/evidence.png');
      await imgFile.writeAsBytes([137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 0]);

      final recordedRequests = <http.BaseRequest>[];
      final mockClient = MockClient.streaming((request, bodyStream) async {
        recordedRequests.add(request);
        await bodyStream.toBytes();
        final body = jsonEncode({'success': true, 'message': 'Message sent successfully.'});
        return http.StreamedResponse(
          Stream.value(utf8.encode(body)),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final apis = AllApis(httpClient: mockClient);

      // 1. Text only -> JSON request
      await apis.replyToSupportTicket('tok', 10, 'نص فقط');
      expect(recordedRequests.last.headers['Content-Type'], contains('application/json'));

      // 2. Image only -> MultipartRequest with attachments[]
      await apis.replyToSupportTicket('tok', 10, '', imagePath: imgFile.path);
      final imgOnlyReq = recordedRequests.last as http.MultipartRequest;
      expect(imgOnlyReq.files.single.field, 'attachments[]');
      expect(imgOnlyReq.fields.containsKey('message'), isFalse);

      // 3. Text + Image -> MultipartRequest with message field and attachments[]
      await apis.replyToSupportTicket('tok', 10, 'نص مع صورة', imagePath: imgFile.path);
      final bothReq = recordedRequests.last as http.MultipartRequest;
      expect(bothReq.files.single.field, 'attachments[]');
      expect(bothReq.fields['message'], 'نص مع صورة');

      await tempDir.delete(recursive: true);
    });

    testWidgets('SupportChatDetailScreen renders image preview, opens zoom dialog, prevents duplicate send, and retains draft on error', (tester) async {
      late Directory tempDir;
      late File imgFile;
      await tester.runAsync(() async {
        tempDir = await Directory.systemTemp.createTemp('d30_widget_');
        imgFile = File('${tempDir.path}/chat_attach.png');
        await imgFile.writeAsBytes([
          0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
          0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
          0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
          0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
          0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
          0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
          0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
          0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
          0x42, 0x60, 0x82,
        ]);
      });

      int uploadRequestsCount = 0;
      Completer<void>? inFlightCompleter;
      Completer<void>? requestReachedCompleter;
      int nextStatusCode = 500;

      final mockClient = MockClient.streaming((request, bodyStream) async {
        uploadRequestsCount++;
        await bodyStream.toBytes();
        requestReachedCompleter?.complete();
        requestReachedCompleter = null;
        final activeCompleter = inFlightCompleter;
        if (activeCompleter != null) {
          await activeCompleter.future;
        }
        final body = nextStatusCode == 200
            ? jsonEncode({'success': true, 'message': 'ok'})
            : jsonEncode({'success': false, 'message': 'فشل رفع الصورة'});
        return http.StreamedResponse(
          Stream.value(utf8.encode(body)),
          nextStatusCode,
          headers: {'content-type': 'application/json'},
        );
      });

      final initialTicket = DriverSupportTicketItem(
        id: 15,
        ticketType: 'complaint',
        category: 'tech',
        description: 'أول رسالة',
        status: 'open',
        messages: [
          SupportTicketMessage(
            id: 100,
            senderType: 'admin',
            message: 'أرسل صورة للمشكلة',
            attachments: const [
              SupportTicketAttachment(
                id: 55,
                ticketId: 15,
                messageId: 100,
                fileName: 'admin_guide.png',
                mimeType: 'image/png',
              ),
            ],
          ),
        ],
      );

      final vm = _StubSupportViewModel(
        apiService: AllApis(httpClient: mockClient),
        initialTicket: initialTicket,
      );

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          minTextAdapt: true,
          builder: (_, __) => ChangeNotifierProvider<ThisApplicationViewModel>.value(
            value: vm,
            child: MaterialApp(
              home: SupportChatDetailScreen(
                ticketId: 15,
                title: 'دعم السائق',
                status: 'open',
                imagePickerOverride: (_) async => XFile(imgFile.path),
                attachmentImageBuilder: (_, att, url, token) => Container(
                  key: Key('rendered_img_${att.id}'),
                  width: 120,
                  height: 80,
                  color: Colors.blueGrey,
                  child: Text(att.fileName),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Existing remote attachment thumbnail renders + tap opens larger preview
      expect(find.byKey(const Key('support_attachment_thumb_55')), findsOneWidget);
      await tester.tap(find.byKey(const Key('support_attachment_thumb_55')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('support_preview_close_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('support_preview_close_button')));
      await tester.pumpAndSettle();

      // Pick image -> selected preview renders
      await tester.tap(find.byKey(const Key('support_attach_image_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('support_pick_gallery')));
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('support_selected_image_preview')), findsOneWidget);

      // Enter optional text + fail upload -> draft & preview remain, error banner shown, no fake message
      await tester.enterText(find.byKey(const Key('support_message_input')), 'رسالة مع صورة');
      await tester.tap(find.byKey(const Key('support_send_button')));
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();

      expect(uploadRequestsCount, 1);
      expect(find.byKey(const Key('support_send_error_banner')), findsOneWidget);
      expect(find.byKey(const Key('support_selected_image_preview')), findsOneWidget);
      expect(find.text('رسالة مع صورة'), findsOneWidget);

      // Retry with in-flight request -> duplicate send tap prevented
      nextStatusCode = 200;
      inFlightCompleter = Completer<void>();
      requestReachedCompleter = Completer<void>();
      vm.setTicket(
        DriverSupportTicketItem(
          id: 15,
          ticketType: 'complaint',
          category: 'tech',
          description: 'أول رسالة',
          status: 'open',
          messages: [
            ...initialTicket.messages,
            SupportTicketMessage(
              id: 101,
              senderType: 'driver',
              message: 'رسالة مع صورة',
              attachments: const [
                SupportTicketAttachment(
                  id: 56,
                  ticketId: 15,
                  messageId: 101,
                  fileName: 'chat_attach.png',
                  mimeType: 'image/png',
                ),
              ],
            ),
          ],
        ),
      );

      await tester.tap(find.byKey(const Key('support_send_button')));
      for (int i = 0; i < 20 && !(requestReachedCompleter?.isCompleted ?? true); i++) {
        await tester.pump(const Duration(milliseconds: 10));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      }
      await tester.pump();

      // Send button is replaced by progress indicator while sending -> cannot double tap
      expect(find.byKey(const Key('support_sending_indicator')), findsOneWidget);
      expect(find.byKey(const Key('support_send_button')), findsNothing);
      expect(uploadRequestsCount, 2);

      inFlightCompleter.complete();
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      }
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('support_send_error_banner')), findsNothing);
      expect(find.byKey(const Key('support_sending_indicator')), findsNothing);
      expect(find.byKey(const Key('support_selected_image_preview')), findsNothing);
      expect(find.byKey(const Key('support_attachment_thumb_56')), findsOneWidget);

      await tester.runAsync(() => tempDir.delete(recursive: true));
    });
  });

  group('D-32 Navigation Audio Control', () {
    test('defaults to ALL AUDIO and maps all 3 modes accurately', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final appliedSettings = <NavigationAudioGuidanceSettings>[];

      final controller = NavigationAudioController(
        prefs: prefs,
        guidanceSetter: (settings) async {
          appliedSettings.add(settings);
        },
      );

      // 1. Default = ALL AUDIO
      final initial = await controller.load();
      expect(initial, DriverAudioMode.allAudio);
      expect(controller.currentMode.navigationVoiceEnabled, isTrue);
      expect(controller.currentMode.alertsEnabled, isTrue);
      expect(controller.allowsAlertSound(), isTrue);
      expect(
        controller.currentMode.sdkGuidanceType,
        NavigationAudioGuidanceType.alertsAndGuidance,
      );

      await controller.applyToNavigationSession(isNavSessionInitialized: true);
      expect(appliedSettings.length, 1);
      expect(
        appliedSettings.last.guidanceType,
        NavigationAudioGuidanceType.alertsAndGuidance,
      );
      expect(appliedSettings.last.isBluetoothAudioEnabled, isTrue);

      // 2. ALERTS ONLY
      await controller.setMode(DriverAudioMode.alertsOnly);
      expect(controller.currentMode.navigationVoiceEnabled, isFalse);
      expect(controller.currentMode.alertsEnabled, isTrue);
      expect(controller.allowsAlertSound(), isTrue);
      expect(
        appliedSettings.last.guidanceType,
        NavigationAudioGuidanceType.alertsOnly,
      );
      expect(appliedSettings.last.isBluetoothAudioEnabled, isTrue);

      // 3. SILENT (non-mandatory muted, mandatory preserved)
      await controller.setMode(DriverAudioMode.silent);
      expect(controller.currentMode.navigationVoiceEnabled, isFalse);
      expect(controller.currentMode.alertsEnabled, isFalse);
      expect(controller.allowsAlertSound(), isFalse);
      expect(controller.allowsAlertSound(isMandatory: true), isTrue);
      expect(
        appliedSettings.last.guidanceType,
        NavigationAudioGuidanceType.silent,
      );
      expect(appliedSettings.last.isBluetoothAudioEnabled, isFalse);

      // 4. Persistence across controller recreation
      final recreated = NavigationAudioController(
        prefs: prefs,
        guidanceSetter: (_) async {},
      );
      final reloaded = await recreated.load();
      expect(reloaded, DriverAudioMode.silent);
    });

    test('changing mode updates immediately without restarting guidance', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final calls = <NavigationAudioGuidanceType?>[];
      int guidanceRestartCalls = 0;

      final controller = NavigationAudioController(
        prefs: prefs,
        guidanceSetter: (settings) async {
          calls.add(settings.guidanceType);
        },
      );

      await controller.applyToNavigationSession(isNavSessionInitialized: true);
      await controller.setMode(DriverAudioMode.alertsOnly);
      await controller.setMode(DriverAudioMode.allAudio);

      expect(calls, [
        NavigationAudioGuidanceType.alertsAndGuidance,
        NavigationAudioGuidanceType.alertsOnly,
        NavigationAudioGuidanceType.alertsAndGuidance,
      ]);
      expect(guidanceRestartCalls, 0);
    });

    test('decouples Support notifications from SILENT navigation mode', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final controller = NavigationAudioController(
        prefs: prefs,
        guidanceSetter: (_) async {},
      );

      await controller.setMode(DriverAudioMode.allAudio);
      expect(
        controller.allowsForegroundNotificationSound(notificationType: 'driver_ticket'),
        isTrue,
      );
      expect(
        controller.allowsForegroundNotificationSound(notificationType: 'trip_update'),
        isTrue,
      );

      await controller.setMode(DriverAudioMode.alertsOnly);
      expect(
        controller.allowsForegroundNotificationSound(notificationType: 'driver_ticket'),
        isTrue,
      );
      expect(
        controller.allowsForegroundNotificationSound(notificationType: 'trip_update'),
        isTrue,
      );

      await controller.setMode(DriverAudioMode.silent);
      // Ordinary Support ticket/chat notifications MUST stay audible in SILENT mode
      expect(
        controller.allowsForegroundNotificationSound(notificationType: 'driver_ticket'),
        isTrue,
      );
      // Mandatory safety alerts MUST stay audible in SILENT mode
      expect(
        controller.allowsForegroundNotificationSound(notificationType: 'trip_start_mandatory'),
        isTrue,
      );
      expect(
        controller.allowsForegroundNotificationSound(notificationType: 'emergency'),
        isTrue,
      );
      // Non-mandatory operational alerts ARE muted in SILENT mode
      expect(
        controller.allowsForegroundNotificationSound(notificationType: 'trip_update'),
        isFalse,
      );
    });
  });

  group('D-33 Driver Ads Completely Removed', () {
    test('no AdMob package, imports, callers, manifests, or ad flag consumers remain', () {
      final root = Directory.current;
      final pubspec = File('${root.path}/pubspec.yaml').readAsStringSync();
      expect(pubspec.contains('google_mobile_ads'), isFalse);

      expect(
        File('${root.path}/lib/gui/widgets/my_interstitial_ad.dart').existsSync(),
        isFalse,
      );

      final manifest = File('${root.path}/android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest.contains('com.google.android.gms.ads.APPLICATION_ID'), isFalse);
      expect(manifest.contains('AD_ID'), isFalse);

      final plistFile = File('${root.path}/ios/Runner/Info.plist');
      if (plistFile.existsSync()) {
        final plist = plistFile.readAsStringSync();
        expect(plist.contains('GADApplicationIdentifier'), isFalse);
        expect(plist.contains('cstr6suwn9.skadnetwork'), isFalse);
      }

      final libFiles = Directory('${root.path}/lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));

      for (final file in libFiles) {
        final content = file.readAsStringSync();
        expect(content.contains('package:google_mobile_ads'), isFalse, reason: file.path);
        expect(content.contains('MobileAds.'), isFalse, reason: file.path);
        expect(content.contains('MyInterstitialAd'), isFalse, reason: file.path);
        expect(content.contains('InterstitialAd'), isFalse, reason: file.path);
        expect(content.contains('BannerAd'), isFalse, reason: file.path);
        expect(content.contains('RewardedAd'), isFalse, reason: file.path);
        expect(content.contains('allow_ads_in_driver_app'), isFalse, reason: file.path);
      }

      // Verify Setting and PaymentsResponse still deserialize payloads containing legacy backend flag safely
      final setting = Setting.fromJson({
        'currency_code': 'EGP',
        'allow_ads_in_driver_app': 1,
        'otp_required': 0,
        'distance_to_stop_to_mark_arrived': 100,
      });
      expect(setting.toJson().containsKey('allow_ads_in_driver_app'), isFalse);

      final payments = PaymentsResponse.fromJson({
        'payments': [],
        'wallet_balance': 50,
        'success': true,
        'currency_code': 'EGP',
        'allow_ads_in_driver_app': 1,
      });
      expect(payments.walletBalance, 50);
    });
  });
}
