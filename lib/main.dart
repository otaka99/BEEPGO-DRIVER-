import 'dart:convert';
import 'dart:io';
import 'package:animated_splash_screen/animated_splash_screen.dart';
import 'package:ezbusdriver/gui/screens/current_trip_screen.dart';
import 'package:ezbusdriver/gui/screens/driver_information_entry_screen.dart';
import 'package:ezbusdriver/gui/screens/driver_under_review_screen.dart';
import 'package:ezbusdriver/gui/screens/my_data_screen.dart';
import 'package:ezbusdriver/gui/screens/services_screen.dart';
import 'package:ezbusdriver/model/trip.dart';
import 'package:ezbusdriver/services/trip_readiness_alarm_service.dart';
import 'package:ezbusdriver/utils/config.dart';
import 'package:ezbusdriver/widgets.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart' hide Config;

import 'firebase_options.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:ezbusdriver/gui/screens/notifications_screen.dart';
import 'package:ezbusdriver/gui/screens/support_chat_detail_screen.dart';
import 'package:ezbusdriver/services/service_locator.dart';
import 'package:ezbusdriver/utils/app_theme.dart';
import 'package:ezbusdriver/utils/navigation_audio_controller.dart';
import 'package:ezbusdriver/utils/size_config.dart';
import 'package:ezbusdriver/utils/time_utils.dart';
import 'package:ezbusdriver/view_models/this_application_view_model.dart';
import 'package:ezbusdriver/gui/screens/more_screen.dart';
import 'package:ezbusdriver/gui/screens/weekly_schedule_screen.dart';
import 'package:overlay_support/overlay_support.dart';
import 'package:provider/provider.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'gui/languages/l10n/app_localizations.dart';
import 'gui/languages/language_constants.dart';
import 'gui/screens/home_screen.dart';
import 'gui/screens/sign_in_screen.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'model/push_notification.dart';

void showNotification(PushNotification notification) {
  showSimpleNotification(
    Text(
      notification.title!,
      style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: AppTheme.colorSecondary),
    ),
    subtitle: Text(
      notification.body!,
      style: const TextStyle(fontSize: 14, color: AppTheme.darkGrey),
    ),
    background: Colors.white,
    leading: const ClipRRect(
      borderRadius: BorderRadius.all(Radius.circular(20)),
      child: CircleAvatar(
        backgroundImage: AssetImage("assets/images/notification.png"),
        backgroundColor: AppTheme.lightGrey,
      ),
    ),
    duration: const Duration(seconds: 4),
  );

  ThisApplicationViewModel thisAppModel =
  serviceLocator<ThisApplicationViewModel>();
  thisAppModel.addNewUnseenNotification(notification);
}

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

const AndroidNotificationChannel beepgoSupportChannel = AndroidNotificationChannel(
  'beepgo_support_v1',
  'BeepGo Driver Support Notifications',
  description: 'إشعارات الدعم والتذاكر للكباتن',
  importance: Importance.max,
  playSound: true,
  sound: RawResourceAndroidNotificationSound('beepgo_notification'),
);

const AndroidNotificationChannel beepgoSupportSilentChannel = AndroidNotificationChannel(
  'beepgo_support_silent_v1',
  'BeepGo Driver Silent Operational Alerts',
  description: 'تنبيهات تشغيلية صامتة أثناء وضع صامت للملاحة',
  importance: Importance.defaultImportance,
  playSound: false,
);

