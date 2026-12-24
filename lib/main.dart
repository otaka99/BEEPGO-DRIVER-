import 'package:beepgo_driver/utils/log.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:animated_splash_screen/animated_splash_screen.dart';
import 'package:beepgo_driver/gui/screens/current_trip_screen.dart';
import 'package:beepgo_driver/gui/screens/driver_information_entry_screen.dart';
import 'package:beepgo_driver/gui/screens/driver_under_review_screen.dart';
import 'package:beepgo_driver/gui/screens/my_data_screen.dart';
import 'package:beepgo_driver/model/trip.dart';
import 'package:beepgo_driver/services/trip_readiness_alarm_service.dart';
import 'package:beepgo_driver/utils/config.dart';
import 'package:beepgo_driver/widgets.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart' hide Config;

import 'firebase_options.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:beepgo_driver/gui/screens/notifications_screen.dart';
import 'package:beepgo_driver/gui/screens/support_chat_detail_screen.dart';
import 'package:beepgo_driver/services/service_locator.dart';
import 'package:beepgo_driver/utils/app_theme.dart';
import 'package:beepgo_driver/utils/navigation_audio_controller.dart';
import 'package:beepgo_driver/utils/size_config.dart';
import 'package:beepgo_driver/utils/time_utils.dart';
import 'package:beepgo_driver/utils/tools.dart';
import 'package:beepgo_driver/utils/trip_start_permissions_helper.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:beepgo_driver/gui/screens/more_screen.dart';
import 'package:beepgo_driver/gui/screens/weekly_schedule_screen.dart';
import 'package:overlay_support/overlay_support.dart' hide Toast;
import 'package:provider/provider.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'gui/languages/l10n/app_localizations.dart';
import 'gui/widgets/driver_navigation_bar.dart';
import 'gui/widgets/beepgo_splash.dart';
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
    logDebug("Handling a background message: ${message.data["body"]}");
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
        // R4: Cancel old T-60/T-30 alarms and clear readiness state; next foreground sync reschedules.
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

  String? token;
  try {
    token = await FirebaseMessaging.instance
        .getToken()
        .timeout(const Duration(seconds: 3), onTimeout: () => null);
  } catch (e) {
    if (kDebugMode) {
      debugPrint('FCM getToken failed at startup: $e');
    }
  }
  if (token != null) {
    thisAppModel.firebaseToken = token;
  } else if (kDebugMode) {
    debugPrint('FCM token is null at startup; continuing without token.');
  }
  FirebaseMessaging.instance.onTokenRefresh.listen(
    (t) => thisAppModel.firebaseToken = t,
  );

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

  // Splash runs before the saved locale is applied, so read it directly (Arabic by default)
  bool _isArabicSplash = true;

  @override
  void initState() {
    super.initState();
    getLocale().then((locale) {
      if (mounted) {
        setState(() {
          _isArabicSplash = locale.languageCode == ARABIC;
        });
      }
    });
  }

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
      splash: BeepGoSplash(isRtl: _isArabicSplash),
      backgroundColor: const Color(0xFF061B40),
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

  static bool isRtl(BuildContext context){
    return Directionality.of(context)==TextDirection.rtl;
  }
}
class _MainAppState extends State<MainApp> {
// class MainApp extends StatelessWidget {

  Locale? _locale;

