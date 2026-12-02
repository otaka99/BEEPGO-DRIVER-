class Config {

  static bool localTest = false;
  /// -------------------- EDIT THIS WITH YOURS -------------------------------------------------

  // Edit WEB_URL with your url. Example: yourdomain.com
  // static String webUrl = "ezbus.creativeapps.info/backend";
  // static String serverUrl = "https://$webUrl";
  static String webUrl = "beepgo.net/backend";
  static String serverUrl = "https://$webUrl";

  static String googleApikey = "AIzaSyCUTTM-LgpTOJcX9hcDzfC-Bkwg8bseGcY";
  static String systemName = "EzBus";
  static String systemVersion = "1.0.0";
  static String systemCompany = "CreativeApps";
  static String developerInfo = "Developed by $systemCompany";

  static String shareText = "Let's go anywhere with our smart bus system $systemName! It's simple, easy and secure app.";


  static var failedText = "Data failure. Please try again later";

  static var noInternetText = "No internet connection";

  static var notAuthenticatedText = "Your account is either disabled or deleted. Please logout and log in again!";

  static var noItem = "No item found";

  static int timeOut = 15;

  static String credits = "Icons and several images are made by vectorjuice from www.flaticon.com. See more at https://www.freepik.com/author/vectorjuice";

  static bool mustStartTripWhenCloseToFirstStop = false;
}
