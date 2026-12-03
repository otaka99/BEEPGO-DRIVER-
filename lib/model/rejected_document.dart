class RejectedDocument {
  final int? documentId;
  final String? documentName;
  final String? status;
  final String? rejectionReason;
  final String? latestFilePath;

  RejectedDocument({
    this.documentId,
    this.documentName,
    this.status,
    this.rejectionReason,
    this.latestFilePath,
  });

  factory RejectedDocument.fromJson(Map<String, dynamic> json) {
    return RejectedDocument(
      documentId: json['document_id'] is int
          ? json['document_id']
          : int.tryParse(json['document_id']?.toString() ?? ''),
      documentName: json['document_name']?.toString() ?? json['name']?.toString(),
      status: json['status']?.toString() ?? 'rejected',
      rejectionReason: json['rejection_reason']?.toString() ?? json['reason']?.toString(),
      latestFilePath: json['latest_file_path']?.toString() ?? json['remote_file_path']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'document_id': documentId,
      'document_name': documentName,
      'status': status,
      'rejection_reason': rejectionReason,
      'latest_file_path': latestFilePath,
    };
  }
}
