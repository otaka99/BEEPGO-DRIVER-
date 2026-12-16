import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_it.dart';
import 'app_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('hi'),
    Locale('it'),
    Locale('pt'),
  ];

  /// No description provided for @myProfile.
  ///
  /// In en, this message translates to:
  /// **'My Profile'**
  String get myProfile;

  /// No description provided for @changeLanguage.
  ///
  /// In en, this message translates to:
  /// **'Change Language'**
  String get changeLanguage;

  /// No description provided for @aboutApp.
  ///
  /// In en, this message translates to:
  /// **'About App'**
  String get aboutApp;

  /// No description provided for @addDocument.
  ///
  /// In en, this message translates to:
  /// **'Add Document'**
  String get addDocument;

  /// No description provided for @editDocument.
  ///
  /// In en, this message translates to:
  /// **'Edit Document'**
  String get editDocument;

  /// No description provided for @documentName.
  ///
  /// In en, this message translates to:
  /// **'Document name'**
  String get documentName;

  /// No description provided for @documentNameIsRequired.
  ///
  /// In en, this message translates to:
  /// **'Document name is required'**
  String get documentNameIsRequired;

  /// No description provided for @linkedDevices.
  ///
  /// In en, this message translates to:
  /// **'Linked devices'**
  String get linkedDevices;

  /// No description provided for @devices.
  ///
  /// In en, this message translates to:
  /// **'Devices'**
  String get devices;

  /// No description provided for @networkError.
  ///
  /// In en, this message translates to:
  /// **'Network error'**
  String get networkError;

  /// No description provided for @anyDevicesYet.
  ///
  /// In en, this message translates to:
  /// **'Oops... There aren\'t any devices yet.'**
  String get anyDevicesYet;

  /// No description provided for @currentDevice.
  ///
  /// In en, this message translates to:
  /// **'Current device'**
  String get currentDevice;

  /// No description provided for @scanTicket.
  ///
  /// In en, this message translates to:
  /// **'Scan Ticket'**
  String get scanTicket;

  /// No description provided for @documentNumber.
  ///
  /// In en, this message translates to:
  /// **'Document number'**
  String get documentNumber;

  /// No description provided for @noTripsAssignedToYou.
  ///
  /// In en, this message translates to:
  /// **'No trips assigned to you yet.'**
  String get noTripsAssignedToYou;

  /// No description provided for @driverInformation.
  ///
  /// In en, this message translates to:
  /// **'Driver information'**
  String get driverInformation;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @continueText.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueText;

  /// No description provided for @paymentMethods.
  ///
  /// In en, this message translates to:
  /// **'Payment methods'**
  String get paymentMethods;

  /// No description provided for @termsConditions.
  ///
  /// In en, this message translates to:
  /// **'Terms and Conditions'**
  String get termsConditions;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get login;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @shareApp.
  ///
  /// In en, this message translates to:
  /// **'Share this App'**
  String get shareApp;

  /// No description provided for @basicInformation.
  ///
  /// In en, this message translates to:
  /// **'Basic information'**
  String get basicInformation;

  /// No description provided for @accountInformation.
  ///
  /// In en, this message translates to:
  /// **'Account information'**
  String get accountInformation;

  /// No description provided for @bankAccount.
  ///
  /// In en, this message translates to:
  /// **'Bank Account'**
  String get bankAccount;

  /// No description provided for @accountNumber.
  ///
  /// In en, this message translates to:
  /// **'Account Number'**
  String get accountNumber;

  /// No description provided for @pleaseEnterYourAccountNumber.
  ///
  /// In en, this message translates to:
  /// **'Please enter your account number'**
  String get pleaseEnterYourAccountNumber;

  /// No description provided for @pleaseEnterValidAccountNumber.
  ///
  /// In en, this message translates to:
  /// **'Please enter valid account number'**
  String get pleaseEnterValidAccountNumber;

  /// No description provided for @routingNumber.
  ///
  /// In en, this message translates to:
  /// **'Routing Number'**
  String get routingNumber;

  /// No description provided for @pleaseEnterYourRoutingNumber.
  ///
  /// In en, this message translates to:
  /// **'Please enter your routing number'**
  String get pleaseEnterYourRoutingNumber;

  /// No description provided for @pleaseEnterValidRoutingNumber.
  ///
  /// In en, this message translates to:
  /// **'Please enter valid routing number'**
  String get pleaseEnterValidRoutingNumber;

  /// No description provided for @accountHolderName.
  ///
  /// In en, this message translates to:
  /// **'Account Holder Name'**
  String get accountHolderName;

  /// No description provided for @pleaseEnterYourAccountName.
  ///
  /// In en, this message translates to:
  /// **'Please enter your account holder name'**
  String get pleaseEnterYourAccountName;

  /// No description provided for @bankName.
  ///
  /// In en, this message translates to:
  /// **'Bank Name'**
  String get bankName;

  /// No description provided for @pleaseEnterYourBankName.
  ///
  /// In en, this message translates to:
  /// **'Please enter your bank name'**
  String get pleaseEnterYourBankName;

  /// No description provided for @saveBankAccount.
  ///
  /// In en, this message translates to:
  /// **'Save Bank Account'**
  String get saveBankAccount;

  /// No description provided for @instantTransferMobileNumber.
  ///
  /// In en, this message translates to:
  /// **'Instant Transfer Mobile Number'**
  String get instantTransferMobileNumber;

  /// No description provided for @pleaseEnterValidMobileNumber.
  ///
  /// In en, this message translates to:
  /// **'Please enter your mobile number'**
  String get pleaseEnterValidMobileNumber;

  /// No description provided for @instantTransferMobileNetwork.
  ///
  /// In en, this message translates to:
  /// **'Instant Transfer Mobile Network'**
  String get instantTransferMobileNetwork;

  /// No description provided for @pleaseEnterYourInstantTransferMobileNetwork.
  ///
  /// In en, this message translates to:
  /// **'Please enter your instant transfer mobile network'**
  String get pleaseEnterYourInstantTransferMobileNetwork;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @preferredPaymentMethod.
  ///
  /// In en, this message translates to:
  /// **'Preferred Payment Method'**
  String get preferredPaymentMethod;

  /// No description provided for @cash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get cash;

  /// No description provided for @mobileMoneyTransfer.
  ///
  /// In en, this message translates to:
  /// **'Mobile Money Transfer'**
  String get mobileMoneyTransfer;

  /// No description provided for @preferredPaymentMethodHasValidationProblems.
  ///
  /// In en, this message translates to:
  /// **'Preferred payment method has validation problems'**
  String get preferredPaymentMethodHasValidationProblems;

  /// No description provided for @wallet.
  ///
  /// In en, this message translates to:
  /// **'Wallet'**
  String get wallet;

  /// No description provided for @camera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get camera;

  /// No description provided for @gallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get gallery;

  /// No description provided for @balance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get balance;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @myWalletBalance.
  ///
  /// In en, this message translates to:
  /// **'My Wallet Balance'**
  String get myWalletBalance;

  /// No description provided for @activeTrips.
  ///
  /// In en, this message translates to:
  /// **'Active Trips'**
  String get activeTrips;

  /// No description provided for @trips.
  ///
  /// In en, this message translates to:
  /// **'Trips'**
  String get trips;

  /// No description provided for @tripTimeline.
  ///
  /// In en, this message translates to:
  /// **'Trip Timeline'**
  String get tripTimeline;

  /// No description provided for @tripDetails.
  ///
  /// In en, this message translates to:
  /// **'Trip Details'**
  String get tripDetails;

  /// No description provided for @startTrip.
  ///
  /// In en, this message translates to:
  /// **'Start Trip'**
  String get startTrip;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @areYouSureYouWantToStartTrip.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to start trip?'**
  String get areYouSureYouWantToStartTrip;

  /// No description provided for @yourAccountUnderReview.
  ///
  /// In en, this message translates to:
  /// **'Your account is under review'**
  String get yourAccountUnderReview;

  /// No description provided for @accountReviewMessage.
  ///
  /// In en, this message translates to:
  /// **'Your account is under review. You will be notified once your account is approved.'**
  String get accountReviewMessage;

  /// No description provided for @exit.
  ///
  /// In en, this message translates to:
  /// **'Exit'**
  String get exit;

  /// No description provided for @forgetPassword.
  ///
  /// In en, this message translates to:
  /// **'Forget Password'**
  String get forgetPassword;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @enterYourEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter your email'**
  String get enterYourEmail;

  /// No description provided for @endTrip.
  ///
  /// In en, this message translates to:
  /// **'End Trip'**
  String get endTrip;

  /// No description provided for @endTripConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to end the trip?'**
  String get endTripConfirmation;

  /// No description provided for @onRoute.
  ///
  /// In en, this message translates to:
  /// **'On Official Route'**
  String get onRoute;

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome Back'**
  String get welcomeBack;

  /// No description provided for @rememberMe.
  ///
  /// In en, this message translates to:
  /// **'Remember Me'**
  String get rememberMe;

  /// No description provided for @dontHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account? '**
  String get dontHaveAccount;

  /// No description provided for @signUp.
  ///
  /// In en, this message translates to:
  /// **'Sign Up'**
  String get signUp;

  /// No description provided for @logoutWarning.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to logout?'**
  String get logoutWarning;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get signOut;

  /// No description provided for @youNeedToLoginToContinue.
  ///
  /// In en, this message translates to:
  /// **'You need to login to continue.'**
  String get youNeedToLoginToContinue;

  /// No description provided for @emailAddress.
  ///
  /// In en, this message translates to:
  /// **'Email Address'**
  String get emailAddress;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get confirmPassword;

  /// No description provided for @signUpText.
  ///
  /// In en, this message translates to:
  /// **'Please fill in the form below to create a new account.'**
  String get signUpText;

  /// No description provided for @userName.
  ///
  /// In en, this message translates to:
  /// **'User Name'**
  String get userName;

  /// No description provided for @pleaseEnterValidEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email'**
  String get pleaseEnterValidEmail;

  /// No description provided for @pleaseEnterYourEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter email'**
  String get pleaseEnterYourEmail;

  /// No description provided for @lastActive.
  ///
  /// In en, this message translates to:
  /// **'Last active  '**
  String get lastActive;

  /// No description provided for @resetPassword.
  ///
  /// In en, this message translates to:
  /// **'Reset Password'**
  String get resetPassword;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @anyNotificationsYet.
  ///
  /// In en, this message translates to:
  /// **'Oops... There aren\'t any notifications yet.'**
  String get anyNotificationsYet;

  /// No description provided for @markAllNotificationsAsSeen.
  ///
  /// In en, this message translates to:
  /// **'Mark all notifications as seen'**
  String get markAllNotificationsAsSeen;

  /// No description provided for @markAllAsRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all as read'**
  String get markAllAsRead;

  /// No description provided for @no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @legalDocuments.
  ///
  /// In en, this message translates to:
  /// **'Legal Documents'**
  String get legalDocuments;

  /// No description provided for @firstName.
  ///
  /// In en, this message translates to:
  /// **'First Name'**
  String get firstName;

  /// No description provided for @lastName.
  ///
  /// In en, this message translates to:
  /// **'Last Name'**
  String get lastName;

  /// No description provided for @address.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get address;

  /// No description provided for @phoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Phone Number'**
  String get phoneNumber;

  /// No description provided for @driversLicenseNumber.
  ///
  /// In en, this message translates to:
  /// **'Driver\'s License Number'**
  String get driversLicenseNumber;

  /// No description provided for @pleaseEnter.
  ///
  /// In en, this message translates to:
  /// **'Please enter'**
  String get pleaseEnter;

  /// No description provided for @response.
  ///
  /// In en, this message translates to:
  /// **'Response'**
  String get response;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @submit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get submit;

  /// No description provided for @previous.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get previous;

  /// No description provided for @documentImage.
  ///
  /// In en, this message translates to:
  /// **'Document Image'**
  String get documentImage;

  /// No description provided for @documentExpiryDate.
  ///
  /// In en, this message translates to:
  /// **'Document Expiry Date'**
  String get documentExpiryDate;

  /// No description provided for @documentExpiryDateIsRequired.
  ///
  /// In en, this message translates to:
  /// **'Document expiry date is required'**
  String get documentExpiryDateIsRequired;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @noTransactionsYet.
  ///
  /// In en, this message translates to:
  /// **'Oops... There aren\'t any transactions yet.'**
  String get noTransactionsYet;

  /// No description provided for @requestDelete.
  ///
  /// In en, this message translates to:
  /// **'Request Delete'**
  String get requestDelete;

  /// No description provided for @requestDeleteMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to request account deletion? If you request account deletion, your account will be deleted after 3 days. You can cancel the request if you login to your account in the upcoming 3 days'**
  String get requestDeleteMessage;

  /// No description provided for @emailVerification.
  ///
  /// In en, this message translates to:
  /// **'Email Verification'**
  String get emailVerification;

  /// No description provided for @enterCode.
  ///
  /// In en, this message translates to:
  /// **'Enter the code sent to '**
  String get enterCode;

  /// No description provided for @invalidOtp.
  ///
  /// In en, this message translates to:
  /// **'Invalid OTP'**
  String get invalidOtp;

  /// No description provided for @resendCode.
  ///
  /// In en, this message translates to:
  /// **'Code resent'**
  String get resendCode;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @verify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get verify;

  /// No description provided for @weeklySchedule.
  ///
  /// In en, this message translates to:
  /// **'Weekly Schedule'**
  String get weeklySchedule;

  /// No description provided for @currentWeek.
  ///
  /// In en, this message translates to:
  /// **'Current Week'**
  String get currentWeek;

  /// No description provided for @previousWeek.
  ///
  /// In en, this message translates to:
  /// **'Prev Week'**
  String get previousWeek;

  /// No description provided for @nextWeek.
  ///
  /// In en, this message translates to:
  /// **'Next Week'**
  String get nextWeek;

  /// No description provided for @noTripsScheduledForThisDay.
  ///
  /// In en, this message translates to:
  /// **'No trips scheduled for this day'**
  String get noTripsScheduledForThisDay;

  /// No description provided for @noTripsScheduledForThisWeek.
  ///
  /// In en, this message translates to:
  /// **'No trips scheduled for this week'**
  String get noTripsScheduledForThisWeek;

  /// No description provided for @helpAndSupport.
  ///
  /// In en, this message translates to:
  /// **'Help & Support'**
  String get helpAndSupport;

  /// No description provided for @contactSupportIntro.
  ///
  /// In en, this message translates to:
  /// **'Contact support team for help with trips, account, or vehicle.'**
  String get contactSupportIntro;

  /// No description provided for @conversations.
  ///
  /// In en, this message translates to:
  /// **'Conversations'**
  String get conversations;

  /// No description provided for @startNewConversation.
  ///
  /// In en, this message translates to:
  /// **'Start New Conversation'**
  String get startNewConversation;

  /// No description provided for @noConversationsYet.
  ///
  /// In en, this message translates to:
  /// **'No conversations yet'**
  String get noConversationsYet;

  /// No description provided for @startConversationHint.
  ///
  /// In en, this message translates to:
  /// **'You can start a new conversation with support whenever needed.'**
  String get startConversationHint;

  /// No description provided for @noSupportNotifications.
  ///
  /// In en, this message translates to:
  /// **'No support notifications'**
  String get noSupportNotifications;

  /// No description provided for @supportNotificationsHint.
  ///
  /// In en, this message translates to:
  /// **'Support replies and updates will appear here when available.'**
  String get supportNotificationsHint;

  /// No description provided for @underReview.
  ///
  /// In en, this message translates to:
  /// **'Under Review'**
  String get underReview;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @closed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get closed;

  /// No description provided for @typeYourMessage.
  ///
  /// In en, this message translates to:
  /// **'Type your message...'**
  String get typeYourMessage;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @sendingMessagesWillBeEnabledLater.
  ///
  /// In en, this message translates to:
  /// **'Sending messages will be enabled once support service is connected.'**
  String get sendingMessagesWillBeEnabledLater;

  /// No description provided for @upcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get upcoming;

  /// No description provided for @running.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get running;

  /// No description provided for @completed.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get completed;

  /// No description provided for @cancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get cancelled;

  /// No description provided for @routeNameNotSpecified.
  ///
  /// In en, this message translates to:
  /// **'Route not specified'**
  String get routeNameNotSpecified;

  /// No description provided for @notAvailable.
  ///
  /// In en, this message translates to:
  /// **'Not available'**
  String get notAvailable;

  /// No description provided for @plateNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Plate'**
  String get plateNumberLabel;

  /// No description provided for @vehicleLabel.
  ///
  /// In en, this message translates to:
  /// **'Vehicle'**
  String get vehicleLabel;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @failedToLoadWeeklySchedule.
  ///
  /// In en, this message translates to:
  /// **'Failed to load weekly schedule'**
  String get failedToLoadWeeklySchedule;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @issueType.
  ///
  /// In en, this message translates to:
  /// **'Issue Type'**
  String get issueType;

  /// No description provided for @selectIssueType.
  ///
  /// In en, this message translates to:
  /// **'Please select issue type'**
  String get selectIssueType;

  /// No description provided for @subjectLabel.
  ///
  /// In en, this message translates to:
  /// **'Subject'**
  String get subjectLabel;

  /// No description provided for @detailsLabel.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get detailsLabel;

  /// No description provided for @fieldRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required'**
  String get fieldRequired;

  /// No description provided for @tripIssue.
  ///
  /// In en, this message translates to:
  /// **'Trip issue'**
  String get tripIssue;

  /// No description provided for @accountIssue.
  ///
  /// In en, this message translates to:
  /// **'Account issue'**
  String get accountIssue;

  /// No description provided for @vehicleIssue.
  ///
  /// In en, this message translates to:
  /// **'Vehicle issue'**
  String get vehicleIssue;

  /// No description provided for @documentsIssue.
  ///
  /// In en, this message translates to:
  /// **'Documents issue'**
  String get documentsIssue;

  /// No description provided for @technicalIssue.
  ///
  /// In en, this message translates to:
  /// **'Technical issue'**
  String get technicalIssue;

  /// No description provided for @otherIssue.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get otherIssue;

  /// No description provided for @noMessagesYet.
  ///
  /// In en, this message translates to:
  /// **'No messages yet'**
  String get noMessagesYet;

  /// No description provided for @chatHintText.
  ///
  /// In en, this message translates to:
  /// **'Messages with the support team will appear here once connected.'**
  String get chatHintText;

  /// No description provided for @homeNavTab.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get homeNavTab;

  /// No description provided for @servicesNavTab.
  ///
  /// In en, this message translates to:
  /// **'Services'**
  String get servicesNavTab;

  /// No description provided for @accountNavTab.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountNavTab;

  /// No description provided for @startLabel.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get startLabel;

  /// No description provided for @destinationLabel.
  ///
  /// In en, this message translates to:
  /// **'Destination'**
  String get destinationLabel;

  /// No description provided for @updateDocument.
  ///
  /// In en, this message translates to:
  /// **'Update Document'**
  String get updateDocument;

  /// No description provided for @sendForReview.
  ///
  /// In en, this message translates to:
  /// **'Send for Review'**
  String get sendForReview;

  /// No description provided for @updateUnderReview.
  ///
  /// In en, this message translates to:
  /// **'Update Pending Admin Review'**
  String get updateUnderReview;

  /// No description provided for @newVersionUnderReview.
  ///
  /// In en, this message translates to:
  /// **'A new version of this document was submitted and is under review.'**
  String get newVersionUnderReview;

  /// No description provided for @newVersionUnderReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'New Version Under Review'**
  String get newVersionUnderReviewTitle;

  /// No description provided for @documentUpdateSentSuccess.
  ///
  /// In en, this message translates to:
  /// **'Document update request submitted for review'**
  String get documentUpdateSentSuccess;

  /// No description provided for @documentUpdateRejected.
  ///
  /// In en, this message translates to:
  /// **'Document update request rejected'**
  String get documentUpdateRejected;

  /// No description provided for @rejectionReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Rejection Reason'**
  String get rejectionReasonLabel;

  /// No description provided for @reuploadDocument.
  ///
  /// In en, this message translates to:
  /// **'Re-upload Document'**
  String get reuploadDocument;

  /// No description provided for @updateDocumentAgain.
  ///
  /// In en, this message translates to:
  /// **'Update Document Again'**
  String get updateDocumentAgain;

  /// No description provided for @selectNewImage.
  ///
  /// In en, this message translates to:
  /// **'Select New Image'**
  String get selectNewImage;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take Photo'**
  String get takePhoto;

  /// No description provided for @chooseFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from Gallery'**
  String get chooseFromGallery;

  /// No description provided for @documentNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Document Number'**
  String get documentNumberLabel;

  /// No description provided for @expiryDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Expiry Date'**
  String get expiryDateLabel;

  /// No description provided for @pendingUpdateExistsError.
  ///
  /// In en, this message translates to:
  /// **'An update request is already under review for this document.'**
  String get pendingUpdateExistsError;

  /// No description provided for @pleaseSelectDocumentImage.
  ///
  /// In en, this message translates to:
  /// **'Please select the new document image'**
  String get pleaseSelectDocumentImage;

  /// No description provided for @requestedAtLabel.
  ///
  /// In en, this message translates to:
  /// **'Requested At'**
  String get requestedAtLabel;

  /// No description provided for @viewPendingVersion.
  ///
  /// In en, this message translates to:
  /// **'View Pending Version'**
  String get viewPendingVersion;

  /// No description provided for @offRouteWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'Off Official Route Warning'**
  String get offRouteWarningTitle;

  /// No description provided for @offRouteWarningBody.
  ///
  /// In en, this message translates to:
  /// **'Please return to the official route.'**
  String get offRouteWarningBody;

  /// No description provided for @nextStop.
  ///
  /// In en, this message translates to:
  /// **'Next Stop'**
  String get nextStop;

  /// No description provided for @remainingDistance.
  ///
  /// In en, this message translates to:
  /// **'Remaining Distance'**
  String get remainingDistance;

  /// No description provided for @estimatedTime.
  ///
  /// In en, this message translates to:
  /// **'ETA'**
  String get estimatedTime;

  /// No description provided for @navigation.
  ///
  /// In en, this message translates to:
  /// **'Navigation'**
  String get navigation;

  /// No description provided for @recenter.
  ///
  /// In en, this message translates to:
  /// **'Recenter'**
  String get recenter;

  /// No description provided for @routeNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Official route unavailable'**
  String get routeNotAvailable;

  /// No description provided for @locating.
  ///
  /// In en, this message translates to:
  /// **'Locating...'**
  String get locating;

  /// No description provided for @returnedToRoute.
  ///
  /// In en, this message translates to:
  /// **'Returned to Official Route'**
  String get returnedToRoute;

  /// No description provided for @startMoving.
  ///
  /// In en, this message translates to:
  /// **'Start Moving'**
  String get startMoving;

  /// No description provided for @timeRemainingToFirstStop.
  ///
  /// In en, this message translates to:
  /// **'Time remaining to first stop'**
  String get timeRemainingToFirstStop;

  /// No description provided for @requestLateStart.
  ///
  /// In en, this message translates to:
  /// **'Request Late Start'**
  String get requestLateStart;

  /// No description provided for @lateStartPendingAdminReview.
  ///
  /// In en, this message translates to:
  /// **'Late start request is pending admin review'**
  String get lateStartPendingAdminReview;

  /// No description provided for @lateStartRequestApproved.
  ///
  /// In en, this message translates to:
  /// **'Late start request approved'**
  String get lateStartRequestApproved;

  /// No description provided for @lateStartRequestRejected.
  ///
  /// In en, this message translates to:
  /// **'Late start request rejected'**
  String get lateStartRequestRejected;

  /// No description provided for @arrived.
  ///
  /// In en, this message translates to:
  /// **'Arrived'**
  String get arrived;

  /// No description provided for @arrivalWithin500mWarning.
  ///
  /// In en, this message translates to:
  /// **'Arrival can be confirmed within 500 meters of the stop'**
  String get arrivalWithin500mWarning;

  /// No description provided for @distanceToStop.
  ///
  /// In en, this message translates to:
  /// **'Distance to stop'**
  String get distanceToStop;

  /// No description provided for @waitingTimeAtStop.
  ///
  /// In en, this message translates to:
  /// **'Waiting time at stop'**
  String get waitingTimeAtStop;

  /// No description provided for @nextStopNavigationAfterWaiting.
  ///
  /// In en, this message translates to:
  /// **'Navigation to the next stop will begin after the waiting period'**
  String get nextStopNavigationAfterWaiting;

  /// No description provided for @arrivedAtStop.
  ///
  /// In en, this message translates to:
  /// **'Arrived at stop'**
  String get arrivedAtStop;

  /// No description provided for @stationPassengers.
  ///
  /// In en, this message translates to:
  /// **'Station Passengers'**
  String get stationPassengers;

  /// No description provided for @pending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get pending;

  /// No description provided for @boarded.
  ///
  /// In en, this message translates to:
  /// **'Boarded'**
  String get boarded;

  /// No description provided for @noShow.
  ///
  /// In en, this message translates to:
  /// **'No Show'**
  String get noShow;

  /// No description provided for @customerNotPresent.
  ///
  /// In en, this message translates to:
  /// **'Customer not present'**
  String get customerNotPresent;

  /// No description provided for @otherReason.
  ///
  /// In en, this message translates to:
  /// **'Other reason'**
  String get otherReason;

  /// No description provided for @amountDue.
  ///
  /// In en, this message translates to:
  /// **'Amount Due'**
  String get amountDue;

  /// No description provided for @cashCollected.
  ///
  /// In en, this message translates to:
  /// **'Cash Collected'**
  String get cashCollected;

  /// No description provided for @collectCash.
  ///
  /// In en, this message translates to:
  /// **'Collect Cash'**
  String get collectCash;

  /// No description provided for @viewPendingPassengers.
  ///
  /// In en, this message translates to:
  /// **'View Pending Passengers'**
  String get viewPendingPassengers;

  /// No description provided for @viewOutstandingPayments.
  ///
  /// In en, this message translates to:
  /// **'View Outstanding Payments'**
  String get viewOutstandingPayments;

  /// No description provided for @cantLeaveStopYet.
  ///
  /// In en, this message translates to:
  /// **'You Can\'t Leave This Stop Yet'**
  String get cantLeaveStopYet;

  /// No description provided for @cashCollectionPending.
  ///
  /// In en, this message translates to:
  /// **'There are uncollected cash payments'**
  String get cashCollectionPending;

  /// No description provided for @noPassengersAtStop.
  ///
  /// In en, this message translates to:
  /// **'No passengers are boarding from this stop'**
  String get noPassengersAtStop;

  /// No description provided for @enterReason.
  ///
  /// In en, this message translates to:
  /// **'Please enter no-show reason'**
  String get enterReason;

  /// No description provided for @online.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get online;

  /// No description provided for @myRating.
  ///
  /// In en, this message translates to:
  /// **'My Rating'**
  String get myRating;

  /// No description provided for @myPerformance.
  ///
  /// In en, this message translates to:
  /// **'My Performance'**
  String get myPerformance;

  /// No description provided for @rating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get rating;

  /// No description provided for @ratingsCount.
  ///
  /// In en, this message translates to:
  /// **'Ratings Count'**
  String get ratingsCount;

  /// No description provided for @totalTrips.
  ///
  /// In en, this message translates to:
  /// **'Total Trips'**
  String get totalTrips;

  /// No description provided for @completedTrips.
  ///
  /// In en, this message translates to:
  /// **'Completed Trips'**
  String get completedTrips;

  /// No description provided for @punctuality.
  ///
  /// In en, this message translates to:
  /// **'Punctuality'**
  String get punctuality;

  /// No description provided for @lateStarts.
  ///
  /// In en, this message translates to:
  /// **'Late Starts'**
  String get lateStarts;

  /// No description provided for @noRatingsYet.
  ///
  /// In en, this message translates to:
  /// **'No ratings yet'**
  String get noRatingsYet;

  /// No description provided for @notEnoughData.
  ///
  /// In en, this message translates to:
  /// **'Not enough data'**
  String get notEnoughData;

  /// No description provided for @unableToLoadPerformance.
  ///
  /// In en, this message translates to:
  /// **'Unable to load performance data'**
  String get unableToLoadPerformance;

  /// No description provided for @retryButton.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retryButton;

  /// No description provided for @ratings.
  ///
  /// In en, this message translates to:
  /// **'Ratings'**
  String get ratings;

  /// No description provided for @calculatingAddress.
  ///
  /// In en, this message translates to:
  /// **'Determining address...'**
  String get calculatingAddress;

  /// No description provided for @calculatingDistance.
  ///
  /// In en, this message translates to:
  /// **'Calculating distance...'**
  String get calculatingDistance;

  /// No description provided for @calculatingEta.
  ///
  /// In en, this message translates to:
  /// **'Calculating arrival...'**
  String get calculatingEta;

  /// No description provided for @unableToDetermineAddress.
  ///
  /// In en, this message translates to:
  /// **'Unable to determine address currently'**
  String get unableToDetermineAddress;

  /// No description provided for @unableToCalculateRoute.
  ///
  /// In en, this message translates to:
  /// **'Unable to calculate road distance currently'**
  String get unableToCalculateRoute;

  /// No description provided for @etaPrefix.
  ///
  /// In en, this message translates to:
  /// **'Arrival in '**
  String get etaPrefix;

  /// No description provided for @locationPermissionRequired.
  ///
  /// In en, this message translates to:
  /// **'Location Permission Required'**
  String get locationPermissionRequired;

  /// No description provided for @locationPermissionDescription.
  ///
  /// In en, this message translates to:
  /// **'BeepGo driver app requires location access for tracking during trips.'**
  String get locationPermissionDescription;

  /// No description provided for @locationServicesDisabled.
  ///
  /// In en, this message translates to:
  /// **'Location Services Disabled'**
  String get locationServicesDisabled;

  /// No description provided for @locationRequiredForTrip.
  ///
  /// In en, this message translates to:
  /// **'Location is required to continue the trip'**
  String get locationRequiredForTrip;

  /// No description provided for @locationRequiredForTripDesc.
  ///
  /// In en, this message translates to:
  /// **'Please enable Location to keep trip tracking active.'**
  String get locationRequiredForTripDesc;

  /// No description provided for @enableLocation.
  ///
  /// In en, this message translates to:
  /// **'Enable Location'**
  String get enableLocation;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get openSettings;

  /// No description provided for @locationRestored.
  ///
  /// In en, this message translates to:
  /// **'Location service restored'**
  String get locationRestored;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountWarning.
  ///
  /// In en, this message translates to:
  /// **'Your account will be permanently deleted within 3 days. You will be signed out now and will not be able to sign in again during that period.'**
  String get deleteAccountWarning;

  /// No description provided for @deleteAccountConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get deleteAccountConfirm;

  /// No description provided for @deleteAccountFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete your account. Please try again.'**
  String get deleteAccountFailed;

  /// No description provided for @deleteAccountSuccess.
  ///
  /// In en, this message translates to:
  /// **'Your account deletion request has been submitted. Your account will be permanently deleted within 3 days and you cannot sign in during that period.'**
  String get deleteAccountSuccess;

  /// No description provided for @accountPendingDeletion.
  ///
  /// In en, this message translates to:
  /// **'This account is scheduled for deletion and cannot sign in. Permanent deletion completes within 3 days.'**
  String get accountPendingDeletion;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'ar',
    'de',
    'en',
    'es',
    'fr',
    'hi',
    'it',
    'pt',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'hi':
      return AppLocalizationsHi();
    case 'it':
      return AppLocalizationsIt();
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
