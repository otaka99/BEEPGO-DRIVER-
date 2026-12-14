class Config {

  static bool localTest = false;

  static String webUrl = "beepgo.net/backend";
  static String serverUrl = "https://$webUrl";

  static String googleApikey = "AIzaSyCUTTM-LgpTOJcX9hcDzfC-Bkwg8bseGcY";
  static String systemName = "BeepGo Driver";
  static String systemVersion = "1.0.0";


  static var failedText = "Data failure. Please try again later";

  static var noInternetText = "No internet connection";

  static var notAuthenticatedText = "Your account is either disabled or deleted. Please logout and log in again!";

  static int timeOut = 15;

}