  @override
  void initState() {
    getLocale().then((locale) {
      setState(() {
        if (kDebugMode) {
          logDebug("locale ${locale.languageCode}");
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
        // respect the phone's text size, within limits the layouts can hold (same as the customer app)
        builder: (context, child) => MediaQuery.withClampedTextScaling(
              minScaleFactor: 0.9,
              maxScaleFactor: 1.2,
              child: child!,
            ),
        home: const MyHomePage(),
      ),
    );
  }

  customizeAppTheme() {
    // Same brand theme as the customer app: navy primary, gold accent with white text,
    // Cairo for every text style, and the same shapes so default widgets match the screens.
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppTheme.primary,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppTheme.primary,
      onPrimary: Colors.white,
      secondary: AppTheme.gold,
      onSecondary: Colors.white,
      surface: Colors.white,
      onSurface: AppTheme.darkGrey,
      error: AppTheme.error,
    );
    final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    final buttonText = GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.w700);

    final baseTheme = ThemeData(
      fontFamily: GoogleFonts.cairo().fontFamily,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppTheme.beepgoBackground,
      appBarTheme: AppBarTheme(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: GoogleFonts.cairo(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.gold,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppTheme.lightGrey,
          elevation: 0,
          minimumSize: const Size(64, 50),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppTheme.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 50),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppTheme.primary,
          side: const BorderSide(color: AppTheme.gold, width: 1.4),
          minimumSize: const Size(64, 50),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppTheme.primary,
          textStyle: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppTheme.lightGrey),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: const Color(0xFFE8EEF8),
        side: const BorderSide(color: AppTheme.lightGrey),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        labelStyle: GoogleFonts.cairo(fontWeight: FontWeight.w700, color: AppTheme.darkGrey),
        secondaryLabelStyle: GoogleFonts.cairo(fontWeight: FontWeight.w700, color: AppTheme.primary),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppTheme.darkGrey,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppTheme.gold,
        linearTrackColor: AppTheme.veryLightGrey,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppTheme.primary,
        unselectedLabelColor: AppTheme.normalGrey,
        indicatorColor: AppTheme.primary,
        dividerColor: Colors.transparent,
        labelStyle: GoogleFonts.cairo(fontWeight: FontWeight.w800),
        unselectedLabelStyle: GoogleFonts.cairo(fontWeight: FontWeight.w600),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : null),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppTheme.primary : null),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppTheme.primary : null),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppTheme.primary : AppTheme.veryLightPrimary),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: AppTheme.primary,
        titleTextStyle: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.w700, color: AppTheme.darkGrey),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppTheme.gold,
        foregroundColor: Colors.white,
      ),
      dividerTheme: const DividerThemeData(
        color: AppTheme.lightGrey,
        thickness: 1,
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppTheme.primary,
        selectionHandleColor: AppTheme.primary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        labelStyle: GoogleFonts.cairo(color: AppTheme.normalGrey),
        floatingLabelStyle: GoogleFonts.cairo(color: AppTheme.primary, fontWeight: FontWeight.w700),
        hintStyle: GoogleFonts.cairo(color: AppTheme.veryLightPrimary),
        focusedBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: AppTheme.primary, width: 1.6),
        ),
        enabledBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: AppTheme.lightGrey),
        ),
      ),
    );

    // Cairo covers Arabic and Latin, so both languages share one typeface
    try {
      return baseTheme.copyWith(
        textTheme: GoogleFonts.cairoTextTheme(baseTheme.textTheme).apply(
          bodyColor: AppTheme.darkGrey,
          displayColor: AppTheme.darkGrey,
        ),
        primaryTextTheme: GoogleFonts.cairoTextTheme(baseTheme.primaryTextTheme),
      );
    } catch (e) {
      return baseTheme;
    }
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({Key? key}) : super(key: key);

  @override
  MyHomePageState createState() => MyHomePageState();
}

class MyHomePageState extends State<MyHomePage> with WidgetsBindingObserver {
  ThisApplicationViewModel thisAppModel =
  serviceLocator<ThisApplicationViewModel>();