/////////////////////////////////////////////////////////////////
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  if (kDebugMode) {
    print("Handling a background message: ${message.data["body"]}");
  }

  const AndroidNotificationDetails androidPlatformChannelSpecifics =
  AndroidNotificationDetails(
    'beepgo_support_v1', 'BeepGo Driver Support Notifications',
    channelDescription: 'إشعارات الدعم والتذاكر للكباتن',
    icon: '@drawable/ic_stat_ic_notification',
    importance: Importance.max,
    priority: Priority.high,
    playSound: true,
    sound: RawResourceAndroidNotificationSound('beepgo_notification'),
  );


  const NotificationDetails platformChannelSpecifics =
  NotificationDetails(android: androidPlatformChannelSpecifics);
  await flutterLocalNotificationsPlugin.show(
    0,
    message.data["title"] ?? message.notification?.title,
    message.data["body"] ?? message.notification?.body,
    platformChannelSpecifics,
    payload: jsonEncode(message.data),
  );

  final bgPushType = message.data["type"]?.toString();
  if (bgPushType == "trip_cancelled" ||
      bgPushType == "trip_withdrawn" ||
      bgPushType == "trip_unassigned" ||
      bgPushType == "trip_rescheduled") {
    final rawTripId = message.data["planned_trip_id"];
    final parsedTripId =
        rawTripId != null ? int.tryParse(rawTripId.toString()) : null;
    if (parsedTripId != null) {
      if (bgPushType == "trip_rescheduled") {
        // R4: Cancel old T-60/T-15 alarms and clear readiness state; next foreground sync reschedules.
        await TripReadinessAlarmService().cancelTripAlarms(parsedTripId);
      } else {
        await TripReadinessAlarmService()
            .handleTripPushEvent(bgPushType!, parsedTripId);
      }
    }
  }
}

Future<void> setupTrustedCertificates() async {
  final data = await rootBundle.load('assets/ca/zerossl_rsa_dv_ssl_ca_2.crt');
  SecurityContext.defaultContext.setTrustedCertificatesBytes(
    data.buffer.asUint8List(),
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  TimeUtils.init();
  await initializeDateFormatting('ar', null);
  await setupTrustedCertificates();
  setupServiceLocator();
  await NavigationAudioController.instance.load();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  ///////////////////////////////////////////////////////////
  await TripReadinessAlarmService().initialize(
    plugin: flutterLocalNotificationsPlugin,
  );
  // R1: Capture cold-start notification launch details before UI mounts
  try {
    final NotificationAppLaunchDetails? launchDetails =
        await flutterLocalNotificationsPlugin.getNotificationAppLaunchDetails();
    if (launchDetails != null &&
        launchDetails.didNotificationLaunchApp &&
        launchDetails.notificationResponse != null) {
      TripReadinessAlarmService()
          .storePendingLaunchResponse(launchDetails.notificationResponse);
    }
  } catch (_) {}
  final androidNotifications = flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  await androidNotifications?.createNotificationChannel(beepgoSupportChannel);
  await androidNotifications?.createNotificationChannel(beepgoSupportSilentChannel);
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  FirebaseMessaging.instance.requestPermission();
  await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
    alert: true,
    badge: true,
    sound: true,
  );
  ///////////////////////////////////////////////////////////
  SystemChrome.setEnabledSystemUIMode(
    SystemUiMode.manual,
    overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom],
  );

  ThisApplicationViewModel thisAppModel =
  serviceLocator<ThisApplicationViewModel>();

  String? token = await FirebaseMessaging.instance.getToken();
  thisAppModel.firebaseToken = token!;

  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('google_fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['google_fonts'], license);
  });

  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp])
      .then((_) {
    runApp(ScreenUtilInit(
      designSize: const Size(1440/4, 3120/4),
      minTextAdapt: false,
      splitScreenMode: false,
      builder: (context, child) {
        return MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: thisAppModel),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData(
                fontFamily: GoogleFonts.cairo().fontFamily,
                textTheme: GoogleFonts.cairoTextTheme(),
                primaryTextTheme: GoogleFonts.cairoTextTheme(),
              ),
              home: const MyApp(),
            ));
      }
    ));
  });
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  MyAppState createState() => MyAppState();
}

class MyAppState extends State<MyApp> {
  ThisApplicationViewModel thisAppModel =
  serviceLocator<ThisApplicationViewModel>();

  Future<Widget> loadFromFuture() async {
    await Future.delayed(const Duration(milliseconds: 1000), () {
      // Do something
    });
    await thisAppModel.initPlatformState();
    await thisAppModel.isUserLoggedIn();
    await thisAppModel.getDriverDataFromServer();
    // thisAppModel.getUnSeenNotificationsEndpoint();
    return const MainApp();
  }

  @override
  Widget build(BuildContext context) {
    SizeConfig().init(context);
    return AnimatedSplashScreen.withScreenFunction(
      splash: getSplashScreen(),
      centered: true,
      splashIconSize: SizeConfig.screenHeight,
      screenFunction: () async{
        return loadFromFuture();
      },
    );
  }
}


