import 'package:beepgo_driver/model/driver_data.dart';
import 'package:beepgo_driver/model/my_notification.dart';
import 'package:beepgo_driver/model/setting.dart';
import 'package:beepgo_driver/model/user.dart';
import 'package:beepgo_driver/model/rejected_document.dart';

class AuthResponse {
  DbUser? user;
  String? token;
  List<MyNotification>? userNotifications = [];
  DriverData? driverData;
  Setting? settings;

  AuthResponse({this.user, this.driverData, this.token, this.userNotifications, this.settings});

  factory AuthResponse.fromJson(json) {
    if (json == null || json is! Map) {
      return AuthResponse();
    }
    List<dynamic>? notificationsList = json['user_notifications'] ?? json['notifications'];

    DbUser? user = json['user_data'] != null
        ? DbUser.fromJson(json['user_data'])
        : (json['user'] != null ? DbUser.fromJson(json['user']) : null);

    DriverData? driverData = json['driver_data'] != null
        ? DriverData.fromJson(json['driver_data'])
        : (json['driver'] != null ? DriverData.fromJson(json['driver']) : null);

    driverData ??= DriverData();

    // If root level contains restriction flags, hydrate driverData with them
    if (json['has_rejected_required_documents'] != null) {
      driverData.hasRejectedRequiredDocuments = json['has_rejected_required_documents'] == true ||
          json['has_rejected_required_documents'] == 1 ||
          json['has_rejected_required_documents'] == 'true';
    }
    if (json['can_use_driver_app'] != null) {
      driverData.canUseDriverApp = json['can_use_driver_app'] is bool
          ? json['can_use_driver_app']
          : (json['can_use_driver_app'].toString() == 'true' || json['can_use_driver_app'] == 1);
    }
    if (json['active_trip_exception'] != null) {
      driverData.activeTripException = json['active_trip_exception'] == true ||
          json['active_trip_exception'] == 1 ||
          json['active_trip_exception'] == 'true';
    }
    if (json['rejected_documents'] != null && json['rejected_documents'] is List) {
      driverData.rejectedDocuments = (json['rejected_documents'] as List)
          .map((i) => RejectedDocument.fromJson(Map<String, dynamic>.from(i)))
          .toList();
    }

    // If bus object exists at root or in driver_data or user_data, attach to user if user.bus is null
    var rootBus = DbUser.parseBusMap(json) ??
        DbUser.parseBusMap(json['driver_data']) ??
        DbUser.parseBusMap(json['user_data']) ??
        DbUser.parseBusMap(json['driver']) ??
        DbUser.parseBusMap(json['user']);

    if (rootBus != null) {
      user ??= DbUser();
      user.bus = rootBus;
    }

    if (user != null) {
      user.registeredLicense ??= driverData.license ?? driverData.vehicleLicenseNumber;
      user.registeredVehicleType ??= driverData.vehicleType;
    }

    if (json['current_active_status'] != null || json['can_go_inactive'] != null || json['inactive_block_reason'] != null) {
      if (json['current_active_status'] != null) {
        driverData.workingStatus = json['current_active_status'].toString();
        driverData.currentActiveStatus = json['current_active_status'].toString();
      }
      if (json['can_go_inactive'] != null) {
        driverData.canGoInactive = json['can_go_inactive'] is bool
            ? json['can_go_inactive']
            : (json['can_go_inactive'].toString() == 'true' || json['can_go_inactive'] == 1);
      }
      if (json['inactive_block_reason'] != null) {
        driverData.inactiveBlockReason = json['inactive_block_reason'].toString();
      }
    }

    return AuthResponse(
      user: user,
      token: json['token']?.toString(),
      userNotifications: notificationsList?.map((p) => MyNotification.fromJson(p)).toList(),
      settings: json['settings'] != null ? Setting.fromJson(json['settings']) : null,
      driverData: driverData,
    );
  }
}