  final List<Widget> _children = [
    const HomeTab(),
    const WeeklyScheduleScreen(),
    const MoreScreen()
  ];
  PageController? _pageController;
  StreamSubscription<RemoteMessage>? _foregroundMessages;
  StreamSubscription<RemoteMessage>? _openedMessages;

  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _registerReadinessAlarmCallbacks();
    initAndRegisterNotification();
    _pageController = PageController();
    if (kDebugMode) {
      logDebug("loading ...");
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _refreshData();
      if (thisAppModel.isLoggedIn == true) {
        thisAppModel.checkLocationAndPermissionStatus(requestIfDenied: true);
      }
      // R1: Process cold-start notification response once callbacks & session are ready
      await TripReadinessAlarmService().consumeAndHandlePendingLaunchResponse(
        isLoggedIn: thisAppModel.isLoggedIn == true,
      );
      if (!mounted) return;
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
        _startTripFromRing(pendingMovementTripId);
      }
      final pendingStartPromptTripId =
          TripReadinessAlarmService().consumePendingStartPromptTripId();
      if (pendingStartPromptTripId != null) {
        _showStartPromptDialog(pendingStartPromptTripId);
      }
    });
  }

  @override
  void dispose() {
    _foregroundMessages?.cancel();
    _openedMessages?.cancel();
    _pageController?.dispose();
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
      _startTripFromRing(tripId);
    };
    alarmService.onStartPromptRequested = (int tripId) {
      if (!mounted) return;
      alarmService.consumePendingStartPromptTripId();
      _showStartPromptDialog(tripId);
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

  Trip? _findMyTrip(int tripId) {
    for (final t in thisAppModel.myTrips) {
      if (t.id == tripId) return t;
    }
    return null;
  }

  /// «ابدأ التحرك» on the 30-minute start ring: start the trip and open the map to the first
  /// stop. A still-unanswered readiness call is answered «جاهز» first, since the server can't
  /// record readiness once the trip has started.
  Future<void> _startTripFromRing(int tripId) async {
    if (!mounted) return;
    final alarm = TripReadinessAlarmService();
    final trip = _findMyTrip(tripId);
    final alreadyStarted =
        trip != null && (trip.startedAt != null || trip.movementStartedAt != null);
    await executeStartTripFromRing(
      context: context,
      alreadyStarted: alreadyStarted,
      onStartTrip: () async {
        if (alarm.isReadinessPending(tripId)) {
          try {
            await alarm.respondReadiness(tripId, 'confirmed', ringsCount: 1);
          } catch (_) {}
        }
        try {
          await thisAppModel.startTripRedesign(tripId);
        } catch (e) {
          // e.g. a late start that needs approval: the trip screen shows what to do next
          final msg = e.toString().replaceFirst(RegExp(r'^(Exception: )+'), '').trim();
          Fluttertoast.showToast(
            msg: msg.isNotEmpty ? msg : 'تعذر بدء الرحلة، حاول من شاشة الرحلة',
            toastLength: Toast.LENGTH_LONG,
          );
        }
      },
      onOpenTrip: ({required bool initialNavigationActive}) {
        _openTripForMovement(
          tripId,
          initialNavigationActive: initialNavigationActive,
        );
      },
    );
  }

  /// In-app start prompt (body tap on the start ring): one big «ابدأ التحرك» button.
  void _showStartPromptDialog(int tripId) {
    if (!mounted) return;
    final trip = _findMyTrip(tripId);
    final details = trip?.plannedTripDetail;
    final first = (details != null && details.isNotEmpty) ? details.first : null;
    final String timeText = first != null
        ? Tools.formatTripTime(trip?.plannedDate, first.plannedTimeStamp)
        : '';
    final String firstStop = first?.stop?.name ?? '';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Dialog(
            insetPadding: EdgeInsets.symmetric(horizontal: 20.w),
            child: Padding(
              padding: EdgeInsets.fromLTRB(20.w, 24.h, 20.w, 12.h),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 72.r,
                      height: 72.r,
                      decoration: const BoxDecoration(
                        color: AppTheme.primary,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.directions_bus_rounded, color: AppTheme.gold, size: 38.r),
                    ),
                  ),
                  SizedBox(height: 14.h),
                  Text(
                    'حان وقت التحرك',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22.sp,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.beepgoDarkNavy,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  if (timeText.isNotEmpty) ...[
                    SizedBox(height: 6.h),
                    Text(
                      'رحلتك الساعة $timeText',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.beepgoDarkNavy,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                  if (firstStop.isNotEmpty) ...[
                    SizedBox(height: 4.h),
                    Text(
                      'أول محطة: $firstStop',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15.sp,
                        color: AppTheme.normalGrey,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                  SizedBox(height: 22.h),
                  SizedBox(
                    height: 58.h,
                    child: ElevatedButton.icon(
                      key: const Key('start_ring_start_movement'),
                      onPressed: () {
                        Navigator.of(dialogContext).pop();
                        _startTripFromRing(tripId);
                      },
                      icon: Icon(Icons.navigation_rounded, size: 26.r),
                      label: Text(
                        'ابدأ التحرك',
                        style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.w800, fontFamily: 'Cairo'),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: Text(
                      'لاحقاً',
                      style: TextStyle(fontSize: 14.sp, color: AppTheme.normalGrey, fontFamily: 'Cairo'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _openTripForMovement(
    int tripId, {
    bool initialNavigationActive = true,
  }) {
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
          initialNavigationActive: initialNavigationActive,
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
      if (thisAppModel.isLoggedIn == true) {
        thisAppModel.getNotificationsEndpoint();
      }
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
    _foregroundMessages = FirebaseMessaging.onMessage.listen((RemoteMessage message) {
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
      if (mounted) showNotificationDialog(context, notification);
    });

    _openedMessages = FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _handleOpenedOrInitialRemoteMessage(message, showOverlay: true);
    });

    FirebaseMessaging.instance
        .getInitialMessage()
        .then((RemoteMessage? initialMessage) {
      if (mounted && initialMessage != null) {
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
          bottomNavigationBar: DriverNavigationBar(
            currentIndex: _currentIndex,
            onSelected: (index) {
              setState(() => _currentIndex = index);
              _pageController?.jumpToPage(index);
            },
          ),
        ),
      );
    }


}


