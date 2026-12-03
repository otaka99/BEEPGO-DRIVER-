import '../utils/config.dart';
import '../utils/support_attachment_helper.dart';

class SupportTicketAttachment {
  final int id;
  final int ticketId;
  final int? messageId;
  final String fileName;
  final String? mimeType;
  final int? fileSize;
  final bool isInternal;
  final String? driverDownloadUrl;
  final String? createdAt;

  const SupportTicketAttachment({
    required this.id,
    required this.ticketId,
    this.messageId,
    required this.fileName,
    this.mimeType,
    this.fileSize,
    this.isInternal = false,
    this.driverDownloadUrl,
    this.createdAt,
  });

  bool get isImage => SupportAttachmentHelper.isImageAttachment(
        mimeType: mimeType,
        fileName: fileName,
      );

  String resolveUrl([String? serverUrl]) {
    return SupportAttachmentHelper.resolveAttachmentUrl(
      serverUrl: serverUrl ?? Config.serverUrl,
      driverDownloadUrl: driverDownloadUrl,
      ticketId: ticketId,
      attachmentId: id,
    );
  }

  factory SupportTicketAttachment.fromJson(
    Map<String, dynamic> json, {
    int? fallbackTicketId,
  }) {
    final parsedId =
        json['id'] != null ? int.tryParse(json['id'].toString()) ?? 0 : 0;
    final parsedTicketId = json['ticket_id'] != null
        ? int.tryParse(json['ticket_id'].toString()) ?? (fallbackTicketId ?? 0)
        : (fallbackTicketId ?? 0);
    return SupportTicketAttachment(
      id: parsedId,
      ticketId: parsedTicketId,
      messageId: json['message_id'] != null
          ? int.tryParse(json['message_id'].toString())
          : null,
      fileName: json['file_name']?.toString() ?? 'image.jpg',
      mimeType: json['mime_type']?.toString(),
      fileSize: json['file_size'] != null
          ? int.tryParse(json['file_size'].toString())
          : null,
      isInternal: json['is_internal'] == true || json['is_internal'] == 1,
      driverDownloadUrl: json['driver_download_url']?.toString(),
      createdAt: json['created_at']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'ticket_id': ticketId,
      'message_id': messageId,
      'file_name': fileName,
      'mime_type': mimeType,
      'file_size': fileSize,
      'is_internal': isInternal,
      'driver_download_url': driverDownloadUrl,
      'created_at': createdAt,
    };
  }
}

class SupportTicketMessage {
  final int? id;
  final String senderType; // 'driver' or 'admin'
  final String message;
  final String? createdAt;
  final List<SupportTicketAttachment> attachments;

  SupportTicketMessage({
    this.id,
    required this.senderType,
    required this.message,
    this.createdAt,
    this.attachments = const [],
  });

  bool get isDriver => senderType.toLowerCase() == 'driver';

  factory SupportTicketMessage.fromJson(
    Map<String, dynamic> json, {
    int? fallbackTicketId,
  }) {
    final parsedAttachments = <SupportTicketAttachment>[];
    final rawAttachments = json['attachments'];
    if (rawAttachments is List) {
      for (final item in rawAttachments) {
        if (item is Map<String, dynamic>) {
          final parsed = SupportTicketAttachment.fromJson(
            item,
            fallbackTicketId: fallbackTicketId,
          );
          if (!parsed.isInternal) {
            parsedAttachments.add(parsed);
          }
        }
      }
    }

    return SupportTicketMessage(
      id: json['id'] != null ? int.tryParse(json['id'].toString()) : null,
      senderType: json['sender_type']?.toString() ??
          ((json['is_from_driver'] == true || json['is_driver'] == true) ? 'driver' : 'admin'),
      message: json['message']?.toString() ?? json['content']?.toString() ?? json['text']?.toString() ?? '',
      createdAt: json['created_at']?.toString() ?? json['createdAt']?.toString(),
      attachments: parsedAttachments,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sender_type': senderType,
      'message': message,
      'created_at': createdAt,
      'attachments': attachments.map((a) => a.toJson()).toList(),
    };
  }
}

class DriverSupportTicketItem {
  final int id;
  final String? ticketCode;
  final int? plannedTripId;
  final String ticketType;
  final String category;
  final String? title;
  final String description;
  final String status;
  final String? priority;
  final String? adminReply;
  final String? repliedAt;
  final String? createdAt;
  final String? driverReadAt;
  final int? suggestionId;
  final List<SupportTicketMessage> messages;

