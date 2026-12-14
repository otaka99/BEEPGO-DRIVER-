import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_driver/main.dart';
import 'package:beepgo_driver/model/loading_state.dart';
import 'package:beepgo_driver/utils/network_check.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:beepgo_driver/connection/all_apis.dart';
import 'package:geolocator/geolocator.dart';

import '../gui/languages/language_constants.dart';

enum ScreenState {
  LOADING,
  FINISH,
}

enum FailState {
  INTERNET,
  GENERAL,
  UNAUTHENTICATED,
}

void callEndpoint(Future<dynamic> apiCall,
    LoadingState loadingState,
    ChangeNotifier changeNotifier,
    FutureOr<dynamic>? Function(dynamic value) onValue, {BuildContext? context}) {
  bool errorExist = false;
  loadingState.setLoadingStatus(ScreenState.LOADING, changeNotifier);

  apiCall.then(onValue).catchError(
          (e) async {
            errorExist = true;
        await onError(e, loadingState);
      }
  ).whenComplete(() {
    loadingState.setLoadingStatus(ScreenState.FINISH, changeNotifier);
    if (context != null && context.mounted && !errorExist) {
      Future.delayed(const Duration(milliseconds: 50), () {
        Navigator.pop(context);
      });
    }
  });
}

onError(e, LoadingState loadState) async {
  List<ConnectivityResult>? connectivityResult = await NetworkCheck().initConnectivity();
  if (kDebugMode) {
    print("API CALL ERROR: $e");
  }

  loadState.loadError = 1;
  String friendly = ApiErrorMapper.toFriendlyMessage(e);
  loadState.error = friendly;

  bool connect = connectivityResult != null && connectivityResult.contains(ConnectivityResult.mobile) || connectivityResult != null && connectivityResult.contains(ConnectivityResult.wifi);

  if (!connect) {
    loadState.failState = FailState.INTERNET;
    loadState.error = "لا يوجد اتصال بالإنترنت. تحقق من الشبكة وحاول مرة أخرى.";
  } else if (friendly.contains("انتهت جلسة تسجيل الدخول")) {
    loadState.failState = FailState.UNAUTHENTICATED;
  } else {
    loadState.failState = FailState.GENERAL;
  }

  loadState.setError(1);
  loadState.loadState = ScreenState.FINISH;
}


showAlertLogoutDialog(BuildContext context, ThisApplicationViewModel thisApplicationViewModel) {
  // set up the buttons
  Widget cancelButton = TextButton(
    child: Text(translation(context)?.cancel ?? 'Cancel'),
    onPressed: () {
      Navigator.of(context, rootNavigator: true)
          .pop();
    },
  );
  Widget continueButton = TextButton(
    child: Text(translation(context)?.continueText ?? 'Continue'),
    onPressed: () async {
      final navigator = Navigator.of(context);
      Navigator.of(context, rootNavigator: true).pop();
      await thisApplicationViewModel.signOut();
      navigator.pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const MyHomePage()),
        (Route<dynamic> route) => false,
      );
    },
  );
  // set up the AlertDialog
  AlertDialog alert = AlertDialog(
    title: Text(translation(context)?.logout ?? 'Logout'),
    content: Text(translation(context)?.logoutWarning ?? 'Are you sure you want to logout?'),
    actions: [
      cancelButton,
      continueButton,
    ],
  );

  // show the dialog
  showDialog(
    context: context,
    builder: (BuildContext context) {
      return alert;
    },
  );
}

Future<Position> getLocation() async {
  Position currentGPSLocation =
  await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
  return currentGPSLocation;
}

