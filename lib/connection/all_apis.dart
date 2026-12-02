
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:ezbusdriver/connection/response/devices_response.dart';
import 'package:ezbusdriver/connection/response/update_bus_location_response.dart';
import 'package:ezbusdriver/model/route_details.dart';
import 'package:http/http.dart';
import 'package:http/http.dart' as http;
import 'package:ezbusdriver/connection/response/settings_response.dart';
import 'package:ezbusdriver/connection/response/notifications_response.dart';
import 'package:ezbusdriver/connection/response/auth_response.dart';
import 'package:ezbusdriver/connection/response/trips_response.dart';
import 'package:ezbusdriver/model/trip.dart';
import 'package:ezbusdriver/model/user.dart';
import 'package:ezbusdriver/model/emergency_reason.dart';
import 'package:ezbusdriver/model/passenger_manifest.dart';
import 'package:ezbusdriver/model/stop_skip_request.dart';

import '../model/driver_data.dart';
import '../model/driver_performance.dart';
import '../model/trip_history_item.dart';
import '../utils/config.dart';
import 'response/payments_response.dart';

class LocationUploadException implements Exception {
  final int? statusCode;
  final String? code;
  final String message;
  final bool isRetryable;

  LocationUploadException(this.message, {this.statusCode, this.code, this.isRetryable = true});

  @override
  String toString() => message;
}

class ApiException implements Exception {
  final String message;
  final String? code;
  final int statusCode;
  final dynamic body;

  ApiException(this.message, {this.code, this.statusCode = 422, this.body});

  @override
  String toString() => message;
}

class ApiErrorMapper {
  static String toFriendlyMessage(dynamic error) {
    if (error is ApiException) {
      return error.message;
    }

    String errStr = error.toString().toLowerCase();

    if (errStr.contains('formatstatement') ||
        errStr.contains('formatexception') ||
        errStr.contains('doctype') ||
        errStr.contains('<html') ||
        errStr.contains('unexpected character')) {
      return "حدث خطأ غير متوقع في الخادم. حاول مرة أخرى.";
    }

    if (errStr.contains('timeout') || errStr.contains('time out')) {
      return "تعذر الاتصال بالخادم. تحقق من اتصال الإنترنت وحاول مرة أخرى.";
    }

    if (errStr.contains('socketexception') ||
        errStr.contains('failed host lookup') ||
        errStr.contains('connection refused') ||
        errStr.contains('network is unreachable')) {
      return "لا يوجد اتصال بالإنترنت. تحقق من الشبكة وحاول مرة أخرى.";
    }

    if (errStr.contains('500') || errStr.contains('internal server error')) {
      return "حدث خطأ في الخادم. حاول مرة أخرى بعد قليل.";
    }
    if (errStr.contains('503') || errStr.contains('service unavailable')) {
      return "الخدمة غير متاحة مؤقتًا. حاول مرة أخرى بعد قليل.";
    }

    if (errStr.contains('401') || errStr.contains('unauthenticated') || errStr.contains('unauthorized')) {
      return "انتهت جلسة تسجيل الدخول. يرجى تسجيل الدخول مرة أخرى.";
    }

    String cleanStr = error.toString().replaceAll(RegExp(r'^Exception:\s*'), '').trim();
    if (cleanStr.isNotEmpty && !cleanStr.contains('Instance of') && !cleanStr.contains('{') && !cleanStr.contains('<')) {
      return cleanStr;
    }

    return "حدث خطأ غير متوقع في الخادم. حاول مرة أخرى.";
  }
}

dynamic parseJsonResponse(http.Response resp) {
  final bodyStr = resp.body.trim();

  if (bodyStr.startsWith('<') || bodyStr.toLowerCase().contains('<!doctype html>')) {
    throw ApiException(
      "حدث خطأ غير متوقع في الخادم. حاول مرة أخرى.",
      code: "HTML_RESPONSE_ERROR",
      statusCode: resp.statusCode,
      body: bodyStr,
    );
  }

  dynamic decoded;
  try {
    decoded = jsonDecode(bodyStr);
  } catch (e) {
    throw ApiException(
      "حدث خطأ غير متوقع في الخادم. حاول مرة أخرى.",
      code: "JSON_PARSE_ERROR",
      statusCode: resp.statusCode,
      body: bodyStr,
    );
  }

  if (resp.statusCode >= 400) {
    String msg = "حدث خطأ في الخادم. حاول مرة أخرى بعد قليل.";
    String? code;

    if (decoded is Map<String, dynamic>) {
      code = decoded['code']?.toString();
      if (decoded['message'] != null && decoded['message'].toString().isNotEmpty) {
        msg = decoded['message'].toString();
      } else if (decoded['errors'] != null) {
        if (decoded['errors'] is Map) {
          final firstVal = (decoded['errors'] as Map).values.first;
          if (firstVal is List && firstVal.isNotEmpty) {
            msg = firstVal.first.toString();
          } else if (firstVal is String) {
            msg = firstVal;
          }
        } else if (decoded['errors'] is String) {
          msg = decoded['errors'];
        }
      }
    }

    if (resp.statusCode == 500) {
      msg = "حدث خطأ في الخادم. حاول مرة أخرى بعد قليل.";
    } else if (resp.statusCode == 503) {
      msg = "الخدمة غير متاحة مؤقتًا. حاول مرة أخرى بعد قليل.";
    } else if (resp.statusCode == 401) {
      msg = "انتهت جلسة تسجيل الدخول. يرجى تسجيل الدخول مرة أخرى.";
    }

    throw ApiException(msg, code: code, statusCode: resp.statusCode, body: decoded);
  }

  return decoded;
}

class ComplaintClosedException implements Exception {
  final String message;
  final String code;
  ComplaintClosedException([this.message = "تم إغلاق الشكوى من قبل الإدارة.", this.code = "COMPLAINT_CLOSED"]);
  @override
  String toString() => message;
}

class AllApis {
    static const String clientCapabilitiesHeader = 'X-BeepGo-Client-Capabilities';
    static const String clientCapabilitiesValue = 'explicit-departure,skip-approval';

    final http.Client? _httpClient;

    AllApis({http.Client? httpClient}) : _httpClient = httpClient;

    static Map<String, String> buildHeaders({
      String? token,
      bool json = true,
    }) {
      final headers = <String, String>{
        'Accept': 'application/json',
        clientCapabilitiesHeader: clientCapabilitiesValue,
      };
      if (json) {
        headers['Content-Type'] = 'application/json';
      }
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
      return headers;
    }

    static Map<String, String> buildMultipartHeaders({String? token}) {
      return buildHeaders(token: token, json: false);
    }

    Future<Response> _httpGet(Uri uri, {Map<String, String>? headers}) {
      final effectiveHeaders = <String, String>{
        clientCapabilitiesHeader: clientCapabilitiesValue,
        ...?headers,
      };
      final client = _httpClient;
      return client != null
          ? client.get(uri, headers: effectiveHeaders)
          : http.get(uri, headers: effectiveHeaders);
    }

