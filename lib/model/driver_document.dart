import 'dart:convert';
import 'dart:io';

class DriverDocumentReplacement {
  int? id;
  String? documentName;
  String? documentNumber;
  String? expiryDate;
  String? remoteFilePath;
  String? status;
  String? requestedAt;
  String? reviewedAt;
  String? rejectionReason;

  DriverDocumentReplacement({
    this.id,
    this.documentName,
    this.documentNumber,
    this.expiryDate,
    this.remoteFilePath,
    this.status,
    this.requestedAt,
    this.reviewedAt,
    this.rejectionReason,
  });

  static DriverDocumentReplacement? fromJson(dynamic json) {
    if (json == null || json is! Map<String, dynamic>) return null;
    return DriverDocumentReplacement(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? ''),
      documentName: json['document_name']?.toString(),
      documentNumber: json['document_number']?.toString(),
      expiryDate: json['expiry_date']?.toString(),
      remoteFilePath: json['remote_file_path']?.toString() ?? json['document_image']?.toString(),
      status: json['status']?.toString(),
      requestedAt: json['requested_at']?.toString() ?? json['created_at']?.toString(),
      reviewedAt: json['reviewed_at']?.toString() ?? json['updated_at']?.toString(),
      rejectionReason: json['rejection_reason']?.toString(),
    );
  }
}

class DriverDocument {
  static bool isValidNationalId(String value) => RegExp(r'^[0-9]{14}$').hasMatch(value.trim());

  int? id;
  String? documentName, documentNumber, documentExpiryDate;
  String? documentLocalFilePath, documentRemoteFilePath;

  // Additive replacement fields
  bool hasPendingReplacement;
  int? pendingRequestId;
  DriverDocumentReplacement? pendingReplacement;
  String? latestRejectedReason;
  String? status;
  String? rejectionReason;
  
  DriverDocument({
    this.id,
    this.documentName,
    this.documentNumber,
    this.documentExpiryDate,
    this.documentLocalFilePath,
    this.documentRemoteFilePath,
    this.hasPendingReplacement = false,
    this.pendingRequestId,
    this.pendingReplacement,
    this.latestRejectedReason,
    this.status,
    this.rejectionReason,
  });

  Map<String, dynamic> toJson() {
    String imageBase64 = "";
    if (documentLocalFilePath != null && documentLocalFilePath!.isNotEmpty) {
      File uploadImage = File(documentLocalFilePath!);
      if (!uploadImage.existsSync()) {
        final docTitle = (documentName != null && documentName!.isNotEmpty) ? documentName! : "المستند";
        throw Exception("تعذر العثور على ملف $docTitle المرفوع محلياً. يرجى إعادة اختيار المستند.");
      }
      try {
        List<int> imageBytes = uploadImage.readAsBytesSync();
        if (imageBytes.isEmpty) {
          final docTitle = (documentName != null && documentName!.isNotEmpty) ? documentName! : "ملف المستند";
          throw Exception("ملف $docTitle فارغ (0 بايت). يرجى اختيار ملف صالح.");
        }
        imageBase64 = base64Encode(imageBytes);
      } catch (e) {
        if (e is Exception) {
          rethrow;
        }
        final docTitle = (documentName != null && documentName!.isNotEmpty) ? documentName! : "المستند";
        throw Exception("فشل قراءة صورة $docTitle: ${e.toString()}");
      }
    }
    return {
      'id': id,
      'document_name': documentName,
      'document_number': documentNumber,
      'expiry_date': documentExpiryDate,
      'local_file_path': documentLocalFilePath,
      'remote_file_path': documentRemoteFilePath,
      'document_image': imageBase64,
      'status': status,
      'rejection_reason': rejectionReason,
    };
  }

  static DriverDocument fromJson(json) {
    bool hasPending = false;
    if (json['has_pending_replacement'] == true ||
        json['has_pending_replacement'] == 1 ||
        json['has_pending_replacement'] == '1' ||
        json['has_pending_replacement'] == 'true') {
      hasPending = true;
    }

    int? pendingReqId;
    if (json['pending_request_id'] != null) {
      pendingReqId = json['pending_request_id'] is int
          ? json['pending_request_id']
          : int.tryParse(json['pending_request_id'].toString());
    }

    DriverDocumentReplacement? pendingRep;
    if (json['pending_replacement'] != null) {
      pendingRep = DriverDocumentReplacement.fromJson(json['pending_replacement']);
      if (pendingRep?.status == 'pending') {
        hasPending = true;
      }
    }

    String? docStatus = json['status']?.toString();
    String? latestRej = json['rejection_reason']?.toString() ??
        json['latest_rejected_reason']?.toString();

    return DriverDocument(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? ''),
      documentName: json['document_name']?.toString(),
      documentNumber: json['document_number']?.toString(),
      documentExpiryDate: json['expiry_date']?.toString(),
      documentLocalFilePath: json['local_file_path']?.toString(),
      documentRemoteFilePath: json['remote_file_path']?.toString(),
      hasPendingReplacement: hasPending,
      pendingRequestId: pendingReqId,
      pendingReplacement: pendingRep,
      latestRejectedReason: latestRej,
      status: docStatus,
      rejectionReason: latestRej,
    );
  }
}