  DriverSupportTicketItem({
    required this.id,
    this.ticketCode,
    this.plannedTripId,
    required this.ticketType,
    required this.category,
    this.title,
    required this.description,
    required this.status,
    this.priority,
    this.adminReply,
    this.repliedAt,
    this.createdAt,
    this.driverReadAt,
    this.suggestionId,
    this.messages = const [],
  });

  String get displayCode => (ticketCode != null && ticketCode!.isNotEmpty)
      ? ticketCode!
      : 'DRV-${id.toString().padLeft(6, '0')}';

  bool get isClosed => status.toLowerCase() == 'closed';
  bool get isActive => !isClosed;

  factory DriverSupportTicketItem.fromJson(Map<String, dynamic> json) {
    int? parsedSuggestionId;
    if (json['suggestion_id'] != null) {
      parsedSuggestionId = int.tryParse(json['suggestion_id'].toString());
    } else if (json['suggestionId'] != null) {
      parsedSuggestionId = int.tryParse(json['suggestionId'].toString());
    }

    int? parsedPlannedTripId;
    if (json['planned_trip_id'] != null) {
      parsedPlannedTripId = int.tryParse(json['planned_trip_id'].toString());
    }

    final parsedTicketIdForChildren =
        json['id'] != null ? int.tryParse(json['id'].toString()) : null;

    List<SupportTicketMessage> parsedMessages = [];
    if (json['messages'] != null && json['messages'] is List && (json['messages'] as List).isNotEmpty) {
      parsedMessages = (json['messages'] as List)
          .where((m) => m is Map<String, dynamic> && m['is_internal'] != true && m['is_internal'] != 1)
          .map((m) => SupportTicketMessage.fromJson(
                m as Map<String, dynamic>,
                fallbackTicketId: parsedTicketIdForChildren,
              ))
          .toList();
    } else if (json['ticket'] != null &&
        json['ticket']['messages'] != null &&
        json['ticket']['messages'] is List &&
        (json['ticket']['messages'] as List).isNotEmpty) {
      parsedMessages = (json['ticket']['messages'] as List)
          .where((m) => m is Map<String, dynamic> && m['is_internal'] != true && m['is_internal'] != 1)
          .map((m) => SupportTicketMessage.fromJson(
                m as Map<String, dynamic>,
                fallbackTicketId: parsedTicketIdForChildren,
              ))
          .toList();
    } else {
      final desc = json['description']?.toString() ?? '';
      final created = json['created_at']?.toString() ?? json['createdAt']?.toString();
      if (desc.isNotEmpty) {
        parsedMessages.add(SupportTicketMessage(
          senderType: 'driver',
          message: desc,
          createdAt: created,
        ));
      }
      final reply = json['admin_reply']?.toString() ?? json['adminReply']?.toString();
      final replyDate = json['replied_at']?.toString() ?? json['repliedAt']?.toString();
      if (reply != null && reply.trim().isNotEmpty) {
        parsedMessages.add(SupportTicketMessage(
          senderType: 'admin',
          message: reply,
          createdAt: replyDate,
        ));
      }
    }

    return DriverSupportTicketItem(
      id: json['id'] != null ? int.tryParse(json['id'].toString()) ?? 0 : 0,
      ticketCode: json['ticket_code']?.toString() ?? json['ticketCode']?.toString(),
      plannedTripId: parsedPlannedTripId,
      ticketType: json['ticket_type']?.toString() ?? json['ticketType']?.toString() ?? 'complaint',
      category: json['category']?.toString() ?? '',
      title: json['title']?.toString(),
      description: json['description']?.toString() ?? '',
      status: json['status']?.toString() ?? 'open',
      priority: json['priority']?.toString(),
      adminReply: json['admin_reply']?.toString() ?? json['adminReply']?.toString(),
      repliedAt: json['replied_at']?.toString() ?? json['repliedAt']?.toString(),
      createdAt: json['created_at']?.toString() ?? json['createdAt']?.toString(),
      driverReadAt: json['driver_read_at']?.toString() ?? json['driverReadAt']?.toString(),
      suggestionId: parsedSuggestionId,
      messages: parsedMessages,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'ticket_code': ticketCode,
      'planned_trip_id': plannedTripId,
      'ticket_type': ticketType,
      'category': category,
      'title': title,
      'description': description,
      'status': status,
      'priority': priority,
      'admin_reply': adminReply,
      'replied_at': repliedAt,
      'created_at': createdAt,
      'driver_read_at': driverReadAt,
      'suggestion_id': suggestionId,
      'messages': messages.map((m) => m.toJson()).toList(),
    };
  }
}