class MainApp extends StatefulWidget {
  const MainApp({Key? key}) : super(key: key);

  @override
  State<MainApp> createState() => _MainAppState();

  static void setLocale(BuildContext context, Locale newLocale) {
    _MainAppState? state = context.findAncestorStateOfType<_MainAppState>();
    state?.setLocale(newLocale);
  }
  static bool isRtl(BuildContext context){
    return Directionality.of(context)==TextDirection.rtl;
  }
}
class _MainAppState extends State<MainApp> {
// class MainApp extends StatelessWidget {

  Locale? _locale;

  setLocale(Locale locale) {
    setState(() {
      _locale = locale;
    });
  }

  @override
  void initState() {
    getLocale().then((locale) {
      setState(() {
        if (kDebugMode) {
          print("locale ${locale.languageCode}");
        }
        _locale = locale;
      });
    });
    super.initState();
  }

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return OverlaySupport(
      child: MaterialApp(
          debugShowCheckedModeBanner: false,
          title: Config.systemName,
        theme: customizeAppTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: _locale,
        home: const MyHomePage(),
      ),
    );
  }

  customizeAppTheme() {
    return ThemeData(
      fontFamily: GoogleFonts.cairo().fontFamily,
      textTheme: GoogleFonts.cairoTextTheme(),
      primaryTextTheme: GoogleFonts.cairoTextTheme(),
      colorScheme: const ColorScheme.light().copyWith(
        primary: AppTheme.veryLightPrimary,
      ),
      dividerTheme: const DividerThemeData(
        color: AppTheme.lightGrey,
        thickness: 1,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        labelStyle: TextStyle(
          color: AppTheme.veryLightPrimary,
        ),
        hintStyle: TextStyle(
          color: AppTheme.veryLightPrimary,
        ),
        focusedBorder: UnderlineInputBorder(
          borderSide: BorderSide(
            color: AppTheme.veryLightPrimary,
          ),
        ),
        enabledBorder: UnderlineInputBorder(
          borderSide: BorderSide(
            color: AppTheme.veryLightPrimary,
          ),
        ),
      ),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({Key? key}) : super(key: key);

  @override
  MyHomePageState createState() => MyHomePageState();
}

class MyHomePageState extends State<MyHomePage> with WidgetsBindingObserver {
  FirebaseMessaging? _messaging;
  ThisApplicationViewModel thisAppModel =
  serviceLocator<ThisApplicationViewModel>();
  int notificationCounter = 1;

  final List<Widget> _children = [
    const HomeTab(),
    const WeeklyScheduleScreen(),
    const ServicesScreen(),
    const MoreScreen()
  ];
  final List<IconData> _tabIcons = [
    Icons.account_tree_outlined,
    Icons.credit_card,
    Icons.notifications,
    Icons.menu,
  ];
  PageController? _pageController;

  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _registerReadinessAlarmCallbacks();
    initAndRegisterNotification();
    _pageController = PageController();
    if (kDebugMode) {
      print("loading ...");
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      setState(() {
        _refreshData();
      });
      if (thisAppModel.isLoggedIn == true) {
        thisAppModel.checkLocationAndPermissionStatus(requestIfDenied: true);
      }
      // R1: Process cold-start notification response once callbacks & session are ready
      await TripReadinessAlarmService().consumeAndHandlePendingLaunchResponse(
        isLoggedIn: thisAppModel.isLoggedIn == true,
      );
      final pendingChoiceTripId =
          TripReadinessAlarmService().consumePendingReadinessChoiceTripId();
      if (pendingChoiceTripId != null) {
        _showReadinessChoiceDialog(pendingChoiceTripId);
      }
      final pendingDeclineTripId =
          TripReadinessAlarmService().consumePendingDeclineTripId();
      if (pendingDeclineTripId != null) {
        _showReadinessDeclineReasonSheet(pendingDeclineTripId);
      }
      final pendingMovementTripId =
          TripReadinessAlarmService().consumePendingMovementTripId();
      if (pendingMovementTripId != null) {
        _openTripForMovement(pendingMovementTripId);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _registerReadinessAlarmCallbacks() {
    final alarmService = TripReadinessAlarmService();
    alarmService.onDeclineReasonRequested = (int tripId) {
      if (!mounted) return;
      alarmService.consumePendingDeclineTripId();
      _showReadinessDeclineReasonSheet(tripId);
    };
    alarmService.onReadinessChoiceRequested = (int tripId) {
      if (!mounted) return;
      alarmService.consumePendingReadinessChoiceTripId();
      _showReadinessChoiceDialog(tripId);
    };
    alarmService.onOpenTripForMovementRequested = (int tripId) {
      if (!mounted) return;
      alarmService.consumePendingMovementTripId();
      _openTripForMovement(tripId);
    };
    alarmService.onDocumentUpdateFromNotificationRequested =
        (int? documentId, String? documentName, String? reason) {
      if (!mounted) return;
      thisAppModel.onDocumentUpdateRequestedPushReceived(
        {
          'document_id': documentId,
          'document_name': documentName,
          'reason': reason,
        },
        onNavigateToDocument: (docId, docName, r) {
          _openDocumentUpdateScreen(
            docId,
            documentName: docName,
            reason: r,
          );
        },
      );
    };
    alarmService.onAppNotificationResponse = (NotificationResponse response) {
      if (!mounted) return;
      _handleLocalAppNotificationTap(response);
    };
  }

  /// R6: Body tap on T-60 notification opens a two-button choice dialog («جاهز» / «مش هقدر»).
  /// If dismissed without selection, status stays pending and remaining rings stay scheduled.
  void _showReadinessChoiceDialog(int tripId) {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16.r),
            ),
            title: Text(
              'تأكيد الجاهزية — رحلة #$tripId',
              style: TextStyle(
                fontSize: 17.sp,
                fontWeight: FontWeight.bold,
                color: AppTheme.beepgoDarkNavy,
                fontFamily: 'Cairo',
              ),
            ),
            content: Text(
              'موعد انطلاق رحلتك خلال ساعة واحدة. هل أنت جاهز للتحرك؟',
              style: TextStyle(
                fontSize: 14.sp,
                color: AppTheme.beepgoDarkNavy,
                fontFamily: 'Cairo',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  _showReadinessDeclineReasonSheet(tripId);
                },
                child: const Text(
                  'مش هقدر',
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                ),
                onPressed: () async {
                  final nav = Navigator.of(dialogContext);
                  if (nav.canPop()) {
                    nav.pop();
                  }
                  await TripReadinessAlarmService()
                      .respondReadiness(tripId, 'confirmed', ringsCount: 1);
                },
                child: const Text(
                  'جاهز',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _openTripForMovement(int tripId) {
    if (!mounted) return;
    Trip? targetTrip;
    for (final t in thisAppModel.myTrips) {
      if (t.id == tripId) {
        targetTrip = t;
        break;
      }
    }
    targetTrip ??= Trip(id: tripId);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CurrentTripScreen(
          selectedTrip: targetTrip,
          initialNavigationActive: true,
        ),
      ),
    );
  }

  void _openDocumentUpdateScreen(
    int? documentId, {
    String? documentName,
    String? reason,
  }) {
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => MyDataScreen(
          initialDocumentId: documentId,
          initialDocumentName: documentName,
          updateRequestReason: reason,
        ),
      ),
    );
  }

  void _handleLocalAppNotificationTap(NotificationResponse response) {
    if (!mounted) return;
    final rawPayload = response.payload?.trim() ?? '';
    if (rawPayload.startsWith('{') && rawPayload.endsWith('}')) {
      try {
        final decoded = jsonDecode(rawPayload);
        if (decoded is Map) {
          final data = Map<String, dynamic>.from(decoded);
          final notifType = data['type']?.toString() ?? '';
          if (notifType == 'document_update_requested') {
            thisAppModel.onDocumentUpdateRequestedPushReceived(
              data,
              onNavigateToDocument: (docId, docName, reason) {
                _openDocumentUpdateScreen(
                  docId,
                  documentName: docName,
                  reason: reason,
                );
              },
            );
            return;
          }
          if (notifType == 'driver_ticket') {
            final ticketIdRaw = data['ticket_id'] ?? data['related_id'];
            final parsedTicketId =
                ticketIdRaw != null ? int.tryParse(ticketIdRaw.toString()) : null;
            final ticketCode =
                data['ticket_code']?.toString() ?? 'محادثة الدعم';
            if (parsedTicketId != null && parsedTicketId > 0) {
              thisAppModel.getMySupportTicketsEndpoint();
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => SupportChatDetailScreen(
                    ticketId: parsedTicketId,
                    title: ticketCode,
                    status: 'replied',
                  ),
                ),
              );
              return;
            }
          }
        }
      } catch (_) {}
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const NotificationsScreen()),
    );
  }

  void _showReadinessDeclineReasonSheet(int tripId) {
    if (!mounted) return;
    String selectedReason =
        TripReadinessAlarmService.predefinedDeclineReasons.first;
    final TextEditingController otherController = TextEditingController();
    String? validationError;
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final isOther = selectedReason == 'سبب آخر';
            return Directionality(
              textDirection: TextDirection.rtl,
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(ctx).viewInsets.bottom + 16.h,
                  left: 16.w,
                  right: 16.w,
                  top: 20.h,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'اعتذار عن جاهزية رحلة #$tripId',
                        style: TextStyle(
                          fontSize: 17.sp,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.beepgoDarkNavy,
                          fontFamily: 'Cairo',
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 6.h),
                      Text(
                        'يرجى تحديد سبب عدم الجاهزية لإبلاغ فريق العمليات فوراً لإعادة التعيين (لا يؤدي هذا الإجراء إلى إلغاء الرحلة).',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: AppTheme.normalGrey,
                          fontFamily: 'Cairo',
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 12.h),
                      ...TripReadinessAlarmService.predefinedDeclineReasons
                          .map((reasonOption) {
                        final isSelected = selectedReason == reasonOption;
                        return InkWell(
                          borderRadius: BorderRadius.circular(10.r),
                          onTap: isSubmitting
                              ? null
                              : () {
                                  setSheetState(() {
                                    selectedReason = reasonOption;
                                    validationError = null;
                                  });
                                },
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 8.h),
                            child: Row(
                              children: [
                                Icon(
                                  isSelected
                                      ? Icons.radio_button_checked
                                      : Icons.radio_button_off,
                                  color: isSelected
                                      ? AppTheme.primary
                                      : AppTheme.normalGrey,
                                  size: 20,
                                ),
                                SizedBox(width: 10.w),
                                Expanded(
                                  child: Text(
                                    reasonOption,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                      if (isOther) ...[
                        SizedBox(height: 8.h),
                        TextField(
                          controller: otherController,
                          enabled: !isSubmitting,
                          maxLines: 2,
                          decoration: InputDecoration(
                            labelText: 'اكتب السبب بالتفصيل',
                            errorText: validationError,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                          ),
                        ),
                      ],
                      if (!isOther && validationError != null) ...[
                        SizedBox(height: 6.h),
                        Text(
                          validationError!,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 12,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ],
                      SizedBox(height: 16.h),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                        onPressed: isSubmitting
                            ? null
                            : () async {
                                String finalReason = selectedReason;
                                if (isOther) {
                                  final customText =
                                      otherController.text.trim();
                                  if (customText.isEmpty) {
                                    setSheetState(() {
                                      validationError =
                                          'يرجى كتابة السبب قبل الإرسال';
                                    });
                                    return;
                                  }
                                  finalReason = 'سبب آخر: $customText';
                                }
                                setSheetState(() {
                                  isSubmitting = true;
                                  validationError = null;
                                });
                                final sheetNav = Navigator.of(sheetContext);
                                await TripReadinessAlarmService()
                                    .submitDeclineReason(tripId, finalReason);
                                if (sheetNav.canPop()) {
                                  sheetNav.pop();
                                }
                              },
                        child: isSubmitting
                            ? SizedBox(
                                height: 18.h,
                                width: 18.w,
                                child: const CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'إرسال السبب للعمليات',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      thisAppModel.getDriverDataFromServer();
      thisAppModel.onAppResumed();
    }
  }

  Future<void> _refreshData() {
    return Future(
            () {
          thisAppModel.getDriverTripsEndpoint();
          thisAppModel.getNotificationsEndpoint();
          thisAppModel.getDriverDataFromServer();
        }
    );
  }

  void initAndRegisterNotification() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      // Parse the message received
      PushNotification notification = PushNotification(
          title: message.data["title"] ?? message.notification?.title ?? 'إشعار جديد',
          body: message.data["body"] ?? message.notification?.body ?? '',
          id: message.data["id"]);
      ThisApplicationViewModel thisAppModel =
      serviceLocator<ThisApplicationViewModel>();

      // Play custom notification sound via local notification channel on foreground
      // respecting D-32 NavigationAudioController mode for navigation/operational
      // alerts while keeping Support ticket/chat & mandatory safety alerts audible.
      final bool allowAlertSound = NavigationAudioController.instance
          .allowsForegroundNotificationSound(
        notificationType: message.data["type"]?.toString(),
      );
      flutterLocalNotificationsPlugin.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        notification.title,
        notification.body,
        NotificationDetails(
          android: allowAlertSound
              ? const AndroidNotificationDetails(
                  'beepgo_support_v1',
                  'BeepGo Driver Support Notifications',
                  channelDescription: 'إشعارات الدعم والتذاكر للكباتن',
                  icon: '@drawable/ic_stat_ic_notification',
                  importance: Importance.max,
                  priority: Priority.high,
                  playSound: true,
                  sound: RawResourceAndroidNotificationSound('beepgo_notification'),
                )
              : const AndroidNotificationDetails(
                  'beepgo_support_silent_v1',
                  'BeepGo Driver Silent Operational Alerts',
                  channelDescription: 'تنبيهات تشغيلية صامتة أثناء وضع صامت للملاحة',
                  icon: '@drawable/ic_stat_ic_notification',
                  importance: Importance.defaultImportance,
                  priority: Priority.defaultPriority,
                  playSound: false,
                ),
        ),
        payload: jsonEncode(message.data),
      );

      // Refresh driver support tickets if it is a driver_ticket notification
      if (message.data["type"] == "driver_ticket") {
        thisAppModel.getMySupportTicketsEndpoint();
      }

      // DP-1 C6: Push is an accelerator for skip decision recovery (sync remains authoritative).
      final pushType = message.data["type"]?.toString();
      if (pushType == "document_update_requested") {
        // R5: Foreground refreshes driver data and shows notification without auto-navigating.
        showNotification(notification);
        thisAppModel.onDocumentUpdateRequestedPushReceived(
          Map<String, dynamic>.from(message.data),
          navigate: false,
        );
        return;
      } else if (pushType == "stop_skip_approved" || pushType == "stop_skip_rejected") {
        final rawTripId = message.data["planned_trip_id"];
        final parsedTripId =
            rawTripId != null ? int.tryParse(rawTripId.toString()) : null;
        thisAppModel.onSkipDecisionPushReceived(parsedTripId);
      } else if (pushType == "emergency_request_rejected") {
        // DP-3 T7: Refresh trip state quietly on emergency rejection (no trip change / exit flow)
        final rawTripId = message.data["planned_trip_id"];
        final parsedTripId =
            rawTripId != null ? int.tryParse(rawTripId.toString()) : null;
        thisAppModel.onSkipDecisionPushReceived(parsedTripId);
      } else if (pushType == "trip_cancelled" ||
          pushType == "trip_rescheduled" ||
          pushType == "trip_withdrawn" ||
          pushType == "trip_unassigned") {
        // DP-2 §6.1: Typed trip-change push (accelerator only; sync stays authoritative).
        final rawTripId = message.data["planned_trip_id"];
        final parsedTripId =
            rawTripId != null ? int.tryParse(rawTripId.toString()) : null;
        thisAppModel.onTripChangePushReceived(
          parsedTripId,
          pushType!,
          reasonText: message.data["reason_text"]?.toString(),
          cause: message.data["cause"]?.toString(),
        );
      }

      // For displaying the notification as an overlay
      showNotification(notification);
      showNotificationDialog(context, notification);
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _handleOpenedOrInitialRemoteMessage(message, showOverlay: true);
    });

    FirebaseMessaging.instance
        .getInitialMessage()
        .then((RemoteMessage? initialMessage) {
      if (initialMessage != null) {
        _handleOpenedOrInitialRemoteMessage(
          initialMessage,
          showOverlay: false,
        );
      }
    }).catchError((_) {});
  }

  void _handleOpenedOrInitialRemoteMessage(
    RemoteMessage message, {
    bool showOverlay = true,
  }) {
    PushNotification notification = PushNotification(
      title:
          message.data["title"] ?? message.notification?.title ?? 'إشعار جديد',
      body: message.data["body"] ?? message.notification?.body ?? '',
      id: message.data["id"],
    );

    final notifType = message.data["type"]?.toString() ?? '';
    if (notifType == "emergency_request_rejected") {
      // DP-3 T7: Refresh trip state quietly on emergency rejection (no trip change / exit flow)
      final rawTripId = message.data["planned_trip_id"];
      final parsedTripId =
          rawTripId != null ? int.tryParse(rawTripId.toString()) : null;
      thisAppModel.onSkipDecisionPushReceived(parsedTripId);
    } else if (notifType == "trip_cancelled" ||
        notifType == "trip_rescheduled" ||
        notifType == "trip_withdrawn" ||
        notifType == "trip_unassigned") {
      final rawTripId = message.data["planned_trip_id"];
      final parsedTripId =
          rawTripId != null ? int.tryParse(rawTripId.toString()) : null;
      thisAppModel.onTripChangePushReceived(
        parsedTripId,
        notifType,
        reasonText: message.data["reason_text"]?.toString(),
        cause: message.data["cause"]?.toString(),
      );
    }

    if (notifType == "document_update_requested") {
      thisAppModel.isUserLoggedIn().then((_) {
        if (thisAppModel.isLoggedIn == true) {
          thisAppModel.onDocumentUpdateRequestedPushReceived(
            Map<String, dynamic>.from(message.data),
            onNavigateToDocument: (docId, docName, reason) {
              _openDocumentUpdateScreen(
                docId,
                documentName: docName,
                reason: reason,
              );
            },
          );
        }
      });
      if (showOverlay) {
        showNotification(notification);
      }
      return;
    }

    final ticketIdRaw = message.data["ticket_id"] ?? message.data["related_id"];
    final parsedTicketId =
        ticketIdRaw != null ? int.tryParse(ticketIdRaw.toString()) : null;
    final ticketCode = message.data["ticket_code"]?.toString() ?? 'محادثة الدعم';

    thisAppModel.isUserLoggedIn().then((_) {
      thisAppModel.getDriverDataFromServer().then((_) {
        if (thisAppModel.isLoggedIn!) {
          final docState = thisAppModel.driverData.documentReviewState ?? '';
          final canUseApp = thisAppModel.driverData.canUseDriverApp ?? true;
          if (!mounted) return;
          if (docState == 'correction_required' || !canUseApp) {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(
                builder: (context) =>
                    const DriverInformationEntryScreen(isCorrectionMode: true),
              ),
              (route) => false,
            );
          } else if (docState == 'initial_under_review' ||
              docState == 'correction_under_review') {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(
                builder: (context) => const DriverUnderReviewScreen(),
              ),
              (route) => false,
            );
          } else if (notifType == 'driver_ticket' &&
              parsedTicketId != null &&
              parsedTicketId > 0) {
            thisAppModel.getMySupportTicketsEndpoint();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => SupportChatDetailScreen(
                  ticketId: parsedTicketId,
                  title: ticketCode,
                  status: 'replied',
                ),
              ),
            );
          } else {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const NotificationsScreen(),
              ),
            );
          }
        }
      });
    });

    if (showOverlay) {
      showNotification(notification);
    }
  }

  @override
  Widget build(context) {
    SizeConfig().init(context);

    return Consumer<ThisApplicationViewModel>(
      builder: (context, thisApplicationViewModel, child) {
        return Consumer<ThisApplicationViewModel>(
          builder: (context, thisApplicationViewModel, child) {
            if (thisApplicationViewModel.isLoggedIn!=null && thisApplicationViewModel.isLoggedIn == true) {
              // Bypassed old RunningTripScreen redirect to keep redesigned Home / Details UI active.
              // Background tracking and API requests are handled directly inside the redesign buttons.
              return _buildFirstScreen(context, thisApplicationViewModel);
            }
            else {
              return SignInScreen(widget);
            }
          },
        );
      },
    );
  }

  Widget _buildFirstScreen(
      BuildContext context, ThisApplicationViewModel thisApplicationViewModel) {
    final docReviewState = thisApplicationViewModel.driverData.documentReviewState ?? '';
    final canUseApp = thisApplicationViewModel.driverData.canUseDriverApp ?? true;
    final activeException = thisApplicationViewModel.driverData.activeTripException ?? false;
    final hasRunningTrip = thisApplicationViewModel.myTrips.any((t) => t.startedAt != null && t.endedAt == null);

    // 1. Initial Registration Incomplete
    if (docReviewState == 'incomplete' || thisApplicationViewModel.currentUser?.statusID == 2) {
      return const DriverInformationEntryScreen(isCorrectionMode: false);
    }

    // 2. Initial Under Review or Correction Under Review
    if (docReviewState == 'initial_under_review' || docReviewState == 'correction_under_review' || thisApplicationViewModel.currentUser?.statusID == 4) {
      return const DriverUnderReviewScreen();
    }

    // 3. Correction Required (Admin rejected a document)
    if (docReviewState == 'correction_required' || !canUseApp) {
      if (!(activeException && hasRunningTrip)) {
        return const DriverInformationEntryScreen(isCorrectionMode: true);
      }
    }

    return RefreshIndicator(
        onRefresh: _refreshData,
        child: Scaffold(
          backgroundColor: AppTheme.backgroundColor,
          appBar: getAppBar(),
          body: SizedBox.expand(
            child: PageView(
              controller: _pageController,
              onPageChanged: (index) {
                setState(() {
                  _currentIndex = index;
                });
              },
              children: _children,
            ),
          ),
          bottomNavigationBar: Container(
            height: 84.h,
            decoration: const BoxDecoration(
              color: Color(0xFF060B1E), // Very dark navy
              boxShadow: [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 10,
                  offset: Offset(0, -2),
                )
              ],
            ),
            child: SafeArea(
              bottom: true,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: List.generate(
                    4,
                    (index) {
                      final loc = AppLocalizations.of(context);
                      final List<Map<String, dynamic>> navigationTabs = [
                        {
                          'label': loc?.homeNavTab ?? 'الرئيسية',
                          'icon': Icons.home_outlined,
                          'activeIcon': Icons.home,
                        },
                        {
                          'label': loc?.weeklySchedule ?? 'الجدول الأسبوعي',
                          'icon': Icons.calendar_month_outlined,
                          'activeIcon': Icons.calendar_month,
                        },
                        {
                          'label': loc?.servicesNavTab ?? 'الخدمات',
                          'icon': Icons.grid_view_outlined,
                          'activeIcon': Icons.grid_view,
                        },
                        {
                          'label': loc?.accountNavTab ?? 'الحساب',
                          'icon': Icons.person_outline,
                          'activeIcon': Icons.person,
                        },
                      ];
                      final tab = navigationTabs[index];
                      final isActive = _currentIndex == index;
                      
                      Widget tabIcon = Icon(
                        isActive ? tab['activeIcon'] : tab['icon'],
                        color: isActive ? const Color(0xFF060B1E) : const Color(0xFF8E9BAE),
                        size: 20.w,
                      );

                      return Expanded(
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _currentIndex = index;
                            });
                            _pageController?.jumpToPage(index);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: EdgeInsets.symmetric(horizontal: 2.w, vertical: 1.h),
                            padding: EdgeInsets.symmetric(horizontal: 2.w, vertical: 2.h),
                            decoration: isActive
                                ? BoxDecoration(
                                    color: const Color(0xFFFF9F1C),
                                    borderRadius: BorderRadius.circular(12.r),
                                  )
                                : null,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                tabIcon,
                                SizedBox(height: 1.h),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    tab['label'],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isActive ? const Color(0xFF060B1E) : const Color(0xFF8E9BAE),
                                      fontSize: 10.sp,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

  PreferredSizeWidget? getAppBar() {
    return null;
  }
}


