import 'package:beepgo_driver/utils/log.dart';
import 'package:beepgo_driver/utils/app_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:provider/provider.dart';

import '../../services/service_locator.dart';
import '../../utils/safe_url_launcher.dart';
import '../../view_models/this_application_view_model.dart';
import '../../widgets.dart';
import '../design/bg_design.dart';

class TermsConditionsScreen extends StatefulWidget {
  const TermsConditionsScreen({super.key});

  @override
  TermsConditionsScreenState createState() => TermsConditionsScreenState();
}

class TermsConditionsScreenState extends State<TermsConditionsScreen> {

  ThisApplicationViewModel thisAppModel = serviceLocator<
      ThisApplicationViewModel>();

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      //load user public profile
      thisAppModel.getTermsEndpoint();
    });
  }

  Widget displayHtml(ThisApplicationViewModel thisApplicationViewModel) {
    if (thisApplicationViewModel.termsLoadingState.inLoading()) {
      // loading. display animation
      return loadingScreen(context);
    }
    else {
      if (kDebugMode) {
        logDebug("network call finished");
      }
      //network call finished.
      if (thisApplicationViewModel.termsLoadingState.loadError != null) {
        if (kDebugMode) {
          logDebug("page loading error. Display the error");
        }
        // page loading error. Display the error
        return failedScreen(context,
            thisApplicationViewModel.termsLoadingState.failState);
      }
      else {
        return SingleChildScrollView(
            child: Html(
              data: thisApplicationViewModel.terms ?? '',
              onLinkTap: (url, _, __) {
                launchSafeExternalUrl(url);
              },
            )
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ThisApplicationViewModel>(
      builder: (context, thisApplicationViewModel, child) {
        return Scaffold(
          backgroundColor: BgColors.bg,
          appBar: const BgAppBar(title: ''),
            body: displayHtml(thisApplicationViewModel)
        );
      },
    );
  }
}