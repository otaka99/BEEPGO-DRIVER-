import 'driver_document.dart';
import 'rejected_document.dart';

class DriverData
{
  String? firstName, lastName, phoneNumber, address, email, licenseNumber;
  String? responseMessage;
  List<dynamic>? documents;
  String? driverType;
  String? vehicleType;
  String? vehicleLicenseNumber;
  String? license;
  String? workingStatus;
  String? currentActiveStatus;
  bool? canGoInactive;
  String? inactiveBlockReason;

  bool? hasRejectedRequiredDocuments;
  bool? hasPendingDocumentReplacements;
  String? documentReviewState;
  bool? canUseDriverApp;
  bool? activeTripException;
  List<RejectedDocument>? rejectedDocuments;

  DriverData(
      {
        this.firstName,
        this.lastName,
        this.phoneNumber,
        this.address,
        this.email,
        this.licenseNumber,
        this.documents,
        this.responseMessage,
        this.driverType,
        this.vehicleType,
        this.vehicleLicenseNumber,
        this.license,
        this.workingStatus,
        this.currentActiveStatus,
        this.canGoInactive,
        this.inactiveBlockReason,
        this.hasRejectedRequiredDocuments,
        this.hasPendingDocumentReplacements,
        this.documentReviewState,
        this.canUseDriverApp,
        this.activeTripException,
        this.rejectedDocuments,
      });

  Map<String, dynamic> toJson() {
    return {
      'first_name': firstName,
      'last_name': lastName,
      'phone_number': phoneNumber,
      'address': address,
      'email': email,
      'license_number': licenseNumber,
      'response': responseMessage,
      'documents': documents?.map((p) => p.toJson()).toList(),
      'driver_type': driverType,
      'vehicle_type': vehicleType,
      'vehicle_license_number': vehicleLicenseNumber,
      'license': license,
      'working_status': workingStatus,
      'current_active_status': currentActiveStatus,
      'can_go_inactive': canGoInactive,
      'inactive_block_reason': inactiveBlockReason,
      'has_rejected_required_documents': hasRejectedRequiredDocuments,
      'has_pending_document_replacements': hasPendingDocumentReplacements,
      'document_review_state': documentReviewState,
      'can_use_driver_app': canUseDriverApp,
      'active_trip_exception': activeTripException,
      'rejected_documents': rejectedDocuments?.map((p) => p.toJson()).toList(),
    };
  }

  static DriverData fromJson(json) {
    final activeStatus = json['current_active_status']?.toString() ?? json['working_status']?.toString() ?? json['workingStatus']?.toString();
    final canInactive = json['can_go_inactive'] == null
        ? true
        : (json['can_go_inactive'] is bool
            ? json['can_go_inactive']
            : (json['can_go_inactive'].toString() == 'true' || json['can_go_inactive'] == 1));
    final blockReason = json['inactive_block_reason']?.toString();

    final hasRejected = json['has_rejected_required_documents'] == true ||
        json['has_rejected_required_documents'] == 1 ||
        json['has_rejected_required_documents'] == 'true';
    final hasPending = json['has_pending_document_replacements'] == true ||
        json['has_pending_document_replacements'] == 1 ||
        json['has_pending_document_replacements'] == 'true';
    final docReviewState = json['document_review_state']?.toString();

    final canUseApp = json['can_use_driver_app'] == null
        ? true
        : (json['can_use_driver_app'] is bool
            ? json['can_use_driver_app']
            : (json['can_use_driver_app'].toString() == 'true' || json['can_use_driver_app'] == 1));
    final tripException = json['active_trip_exception'] == true ||
        json['active_trip_exception'] == 1 ||
        json['active_trip_exception'] == 'true';

    List<RejectedDocument>? rejDocs;
    if (json['rejected_documents'] != null && json['rejected_documents'] is List) {
      rejDocs = (json['rejected_documents'] as List)
          .map((i) => RejectedDocument.fromJson(Map<String, dynamic>.from(i)))
          .toList();
    }

    return DriverData(
      firstName: json['first_name'],
      lastName: json['last_name'],
      phoneNumber: json['phone_number'],
      address: json['address'],
      email: json['email'],
      licenseNumber: json['license_number'],
      responseMessage: json['response'],
      documents: json['documents'] != null ? (json['documents'] as List).map((i) => DriverDocument.fromJson(i)).toList() : null,
      driverType: json['driver_type'],
      vehicleType: json['vehicle_type'] != null 
          ? (json['vehicle_type'] is Map 
              ? (json['vehicle_type']['name_ar'] ?? json['vehicle_type']['name_en'] ?? json['vehicle_type']['name'])?.toString()
              : json['vehicle_type'].toString())
          : null,
      vehicleLicenseNumber: json['vehicle_license_number']?.toString(),
      license: json['license']?.toString() ?? json['vehicle_license_number']?.toString(),
      workingStatus: activeStatus,
      currentActiveStatus: activeStatus,
      canGoInactive: canInactive,
      inactiveBlockReason: blockReason,
      hasRejectedRequiredDocuments: hasRejected,
      hasPendingDocumentReplacements: hasPending,
      documentReviewState: docReviewState,
      canUseDriverApp: canUseApp,
      activeTripException: tripException,
      rejectedDocuments: rejDocs,
    );
  }

}