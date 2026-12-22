import '../../core/config/app_config.dart';

class TicketAttachment {
  final int id;
  final int ticketId;
  final int? messageId;
  final String fileName;
  final String fileType; // 'image' | 'video'
  final String mimeType;
  final int fileSize;
  final String storagePath;
  final DateTime createdAt;

  const TicketAttachment({
    required this.id,
    required this.ticketId,
    this.messageId,
    required this.fileName,
    required this.fileType,
    required this.mimeType,
    required this.fileSize,
    required this.storagePath,
    required this.createdAt,
  });

  bool get isVideo =>
      fileType == 'video' || mimeType.toLowerCase().startsWith('video/');

  String get fullUrl {
    final String root = AppConfig.apiRoot.replaceAll(RegExp(r'/+$'), '');
    return '$root/tickets/$ticketId/attachments/$id';
  }

  factory TicketAttachment.fromJson(Map<String, dynamic> json) {
    return TicketAttachment(
      id: (json['id'] as num?)?.toInt() ?? 0,
      ticketId: (json['ticket_id'] as num?)?.toInt() ?? 0,
      messageId: (json['message_id'] as num?)?.toInt(),
      fileName: json['file_name']?.toString() ?? 'attachment',
      fileType: json['file_type']?.toString() ?? 'image',
      mimeType: json['mime_type']?.toString() ?? 'application/octet-stream',
      fileSize: (json['file_size'] as num?)?.toInt() ?? 0,
      storagePath: json['storage_path']?.toString() ?? '',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class TicketMessage {
  final int id;
  final int ticketId;
  final int? senderId;
  final String senderRole;
  final String senderName;
  final String message;
  final bool isInternal;
  final DateTime createdAt;

  const TicketMessage({
    required this.id,
    required this.ticketId,
    this.senderId,
    required this.senderRole,
    required this.senderName,
    required this.message,
    required this.isInternal,
    required this.createdAt,
  });

  bool get isSupport =>
      senderRole == 'superadmin' ||
      senderRole == 'dealer' ||
      senderRole == 'support';

  factory TicketMessage.fromJson(Map<String, dynamic> json) {
    return TicketMessage(
      id: (json['id'] as num?)?.toInt() ?? 0,
      ticketId: (json['ticket_id'] as num?)?.toInt() ?? 0,
      senderId: (json['sender_id'] as num?)?.toInt(),
      senderRole: json['sender_role']?.toString() ?? 'customer',
      senderName: json['sender_name']?.toString() ?? 'User',
      message: json['message']?.toString() ?? '',
      isInternal: json['is_internal'] == true,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class SupportTicket {
  final int id;
  final String ticketNumber;
  final String category;
  final String priority;
  final String status;
  final String subject;
  final String description;
  final String sourcePlatform;
  final String? vehicleId;
  final String? imei;
  final String? vehicleNumber;
  final String? assignedToName;
  final int attachmentCount;
  final int messageCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  const SupportTicket({
    required this.id,
    required this.ticketNumber,
    required this.category,
    required this.priority,
    required this.status,
    required this.subject,
    required this.description,
    required this.sourcePlatform,
    this.vehicleId,
    this.imei,
    this.vehicleNumber,
    this.assignedToName,
    this.attachmentCount = 0,
    this.messageCount = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  factory SupportTicket.fromJson(Map<String, dynamic> json) {
    return SupportTicket(
      id: (json['id'] as num?)?.toInt() ?? 0,
      ticketNumber: json['ticket_number']?.toString() ?? '',
      category: json['category']?.toString() ?? 'other',
      priority: json['priority']?.toString() ?? 'medium',
      status: json['status']?.toString() ?? 'open',
      subject: json['subject']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      sourcePlatform: json['source_platform']?.toString() ?? 'web',
      vehicleId: json['vehicle_id']?.toString(),
      imei: json['imei']?.toString(),
      vehicleNumber: json['vehicle_number']?.toString(),
      assignedToName: json['assigned_to_name']?.toString(),
      attachmentCount: (json['attachment_count'] as num?)?.toInt() ?? 0,
      messageCount: (json['message_count'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class TicketDetailData {
  final SupportTicket ticket;
  final List<TicketMessage> messages;
  final List<TicketAttachment> attachments;

  const TicketDetailData({
    required this.ticket,
    required this.messages,
    required this.attachments,
  });
}

const Map<String, String> ticketCategoryLabels = <String, String>{
  'gps_offline': 'GPS / Device Offline',
  'fuel_sensor': 'Fuel Sensor / Calibration',
  'live_tracking': 'Live Tracking / Map',
  'alerts': 'Alerts & Notifications',
  'reports_billing': 'Reports / Billing / License',
  'app_bug': 'Web / Mobile App Issue',
  'other': 'Other',
};

const Map<String, String> ticketStatusLabels = <String, String>{
  'open': 'Open',
  'in_progress': 'In Progress',
  'waiting_on_customer': 'Needs Reply',
  'resolved': 'Resolved',
  'closed': 'Closed',
};