    Future<Response> _httpPost(
      Uri uri, {
      Map<String, String>? headers,
      Object? body,
    }) {
      final effectiveHeaders = <String, String>{
        clientCapabilitiesHeader: clientCapabilitiesValue,
        ...?headers,
      };
      final client = _httpClient;
      return client != null
          ? client.post(uri, headers: effectiveHeaders, body: body)
          : http.post(uri, headers: effectiveHeaders, body: body);
    }

    Future<Response> _httpDelete(
      Uri uri, {
      Map<String, String>? headers,
      Object? body,
    }) {
      final effectiveHeaders = <String, String>{
        clientCapabilitiesHeader: clientCapabilitiesValue,
        ...?headers,
      };
      final client = _httpClient;
      return client != null
          ? client.delete(uri, headers: effectiveHeaders, body: body)
          : http.delete(uri, headers: effectiveHeaders, body: body);
    }

    Future<http.StreamedResponse> _httpSendMultipart(
      http.MultipartRequest request,
    ) {
      request.headers.putIfAbsent(
        clientCapabilitiesHeader,
        () => clientCapabilitiesValue,
      );
      final client = _httpClient;
      return client != null ? client.send(request) : request.send();
    }

    Future<Response> _executeJsonRequest(
      Future<Response> Function(http.Client? client) requestBuilder,
    ) async {
      try {
        return await requestBuilder(_httpClient).timeout(
          Duration(seconds: Config.timeOut),
          onTimeout: () {
            throw ApiException(
              "تعذر الاتصال بالخادم. تحقق من اتصال الإنترنت وحاول مرة أخرى.",
              code: "TIMEOUT",
              statusCode: 408,
            );
          },
        );
      } on ApiException {
        rethrow;
      } on SocketException {
        throw ApiException(
          "لا يوجد اتصال بالإنترنت. تحقق من الشبكة وحاول مرة أخرى.",
          code: "NETWORK_ERROR",
          statusCode: 503,
        );
      } on TimeoutException {
        throw ApiException(
          "تعذر الاتصال بالخادم. تحقق من اتصال الإنترنت وحاول مرة أخرى.",
          code: "TIMEOUT",
          statusCode: 408,
        );
      } on http.ClientException {
        throw ApiException(
          "تعذر الاتصال بالخادم. تحقق من اتصال الإنترنت وحاول مرة أخرى.",
          code: "NETWORK_ERROR",
          statusCode: 503,
        );
      }
    }

    Future<Response> _getJson(
      Uri uri, {
      required Map<String, String> headers,
    }) {
      return _executeJsonRequest(
        (_) => _httpGet(uri, headers: headers),
      );
    }

    Future<Response> _postJson(
      Uri uri, {
      required Map<String, String> headers,
      required String body,
    }) {
      return _executeJsonRequest(
        (_) => _httpPost(uri, headers: headers, body: body),
      );
    }

    Future<AuthResponse?> loginViaToken(String token, String deviceName,
        String firebaseToken) async {
        final params = {
            'token': token,
            'device_name': deviceName,
            'fcm_token': firebaseToken
        };

        final uri = getFullUrl('api/auth/loginViaToken');

        Response resp = await _httpPost(
            uri, headers: buildHeaders(),
            body: jsonEncode(params))
            .timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                throw ApiException("تعذر الاتصال بالخادم. تحقق من اتصال الإنترنت وحاول مرة أخرى.", statusCode: 408);
            },
        );

        var body = parseJsonResponse(resp);
        return AuthResponse.fromJson(body);
    }

    Future<AuthResponse?> verifyUser(String token, String deviceName) async {

        final uri = getFullUrl('api/auth/verify-user');

        final params = {
            'device_name': deviceName,
        };

        if(Config.localTest) {
            await Future.delayed(const Duration(seconds: 1));
        }

        Response resp = await _httpPost(uri,
            headers: buildHeaders(token: token),
            body: jsonEncode(params))
            .timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                throw ApiException("تعذر الاتصال بالخادم. تحقق من اتصال الإنترنت وحاول مرة أخرى.", statusCode: 408);
            },
        );

        var body = parseJsonResponse(resp);
        return AuthResponse.fromJson(body);
    }

    Future<AuthResponse?> createUser(String name, String token,
        String deviceName, String firebaseToken) async {
        final params = {
            'name': name,
            'token': token,
            'device_name': deviceName,
            'fcm_token': firebaseToken
        };

        final uri = getFullUrl('api/auth/createDriver');

        Response resp = await _httpPost(
            uri, headers: buildHeaders(),
            body: jsonEncode(params))
            .timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        try
        {
            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200) {
                return AuthResponse.fromJson(body);
            } else {
                var error = body["errors"] != null && body["errors"]["authentication"] != null ? body["errors"]["authentication"][0] : "Unexpected error";[0];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error);
            }
        }
        catch(e)
        {
            throw Exception(e.toString());
        }
    }


    Future<AuthResponse> getDriverData(String token) async {
        final uri = getFullUrl('api/drivers/get-driver-info');

        Response resp = await _httpGet(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        try {
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                return AuthResponse.fromJson(body);
            }
            else
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var error = body["errors"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
        catch(e)
        {
            throw Exception(e.toString());
        }
    }

    Future<DevicesResponse> getAllDevices(String token) async {
        final uri = getFullUrl('api/users/devices');

        Response resp = await _httpGet(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        try {
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                // If the server did return a 200 OK response,
                var devices = body["devices"];
                // then parse the JSON.
                return DevicesResponse.fromJson(devices);
            }
            else
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var error = body["errors"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
        catch(e)
        {
            throw Exception(e.toString());
        }

    }

    Future<String> deleteDevices(String token, String id,
        String deviceName) async {
        final params = {
            'id': id,
            'device_name': deviceName
        };

        final uri = getFullUrl('api/users/revokeToken', null);

        Response resp = await _httpDelete(uri,
            headers: buildHeaders(token: token),
            body: jsonEncode(params)).timeout(
            Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        var body = jsonDecode(resp.body);

        if (resp.statusCode == 200) {
            // If the server did return a 200 OK response,
            // then parse the JSON.
            return "";
        }
        else
        if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        }
        else {
            var error = body["errors"];
            // If the server did not return a 200 OK response,
            // then throw an exception.
            throw Exception(error.toString());
        }
    }

    Future<void> saveDriverData(String token, DriverData driverData, int submit) async {
        final params = driverData.toJson();
        params["submit"] = submit; //0 - save, 1 - submit
        if(Config.localTest) {
            await Future.delayed(const Duration(seconds: 3));
        }
        // token = token+"11";
        final uri = getFullUrl('api/drivers/save-driver-info');

        Response resp = await _httpPost(uri,
            headers: buildHeaders(token: token),
            body: jsonEncode(params))
            .timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });


        if (resp.statusCode != 200) {
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var body = jsonDecode(resp.body);
                var error = body["errors"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
    }

    Future<TripsResponse> getDriverTrips(String token) async {
        final uri = getFullUrl('api/drivers/get-driver-trips');

        if(Config.localTest)
        {
            await Future.delayed(const Duration(seconds: 2));
        }
        Response resp = await _httpGet(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        var body = jsonDecode(resp.body);

        if (resp.statusCode == 200) {
            // If the server did return a 200 OK response,
            var trips = body["trips"];
            // then parse the JSON.
            return TripsResponse.fromJson(trips);
        }
        else
        if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        }
        else {
            var error = body["errors"];
            // If the server did not return a 200 OK response,
            // then throw an exception.
            throw Exception(error.toString());
        }
    }


    Future<DbUser> updatePreferredPaymentMethod(
        String token, String paymentMethod, {
        String? accountNumber,
        String? routingNumber,
        String? accountHolderName,
        String? bankName,
        String? paypalEmail,
        String? instantTransferMobileNo,
        String? instantTransferMobileNetwork,
    }) async {
        String methodCode = "1";
        if (paymentMethod == "cash" || paymentMethod == "1") {
            methodCode = "1";
        } else if (paymentMethod == "bank_transfer" || paymentMethod == "2") {
            methodCode = "2";
        } else if (paymentMethod == "paypal" || paymentMethod == "3") {
            methodCode = "3";
        } else if (paymentMethod == "mobile_wallet" || paymentMethod == "4") {
            methodCode = "4";
        } else {
            methodCode = paymentMethod;
        }

        final params = {
            'preferred_payment_method': methodCode,
            'account_number': accountNumber ?? '',
            'routing_number': routingNumber ?? '',
            'beneficiary_name': accountHolderName ?? '',
            'beneficiary_address': bankName ?? '',
            'bank_name': bankName ?? '',
            'email': paypalEmail ?? '',
            'phone_number': instantTransferMobileNo ?? '',
            'network': instantTransferMobileNetwork ?? '',
        };
        final uri = getFullUrl('api/drivers/update-preferred-payment-method');

        if(Config.localTest)
            {
                await Future.delayed(const Duration(seconds: 2));
            }

        Response resp = await _httpPost(uri,
            headers: buildHeaders(token: token),
            body: jsonEncode(params))
            .timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });


        if (resp.statusCode == 200) {
            // then parse the JSON.
            var body = jsonDecode(resp.body);
            var user = body["user"];
            return DbUser.fromJson(user);
        } else
        if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        }
        else {
            var body = jsonDecode(resp.body);
            var error = body["errors"] ?? body["message"];
            // If the server did not return a 200 OK response,
            // then throw an exception.
            throw Exception(error.toString());
        }
    }

    //getPreferredPaymentMethod
    Future<DbUser> getPreferredPaymentMethod(String token) async
    {
        final uri = getFullUrl('api/drivers/get-preferred-payment-method');
        if(Config.localTest) {
            await Future.delayed(const Duration(seconds: 3));
        }

        Response resp = await _httpGet(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        try{
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                var body = jsonDecode(resp.body);
                var user = body["user"];
                return DbUser.fromJson(user);
            }
            else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                final msg = (body is Map && body['message'] != null)
                    ? body['message'].toString()
                    : ((body is Map && body['errors'] != null) ? body['errors'].toString() : 'HTTP ${resp.statusCode}');
                final code = (body is Map && body['code'] != null) ? body['code'].toString() : null;
                throw ApiException(msg, code: code, statusCode: resp.statusCode, body: body);
            }
        }
        on ApiException {
            rethrow;
        }
        catch(e){
            throw Exception(e.toString());
        }
    }

    Future<DbUser> updateProfile(String? token, String? address, String? telNumber) async {
        final params = {
            'address': address.toString(),
            'tel_number': telNumber.toString(),
        };
        //token = token+"11";
        final uri = getFullUrl('api/users/updateProfile', null);

        Response resp = await _httpPost(uri,
            headers: buildHeaders(token: token),
            body: jsonEncode(params))
            .timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });


        if (resp.statusCode == 200) {
            // then parse the JSON.
            var body = jsonDecode(resp.body);
            var user = body["user"];
            return DbUser.fromJson(user);
        } else
        if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        }
        else {
            var body = jsonDecode(resp.body);
            var error = body["errors"];
            // If the server did not return a 200 OK response,
            // then throw an exception.
            throw Exception(error.toString());
        }
    }

    Future<String> getTerms() async {
        final uri = getFullUrl('api/docs/terms');

        Response resp = await _httpGet(uri, headers: buildHeaders(json: false)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });


        if (resp.statusCode == 200) {
            // If the server did return a 200 OK response,
            var body = jsonDecode(resp.body);
            var terms = body["terms"];
            // then parse the JSON.
            return terms;
        } else {
            // If the server did not return a 200 OK response,
            // then throw an exception.
            throw Exception('Failed to load ResponseInfo ');
        }
    }

    Future<String?> uploadAvatar(String? token, String? avatarLocalFilePath) async {
        final uri = getFullUrl('api/users/upload-avatar');

        if(Config.localTest) {
            await Future.delayed(const Duration(seconds: 1));
        }

        try {
            var request = http.MultipartRequest('POST', uri);
            request.headers.addAll(buildMultipartHeaders(token: token));

            request.files.add(
                await http.MultipartFile.fromPath('avatar', avatarLocalFilePath!)
            );

            var streamedResponse = await _httpSendMultipart(request).timeout(
                Duration(seconds: Config.timeOut),
                onTimeout: () {
                    throw Exception('Time out. Please try again later');
                },
            );

            var resp = await http.Response.fromStream(streamedResponse);

            if (resp.statusCode == 200) {
                var body = jsonDecode(resp.body);
                var avatarUrl = body["avatar_url"];
                return avatarUrl;
            } else if (resp.statusCode == 401) {
                throw Exception("unauthenticated");
            } else {
                var body = jsonDecode(resp.body);
                var error = body["errors"] ?? body["message"];
                throw Exception(error.toString());
            }
        } catch (e) {
            throw Exception(e.toString());
        }
    }

    //Get RouteDetails
    Future<RouteDetails> getRouteDetails(String token, int? id) async {
        final uri = getFullUrl('api/routes/$id');

        if(Config.localTest) {
            await Future.delayed(const Duration(seconds: 1));
        }

        Response resp = await _httpGet(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        );
        try{
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                // If the server did return a 200 OK response,
                var details = body;
                // then parse the JSON.
                return RouteDetails.fromJson(details);
            }
            else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                final msg = (body is Map && body['message'] != null)
                    ? body['message'].toString()
                    : ((body is Map && body['errors'] != null) ? body['errors'].toString() : 'HTTP ${resp.statusCode}');
                final code = (body is Map && body['code'] != null) ? body['code'].toString() : null;
                throw ApiException(msg, code: code, statusCode: resp.statusCode, body: body);
            }
        }
        on ApiException {
            rethrow;
        }
        catch(e){
            throw Exception(e.toString());
        }
    }

    //updateBusLocation
    Future<UpdateBusLocationResponse> updateBusLocation(String token,
        int? tripId, double? lat,
        double? lng, double? speed) async
    {
        final params = {
            'planned_trip_id': tripId.toString(),
            'lat': lat.toString(),
            'lng': lng.toString(),
            'speed': speed.toString(),
        };

        final uri = getFullUrl('api/planned-trips/set-last-position');

        if(Config.localTest) {
            await Future.delayed(const Duration(seconds: 1));
        }

        Response resp;
        try {
            resp = await _httpPost(uri,
                headers: buildHeaders(token: token),
                body: jsonEncode(params))
                .timeout(Duration(seconds: Config.timeOut),
                onTimeout: () {
                    throw LocationUploadException(
                      'Time out. Please try again later',
                      isRetryable: true,
                    );
                });
        } on LocationUploadException {
            rethrow;
        } catch (e) {
            throw LocationUploadException(e.toString(), isRetryable: true);
        }

        if (resp.statusCode == 200) {
            try {
                final details = jsonDecode(resp.body);
                return UpdateBusLocationResponse.fromJson(details);
            } catch (e) {
                throw LocationUploadException(
                  e.toString(),
                  statusCode: resp.statusCode,
                  isRetryable: false,
                );
            }
        }

        if (resp.statusCode == 401) {
            throw LocationUploadException(
              'unauthenticated',
              statusCode: 401,
              isRetryable: false,
            );
        }

        String errorMessage = 'HTTP ${resp.statusCode}';
        String? errorCode;
        try {
            final body = jsonDecode(resp.body);
            if (body is Map) {
                if (body['message'] != null) {
                    errorMessage = body['message'].toString();
                }
                if (body['code'] != null) {
                    errorCode = body['code'].toString();
                }
            }
        } catch (_) {}

        final bool retryable = resp.statusCode >= 500 || resp.statusCode == 408 || resp.statusCode == 429;
        throw LocationUploadException(
          errorMessage,
          statusCode: resp.statusCode,
          code: errorCode,
          isRetryable: retryable,
        );
    }

    //pickupPassenger
    Future<UpdateBusLocationResponse> pickupPassenger(String token,
        String? ticketNumber, int? tripId,
        double? lat, double? lng, double? speed) async
    {
        final params = {
            'ticket_number': ticketNumber.toString(),
            'planned_trip_id': tripId.toString(),
            'lat': lat.toString(),
            'lng': lng.toString(),
            'speed': speed.toString(),
        };

        final uri = getFullUrl('api/planned-trips/pick-up');

        if (Config.localTest) {
            await Future.delayed(const Duration(seconds: 1));
        }

        Response resp = await _httpPost(uri,
            headers: buildHeaders(token: token),
            body: jsonEncode(params))
            .timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        try {
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                // If the server did return a 200 OK response,
                var details = body;
                // then parse the JSON.
                return UpdateBusLocationResponse.fromJson(details);
            }
            else
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var error = body["message"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
        catch (e) {
            throw Exception(e.toString());
        }
    }

    Future<UpdateBusLocationResponse> dropOffPassengers(String token,
        int? tripId,
        double? lat, double? lng, double? speed) async
    {
        final params = {
            'planned_trip_id': tripId.toString(),
            'lat': lat.toString(),
            'lng': lng.toString(),
            'speed': speed.toString(),
        };

        final uri = getFullUrl('api/planned-trips/drop-off');

        if (Config.localTest) {
            await Future.delayed(const Duration(seconds: 1));
        }

        Response resp = await _httpPost(uri,
            headers: buildHeaders(token: token),
            body: jsonEncode(params))
            .timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        try {
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                // If the server did return a 200 OK response,
                var details = body;
                // then parse the JSON.
                return UpdateBusLocationResponse.fromJson(details);
            }
            else
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var error = body["message"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
        catch (e) {
            throw Exception(e.toString());
        }
    }

    // getTripDetails
    Future<Trip> getPlannedTripDetails(String token, int? id) async {

        final uri = getFullUrl('api/planned-trips/$id');

        if(Config.localTest) {
            await Future.delayed(const Duration(seconds: 1));
        }

        Response resp = await _httpGet(uri, headers: buildHeaders(token: token))
            .timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        );
        try{
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                // If the server did return a 200 OK response,
                var tripData = body["trip"] ?? body;
                if (tripData is Map) {
                    tripData = Map<String, dynamic>.from(tripData);
                    if (body["passengers_by_stop"] != null && tripData["passengers_by_stop"] == null) {
                        tripData["passengers_by_stop"] = body["passengers_by_stop"];
                    }
                    if (body["emergency_request"] != null && tripData["emergency_request"] == null) {
                        tripData["emergency_request"] = body["emergency_request"];
                    }
                }
                if (tripData is! Map || tripData['id'] == null) {
                    throw Exception('Invalid trip payload');
                }
                // then parse the JSON.
                return Trip.fromJson(tripData);
            }
            else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                final msg = (body is Map && body['message'] != null)
                    ? body['message'].toString()
                    : ((body is Map && body['errors'] != null) ? body['errors'].toString() : 'HTTP ${resp.statusCode}');
                final code = (body is Map && body['code'] != null) ? body['code'].toString() : null;
                throw ApiException(msg, code: code, statusCode: resp.statusCode, body: body);
            }
        }
        on ApiException {
            rethrow;
        }
        catch(e){
            throw Exception(e.toString());
        }
    }

    //start trip
    Future<void> startEndTrip(String token, int? id, int mode) async
    {
        final params = {
            'planned_trip_id': id.toString(),
            'mode': mode.toString(),
        };

        final uri = getFullUrl('api/planned-trips/start-stop');

        if(Config.localTest) {
            await Future.delayed(const Duration(seconds: 1));
        }

        Response resp = await _postJson(
            uri,
            headers: buildHeaders(token: token),
            body: jsonEncode(params),
        );

        parseJsonResponse(resp);
    }

    Future<String> requestDeleteAccount(String token) async {
        final uri = getFullUrl('api/users/request-delete-driver');

        if(Config.localTest) {
            await Future.delayed(const Duration(seconds: 1));
        }

        Response resp = await _httpPost(uri,
            headers: buildHeaders(token: token)).timeout(
            Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        var body = jsonDecode(resp.body);

        if (resp.statusCode == 200) {
            // If the server did return a 200 OK response,
            // then parse the JSON.
            return "";
        }
        else
        if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        }
        else {
            var error = body["errors"];
            error ??= body["message"];
            // If the server did not return a 200 OK response,
            // then throw an exception.
            throw Exception(error.toString());
        }
    }

    //getPayments
    Future<PaymentsResponse> getWalletPayments(String token) async {
        final uri = getFullUrl('api/drivers/wallet-payments');

        Response resp = await _httpGet(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        try {
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                // If the server did return a 200 OK response,
                // then parse the JSON.
                return PaymentsResponse.fromJson(body);
            }
            else
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var error = body["errors"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
        catch(e)
        {
            throw Exception(e.toString());
        }

    }

    //getDriverWalletPayments
    Future<Map<String, dynamic>> getDriverWalletPayments(String token) async {
        final uri = getFullUrl('api/drivers/wallet-payments');

        Response resp = await _httpGet(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        try {
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                return body;
            }
            else
            if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            }
            else {
                var error = body["errors"] ?? body["message"];
                // If the server did not return a 200 OK response,
                // then throw an exception.
                throw Exception(error.toString());
            }
        }
        catch(e)
        {
            throw Exception(e.toString());
        }
    }


    //To be included in the next release

    Future<SettingsResponse> getSettings(String token) async {
        final uri = getFullUrl('api/settings/customerSettings', null);

        Response resp = await _httpGet(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        var body = jsonDecode(resp.body);

        if (resp.statusCode == 200) {
            // If the server did return a 200 OK response,
            var settings = body["settings"];
            // then parse the JSON.
            return SettingsResponse.fromJson(settings);
        }
        else
        if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        }
        else {
            var error = body["errors"];
            // If the server did not return a 200 OK response,
            // then throw an exception.
            throw Exception(error.toString());
        }
    }

    /// ********************************************************************
    Future<NotificationsResponse> getNotifications(String token) async
    {
        Uri uri = getFullUrl('api/notifications/list-all');

        Response resp = await _httpGet(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });


        if (resp.statusCode == 200) {
            var body = jsonDecode(resp.body);
            // If the server did return a 200 OK response,
            var notifications = body["notifications"];
            // then parse the JSON.
            return NotificationsResponse.fromJson(notifications);
        }
        else
        if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        }
        else {
            var body = jsonDecode(resp.body);
            var error = body["errors"];
            // If the server did not return a 200 OK response,
            // then throw an exception.
            throw Exception(error.toString());
        }
    }

    Future<bool?> verifyOtp(String token, String? otp) async {

        final uri = getFullUrl('api/auth/verify-otp');

        final params = {
            'otp': otp,
        };

        if(Config.localTest) {
            await Future.delayed(const Duration(seconds: 1));
        }

        Response resp = await _httpPost(uri,
            headers: buildHeaders(token: token),
            body: jsonEncode(params))
            .timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        try{
            if (resp.statusCode == 200) {
                return true;
            } else {
                return false;
            }
        }
        catch(e)
        {
            throw Exception(e.toString());
        }
    }

    Future<String> markNotificationAsSeen(String token, int id) async {
        final params = {
            'id': id.toString(),
        };

        Uri uri = getFullUrl('api/notifications/mark-as-seen');

        Response resp = await _httpPost(uri,
            headers: buildHeaders(token: token),
            body: jsonEncode(params))
            .timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200) {
            // then parse the JSON.
            return "";
        } else
        if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        }
        else {
            var error = body["errors"];
            // If the server did not return a 200 OK response,
            // then throw an exception.
            throw Exception(error.toString());
        }
    }

    Future<String> markAllNotificationAsSeen(String token) async {
        //token = token+"11";
        Uri uri = getFullUrl('api/notifications/mark-all-as-seen');

        Response resp = await _httpPost(uri,
            headers: buildHeaders(token: token),)
            .timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                // time has run out, do what you wanted to do
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200) {
            // then parse the JSON.
            return "";
        } else
        if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        }
        else {
            var error = body["errors"];
            // If the server did not return a 200 OK response,
            // then throw an exception.
            throw Exception(error.toString());
        }
    }
    /// ********************************************************************

    getFullUrl(String s, [Map<String, String>? params]) {
        Uri uri;
        String webUrl = Config.webUrl;
        String? path;
        //get substring from first / if exists
        if (webUrl.contains("/")) {
            path = "${webUrl.substring(webUrl.indexOf("/"))}/";
            webUrl = webUrl.substring(0, webUrl.indexOf("/"));
        }
        if(path != null) {
            s = path + s;
        }

        if (Config.serverUrl.startsWith("https")) {
            uri = Uri.https(
                webUrl, s, params);
        } else {
            uri = Uri.http(
                webUrl, s, params);
        }
        return uri;
    }

    Future<Map<String, dynamic>> updateWorkingStatus(String token, String workingStatus) async {
        final params = {
            'working_status': workingStatus,
        };
        final uri = getFullUrl('api/drivers/update-working-status');

        Response resp;
        try {
            resp = await _httpPost(uri,
                headers: buildHeaders(token: token),
                body: jsonEncode(params))
                .timeout(Duration(seconds: Config.timeOut));
        } catch (e) {
            throw ApiException("تعذر تحديث حالة التشغيل، حاول مرة أخرى.");
        }

        try {
            var body = jsonDecode(resp.body);
            if (body is Map<String, dynamic>) {
                if (resp.statusCode == 200 || resp.statusCode == 201) {
                    return body;
                } else if (resp.statusCode == 422 || resp.statusCode == 400 || resp.statusCode == 409) {
                    if (body['code'] == 'DRIVER_HAS_TRIPS_TODAY' || body['can_go_inactive'] == false) {
                        return body;
                    }
                    var message = body["message"] ?? "تعذر تحديث حالة التشغيل، حاول مرة أخرى.";
                    throw ApiException(message.toString());
                } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                    throw ApiException("unauthenticated");
                } else {
                    var message = body["message"] ?? "تعذر تحديث حالة التشغيل، حاول مرة أخرى.";
                    throw ApiException(message.toString());
                }
            }
            return {'success': true};
        } catch (e) {
            if (e is ApiException) {
                rethrow;
            }
            throw ApiException("تعذر تحديث حالة التشغيل، حاول مرة أخرى.");
        }
    }

    Future<List<dynamic>> getDriverServices(String token, String serviceType, String? lang) async {
        final Map<String, String> params = {
            'service_type': serviceType,
        };
        if (lang != null) {
            params['lang'] = lang;
        }
        final uri = getFullUrl('api/drivers/services', params);

        Response resp = await _httpGet(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200) {
            return (body['services'] ?? []) as List<dynamic>;
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body["message"] ?? body["errors"] ?? 'Failed to load services';
            throw Exception(error.toString());
        }
    }

    Future<List<dynamic>> getFaqs(String token, String? lang) async {
        final Map<String, String> params = {};
        if (lang != null) {
            params['lang'] = lang;
        }
        final uri = getFullUrl('api/drivers/faqs', params);

        Response resp = await _httpGet(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200) {
            return (body['faqs'] ?? body['data'] ?? body) as List<dynamic>;
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body["message"] ?? body["errors"] ?? 'Failed to load FAQs';
            throw Exception(error.toString());
        }
    }

    Future<List<dynamic>> getComplaintSuggestions(String token, String? lang) async {
        final Map<String, String> params = {};
        if (lang != null) {
            params['lang'] = lang;
        }
        final uri = getFullUrl('api/drivers/complaint-suggestions', params);

        Response resp = await _httpGet(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200) {
            return (body['suggestions'] ?? []) as List<dynamic>;
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body["message"] ?? body["errors"] ?? 'Failed to load suggestions';
            throw Exception(error.toString());
        }
    }

    Future<Map<String, dynamic>> createSupportTicket(
        String token,
        Map<String, dynamic> body, {
        List<String>? attachmentPaths,
    }) async {
        final uri = getFullUrl('api/drivers/support-tickets');
        final request = http.MultipartRequest('POST', uri);
        request.headers.addAll(buildMultipartHeaders(token: token));

        body.forEach((key, val) {
            if (val != null) {
                request.fields[key] = val.toString();
            }
        });

        if (attachmentPaths != null && attachmentPaths.isNotEmpty) {
            for (final path in attachmentPaths) {
                final trimmed = path.trim();
                if (trimmed.isNotEmpty) {
                    request.files.add(await http.MultipartFile.fromPath('attachments[]', trimmed));
                }
            }
        }

        final uploadTimeout = Duration(
            seconds: Config.timeOut > 30 ? Config.timeOut : 30,
        );

        final streamed = await _httpSendMultipart(request).timeout(
            uploadTimeout,
            onTimeout: () {
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        final resp = await http.Response.fromStream(streamed);
        var decoded = jsonDecode(resp.body);
        if (resp.statusCode == 200 || resp.statusCode == 201) {
            return decoded as Map<String, dynamic>;
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = decoded["message"] ?? decoded["errors"] ?? 'Failed to submit ticket';
            throw Exception(error.toString());
        }
    }

    Future<List<dynamic>> getMySupportTickets(String token, String? lang) async {
        final Map<String, String> params = {};
        if (lang != null) {
            params['lang'] = lang;
        }
        final uri = getFullUrl('api/drivers/support-tickets', params);

        Response resp = await _httpGet(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200) {
            return (body['tickets'] ?? body['data'] ?? body) as List<dynamic>;
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body["message"] ?? body["errors"] ?? 'Failed to load tickets';
            throw Exception(error.toString());
        }
    }

    Future<Map<String, dynamic>> getSupportTicketDetails(String token, int id, String? lang) async {
        final Map<String, String> params = {};
        if (lang != null) {
            params['lang'] = lang;
        }
        final uri = getFullUrl('api/drivers/support-tickets/$id', params);

        Response resp = await _httpGet(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200) {
            return (body['ticket'] ?? body['data'] ?? body) as Map<String, dynamic>;
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body["message"] ?? body["errors"] ?? 'Failed to load ticket details';
            throw Exception(error.toString());
        }
    }

    Future<Map<String, dynamic>> replyToSupportTicket(
      String token,
      int id,
      String message, {
      String? imagePath,
    }) async {
      final uri = getFullUrl('api/drivers/support-tickets/$id/reply');
      final trimmedMessage = message.trim();
      final hasImage = imagePath != null && imagePath.trim().isNotEmpty;

      Response resp;
      if (hasImage) {
        try {
          final request = http.MultipartRequest('POST', uri);
          request.headers.addAll(buildMultipartHeaders(token: token));
          if (trimmedMessage.isNotEmpty) {
            request.fields['message'] = trimmedMessage;
          }
          request.files.add(
            await http.MultipartFile.fromPath('attachments[]', imagePath.trim()),
          );

          final uploadTimeout = Duration(
            seconds: Config.timeOut > 30 ? Config.timeOut : 30,
          );
          final streamed = await _httpSendMultipart(request)
              .timeout(
            uploadTimeout,
            onTimeout: () {
              throw ApiException(
                "تعذر الاتصال بالخادم. تحقق من اتصال الإنترنت وحاول مرة أخرى.",
                code: "TIMEOUT",
                statusCode: 408,
              );
            },
          );
          resp = await http.Response.fromStream(streamed);
        } on ApiException {
          rethrow;
        } on SocketException {
          throw ApiException(
            "لا يوجد اتصال بالإنترنت. تحقق من الشبكة وحاول مرة أخرى.",
            code: "NETWORK_ERROR",
            statusCode: 503,
          );
        } on TimeoutException {
          throw ApiException(
            "تعذر الاتصال بالخادم. تحقق من اتصال الإنترنت وحاول مرة أخرى.",
            code: "TIMEOUT",
            statusCode: 408,
          );
        } on http.ClientException {
          throw ApiException(
            "تعذر الاتصال بالخادم. تحقق من اتصال الإنترنت وحاول مرة أخرى.",
            code: "NETWORK_ERROR",
            statusCode: 503,
          );
        }
      } else {
        resp = await _postJson(
          uri,
          headers: buildHeaders(token: token),
          body: jsonEncode({'message': trimmedMessage}),
        );
      }

      dynamic decoded;
      try {
        decoded = resp.body.trim().isNotEmpty ? jsonDecode(resp.body) : {};
      } catch (_) {
        throw ApiException(
          "حدث خطأ غير متوقع في الخادم. حاول مرة أخرى.",
          statusCode: resp.statusCode,
        );
      }

      String code = '';
      String msg = '';
      if (decoded is Map) {
        code = decoded["code"]?.toString() ?? '';
        msg = decoded["message"]?.toString() ?? '';
        if (msg.isEmpty && decoded["errors"] is Map) {
          final errorsMap = decoded["errors"] as Map;
          for (final v in errorsMap.values) {
            if (v is List && v.isNotEmpty) {
              msg = v.first.toString();
              break;
            }
          }
        }
      }

      if (code == 'COMPLAINT_CLOSED' ||
          msg.contains('تم إغلاق الشكوى') ||
          msg.contains('closed')) {
        throw ComplaintClosedException(
          msg.isNotEmpty ? msg : "تم إغلاق الشكوى من قبل الإدارة.",
        );
      }

      if (resp.statusCode == 200 || resp.statusCode == 201) {
        return (decoded is Map<String, dynamic>) ? decoded : {'success': true};
      } else if (resp.statusCode == 401) {
        throw ApiException(
          "انتهت جلسة تسجيل الدخول. يرجى تسجيل الدخول مرة أخرى.",
          code: "UNAUTHENTICATED",
          statusCode: 401,
          body: decoded,
        );
      } else {
        throw ApiException(
          msg.isNotEmpty ? msg : "تعذر إرسال الرسالة، حاول مرة أخرى",
          code: code.isNotEmpty ? code : null,
          statusCode: resp.statusCode,
          body: decoded,
        );
      }
    }

    Future<List<EmergencyReason>> getEmergencyReasons(String token) async {
        final uri = getFullUrl('api/drivers/emergency-reasons');

        Response resp = await _httpGet(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        var body = jsonDecode(resp.body);
        if (resp.statusCode == 200) {
            final rawList = body['reasons'] ?? body['data'] ?? body;
            if (rawList is List) {
                return rawList.map((e) => EmergencyReason.fromJson(e)).toList();
            }
            return [];
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = body["message"] ?? body["errors"] ?? 'Failed to fetch emergency reasons';
            throw Exception(error.toString());
        }
    }

    Future<Map<String, dynamic>> sendEmergencyEndRequest(
      String token,
      int plannedTripId,
      String reason, {
      String? note,
    }) async {
        final uri = getFullUrl('api/drivers/trips/$plannedTripId/emergency-end-request');

        final payload = <String, dynamic>{
            'reason': reason,
        };
        if (note != null && note.trim().isNotEmpty) {
            payload['note'] = note.trim();
        }

        Response resp = await _httpPost(uri,
            headers: buildHeaders(token: token),
            body: jsonEncode(payload))
            .timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        var decoded = jsonDecode(resp.body);
        if (resp.statusCode == 200 || resp.statusCode == 201) {
            return (decoded is Map<String, dynamic>) ? decoded : {'message': 'Success'};
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            String msg = '';
            if (decoded is Map) {
                msg = decoded["message"]?.toString() ?? decoded["errors"]?.toString() ?? '';
            }
            if (resp.statusCode == 409 || resp.statusCode == 422 || resp.statusCode == 400) {
                if (msg.contains('already') || msg.contains('pending') || msg.contains('مراجعة') || msg.contains('بالفعل')) {
                    throw Exception("يوجد طلب إنهاء طوارئ قيد المراجعة بالفعل");
                }
            }
            if (msg.isNotEmpty) {
                throw Exception(msg);
            }
            throw Exception("تعذر إرسال طلب إنهاء الطوارئ، حاول مرة أخرى");
        }
    }

    Future<Map<String, dynamic>> updatePassengerBoardingStatus(
      String token,
      int reservationId,
      bool boarded,
    ) async {
        final uri = getFullUrl('api/drivers/reservations/$reservationId/boarding');

        final payload = {
            'boarded': boarded,
            'boarding_status': boarded ? 'boarded' : 'not_boarded',
        };

        Response resp = await _httpPost(uri,
            headers: buildHeaders(token: token),
            body: jsonEncode(payload))
            .timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        var decoded = jsonDecode(resp.body);
        if (resp.statusCode == 200 || resp.statusCode == 201) {
            return (decoded is Map<String, dynamic>) ? decoded : {'message': 'Success'};
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            var error = (decoded is Map) ? (decoded["message"] ?? decoded["errors"]) : null;
            throw Exception(error?.toString() ?? 'تعذر تحديث حالة الركوب، حاول مرة أخرى');
        }
    }

    Future<Map<String, dynamic>> sendDocumentReplacementRequest(
        String token,
        int documentId, {
        String? documentNumber,
        String? expiryDate,
        required String documentImageBase64,
    }) async {
        final uri = getFullUrl('api/drivers/documents/$documentId/replacement-request');

        final payload = <String, dynamic>{
            'document_image': documentImageBase64,
        };
        if (documentNumber != null && documentNumber.trim().isNotEmpty) {
            payload['document_number'] = documentNumber.trim();
        }
        if (expiryDate != null && expiryDate.trim().isNotEmpty) {
            payload['expiry_date'] = expiryDate.trim();
        }

        Response resp = await _httpPost(uri,
            headers: buildHeaders(token: token),
            body: jsonEncode(payload))
            .timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        var decoded = jsonDecode(resp.body);
        if (resp.statusCode == 200 || resp.statusCode == 201) {
            return (decoded is Map<String, dynamic>) ? decoded : {'success': true, 'message': 'Success'};
        } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
            throw Exception("unauthenticated");
        } else {
            String msg = '';
            if (decoded is Map) {
                msg = decoded["message"]?.toString() ?? decoded["errors"]?.toString() ?? '';
            }
            if (resp.statusCode == 422 || resp.statusCode == 409 || resp.statusCode == 400) {
                if (msg.contains('already') || msg.contains('pending') || msg.contains('مراجعة') || msg.contains('بالفعل')) {
                    throw Exception("يوجد طلب تحديث قيد المراجعة بالفعل لهذا المستند.");
                }
            }
            if (msg.isNotEmpty) {
                throw Exception(msg);
            }
            throw Exception("تعذر إرسال طلب تحديث المستند، حاول مرة أخرى");
        }
    }

    Future<List<dynamic>> getDocumentUpdateRequests(String token) async {
        final uri = getFullUrl('api/drivers/document-update-requests');

        Response resp = await _httpGet(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        try {
            var decoded = jsonDecode(resp.body);
            if (resp.statusCode == 200) {
                if (decoded is List) {
                    return decoded;
                } else if (decoded is Map && decoded['data'] is List) {
                    return decoded['data'];
                } else if (decoded is Map && decoded['requests'] is List) {
                    return decoded['requests'];
                }
                return [];
            } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw Exception("unauthenticated");
            } else {
                return [];
            }
        } catch (_) {
            return [];
        }
    }

    Future<Map<String, dynamic>> storeLateStartRequest(String token, int plannedTripId) async {
        final uri = getFullUrl('api/drivers/trips/$plannedTripId/late-start-request');

        Response resp = await _httpPost(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        try {
            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200 || resp.statusCode == 201) {
                return (body is Map<String, dynamic>) ? body : {'success': true};
            } else if (resp.statusCode == 401) {
                throw Exception("unauthenticated");
            } else {
                String msg = body["message"]?.toString() ?? "Failed to submit late start request";
                throw Exception(msg);
            }
        } catch (e) {
            throw Exception(e.toString());
        }
    }

    Future<Map<String, dynamic>> getLateStartRequestStatus(String token, int plannedTripId) async {
        final uri = getFullUrl('api/drivers/trips/$plannedTripId/late-start-request');

        Response resp = await _httpGet(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        try {
            var body = jsonDecode(resp.body);
            if (resp.statusCode == 200) {
                return (body is Map<String, dynamic>) ? body : {'success': true};
            } else if (resp.statusCode == 401) {
                throw Exception("unauthenticated");
            } else {
                return {'success': false};
            }
        } catch (e) {
            return {'success': false};
        }
    }

    Future<Map<String, dynamic>> confirmArrival(
      String token,
      int plannedTripId,
      double lat,
      double lng, {
      int? plannedTripDetailId,
    }) async {
        final params = <String, dynamic>{
            'planned_trip_id': plannedTripId,
            'lat': lat,
            'lng': lng,
            if (plannedTripDetailId != null)
              'planned_trip_detail_id': plannedTripDetailId,
        };

        final uri = getFullUrl('api/planned-trips/confirm-arrival');

        Response resp = await _postJson(
            uri,
            headers: buildHeaders(token: token),
            body: jsonEncode(params),
        );

        var body = parseJsonResponse(resp);
        return (body is Map<String, dynamic>) ? body : {'success': true};
    }

    Future<Map<String, dynamic>> departStop(
      String token, {
      required int plannedTripId,
      required int plannedTripDetailId,
      required String requestId,
    }) async {
      final params = <String, dynamic>{
        'planned_trip_id': plannedTripId,
        'planned_trip_detail_id': plannedTripDetailId,
        'request_id': requestId,
      };
      final uri = getFullUrl('api/planned-trips/depart-stop');
      final resp = await _postJson(
        uri,
        headers: buildHeaders(token: token),
        body: jsonEncode(params),
      );
      final body = parseJsonResponse(resp);
      return (body is Map<String, dynamic>) ? body : {'success': true};
    }

    Future<List<StopSkipRequest>> getSkipRequests(
      String token,
      int plannedTripId,
    ) async {
      final uri = getFullUrl('api/planned-trips/$plannedTripId/skip-requests');
      final resp = await _getJson(
        uri,
        headers: buildHeaders(token: token),
      );
      final body = parseJsonResponse(resp);
      if (body is Map<String, dynamic> && body['requests'] is List) {
        return (body['requests'] as List)
            .whereType<Map>()
            .map((e) => StopSkipRequest.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      return [];
    }

    Future<Map<String, dynamic>> withdrawSkipRequest(
      String token,
      int requestId,
    ) async {
      final uri = getFullUrl('api/planned-trips/skip-requests/$requestId/withdraw');
      final resp = await _postJson(
        uri,
        headers: buildHeaders(token: token),
        body: jsonEncode({}),
      );
      final body = parseJsonResponse(resp);
      return (body is Map<String, dynamic>) ? body : {'success': true};
    }

    Future<Map<String, dynamic>> acknowledgeSkipRequest(
      String token,
      int requestId,
    ) async {
      final uri = getFullUrl('api/planned-trips/skip-requests/$requestId/acknowledge');
      final resp = await _postJson(
        uri,
        headers: buildHeaders(token: token),
        body: jsonEncode({}),
      );
      final body = parseJsonResponse(resp);
      return (body is Map<String, dynamic>) ? body : {'success': true};
    }

    Future<Map<String, dynamic>> skipCurrentStop(
      String token, {
      required int plannedTripId,
      int? plannedTripDetailId,
      int? stopId,
      required String reasonCode,
      String? reasonText,
      required double lat,
      required double lng,
      required String photoPath,
      String? clientRequestId,
    }) async {
      final uri = getFullUrl('api/planned-trips/skip-stop');
      final request = http.MultipartRequest('POST', uri);
      request.headers.addAll(buildMultipartHeaders(token: token));
      request.fields['planned_trip_id'] = plannedTripId.toString();
      if (plannedTripDetailId != null) {
        request.fields['planned_trip_detail_id'] = plannedTripDetailId.toString();
      }
      if (stopId != null) {
        request.fields['stop_id'] = stopId.toString();
      }
      request.fields['reason_code'] = reasonCode;
      if (reasonText != null && reasonText.trim().isNotEmpty) {
        request.fields['reason_text'] = reasonText.trim();
      }
      if (clientRequestId != null && clientRequestId.trim().isNotEmpty) {
        request.fields['client_request_id'] = clientRequestId.trim();
      }
      request.fields['lat'] = lat.toString();
      request.fields['lng'] = lng.toString();
      request.files.add(
        await http.MultipartFile.fromPath('photo', photoPath),
      );

      final streamedResponse = await _httpSendMultipart(request).timeout(
        Duration(seconds: Config.timeOut),
        onTimeout: () {
          throw ApiException('انتهت مهلة الاتصال بالخادم، حاول مرة أخرى.', statusCode: 408);
        },
      );
      final resp = await http.Response.fromStream(streamedResponse);
      final body = parseJsonResponse(resp);
      return (body is Map<String, dynamic>) ? body : {'success': true};
    }

    Future<TripHistoryResponse> getTripHistory(String token, String type) async {
        final uri = getFullUrl('api/drivers/trip-history', {'type': type});

        Response resp = await _httpGet(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                throw Exception('Time out. Please try again later');
            },
        ).catchError((e) {
            throw Exception(e.toString());
        });

        try {
            var body = jsonDecode(resp.body);

            if (resp.statusCode == 200) {
                return TripHistoryResponse.fromJson(Map<String, dynamic>.from(body));
            } else if (resp.statusCode == 401 && resp.reasonPhrase == "Unauthorized") {
                throw ApiException("unauthenticated", statusCode: 401);
            } else {
                var message = body["message"] ?? "حدث خطأ أثناء جلب سجل الرحلات";
                var code = body["code"]?.toString();
                throw ApiException(message.toString(), code: code, statusCode: resp.statusCode, body: body);
            }
        } catch (e) {
            if (e is ApiException) rethrow;
            throw Exception(e.toString());
        }
    }

    Future<Map<String, dynamic>> resubmitDocuments(String token) async {
        final uri = getFullUrl('api/drivers/resubmit-documents');

        Response resp = await _httpPost(uri,
            headers: buildHeaders(token: token)).timeout(Duration(seconds: Config.timeOut));

        var body = parseJsonResponse(resp);
        if (resp.statusCode == 200) {
            return body is Map<String, dynamic> ? body : {'success': true};
        } else {
            var error = body["error"] ?? body["message"] ?? body["errors"];
            throw Exception(error.toString());
        }
    }

    Future<PassengerManifest> getPassengerManifest(String token, int plannedTripId) async {
        final uri = getFullUrl('api/drivers/trips/$plannedTripId/passenger-manifest');

        Response resp = await _getJson(
            uri,
            headers: buildHeaders(token: token),
        );

        var body = parseJsonResponse(resp);
        if (body is Map<String, dynamic>) {
            return PassengerManifest.fromJson(body);
        }
        throw ApiException("استجابة الخادم غير صالحة.", statusCode: 422);
    }

    Future<Map<String, dynamic>> markNoShow(
        String token,
        int reservationId,
        String reasonCode,
        String? reasonText,
    ) async {
        final uri = getFullUrl('api/drivers/reservations/$reservationId/no-show');

        final payload = <String, dynamic>{
            'reason_code': reasonCode,
        };
        if (reasonCode == 'other' || (reasonText != null && reasonText.trim().isNotEmpty)) {
            payload['reason_text'] = reasonText?.trim() ?? '';
        }

        Response resp = await _postJson(
            uri,
            headers: buildHeaders(token: token),
            body: jsonEncode(payload),
        );

        var body = parseJsonResponse(resp);
        return (body is Map<String, dynamic>) ? body : {'success': true};
    }

    Future<Map<String, dynamic>> collectCash(String token, int reservationId) async {
        final uri = getFullUrl('api/drivers/reservations/$reservationId/collect-cash');

        Response resp = await _postJson(
            uri,
            headers: buildHeaders(token: token),
            body: jsonEncode({}),
        );

        var body = parseJsonResponse(resp);
        return (body is Map<String, dynamic>) ? body : {'success': true};
    }

    Future<Map<String, dynamic>> markAlighted(String token, int reservationId) async {
        final uri = getFullUrl('api/drivers/reservations/$reservationId/alight');

        Response resp = await _postJson(
            uri,
            headers: buildHeaders(token: token),
            body: jsonEncode({}),
        );

        var body = parseJsonResponse(resp);
        return (body is Map<String, dynamic>) ? body : {'success': true};
    }

    Future<Map<String, dynamic>> bulkMarkAlighted(String token, int plannedTripId, int stopId) async {
        final uri = getFullUrl('api/drivers/trips/$plannedTripId/stops/$stopId/bulk-alight');

        Response resp = await _postJson(
            uri,
            headers: buildHeaders(token: token),
            body: jsonEncode({}),
        );

        var body = parseJsonResponse(resp);
        return (body is Map<String, dynamic>) ? body : {'success': true};
    }

    Future<DriverPerformance?> getDriverPerformanceSummary(String token) async {
        final uri = getFullUrl('api/drivers/performance-summary');

        Response resp = await _httpGet(uri,
            headers: buildHeaders(token: token))
            .timeout(Duration(seconds: Config.timeOut),
            onTimeout: () {
                throw ApiException("تعذر الاتصال بالخادم. تحقق من اتصال الإنترنت وحاول مرة أخرى.", statusCode: 408);
            },
        );

        var body = parseJsonResponse(resp);
        if (body is Map<String, dynamic> && body['performance'] != null) {
            return DriverPerformance.fromJson(Map<String, dynamic>.from(body['performance']));
        }
        return null;
    }

    /// FP-1 WP-H: Pre-trip captain readiness endpoint
    Future<Map<String, dynamic>> sendTripReadiness(
        String token,
        int plannedTripId,
        String status, {
        String? reason,
        int ringsCount = 1,
    }) async {
        final uri = getFullUrl('api/drivers/trips/$plannedTripId/readiness');

        Response resp = await _postJson(
            uri,
            headers: buildHeaders(token: token),
            body: jsonEncode({
                'status': status,
                'reason': reason,
                'rings_count': ringsCount,
            }),
        );

        var body = parseJsonResponse(resp);
        return (body is Map<String, dynamic>) ? body : {'success': true};
    }
}

