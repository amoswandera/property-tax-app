import 'package:property_tax_app/models/user.dart';

enum AuditAction {
  // User actions
  userLogin,
  userLogout,
  userProfileUpdate,
  passwordChange,
  
  // Taxpayer actions
  taxpayerCreate,
  taxpayerUpdate,
  taxpayerDelete,
  
  // Payment actions
  paymentCreate,
  paymentUpdate,
  paymentDelete,
  receiptGenerated,
  receiptPrinted,
  
  // System actions
  dataSync,
  dataExport,
  settingsUpdate,
  systemBackup,
  systemRestore,
}

class AuditLog {
  final String id;
  final String userId;
  final String? userEmail;
  final AuditAction action;
  final String entityType;
  final String? entityId;
  final Map<String, dynamic>? details;
  final DateTime timestamp;
  final String? ipAddress;
  final String? deviceInfo;

  AuditLog({
    required this.id,
    required this.userId,
    this.userEmail,
    required this.action,
    required this.entityType,
    this.entityId,
    this.details,
    DateTime? timestamp,
    this.ipAddress,
    this.deviceInfo,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'userEmail': userEmail,
      'action': action.toString().split('.').last,
      'entityType': entityType,
      'entityId': entityId,
      'details': details,
      'timestamp': timestamp.toIso8601String(),
      'ipAddress': ipAddress,
      'deviceInfo': deviceInfo,
    };
  }

  factory AuditLog.fromMap(Map<String, dynamic> map) {
    return AuditLog(
      id: map['id'] as String,
      userId: map['userId'] as String,
      userEmail: map['userEmail'] as String?,
      action: AuditAction.values.firstWhere(
        (e) => e.toString() == 'AuditAction.${map['action']}',
        orElse: () => AuditAction.systemBackup,
      ),
      entityType: map['entityType'] as String,
      entityId: map['entityId'] as String?,
      details: map['details'] as Map<String, dynamic>?,
      timestamp: DateTime.parse(map['timestamp'] as String),
      ipAddress: map['ipAddress'] as String?,
      deviceInfo: map['deviceInfo'] as String?,
    );
  }

  AuditLog copyWith({
    String? id,
    String? userId,
    String? userEmail,
    AuditAction? action,
    String? entityType,
    String? entityId,
    Map<String, dynamic>? details,
    DateTime? timestamp,
    String? ipAddress,
    String? deviceInfo,
  }) {
    return AuditLog(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      userEmail: userEmail ?? this.userEmail,
      action: action ?? this.action,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      details: details ?? this.details,
      timestamp: timestamp ?? this.timestamp,
      ipAddress: ipAddress ?? this.ipAddress,
      deviceInfo: deviceInfo ?? this.deviceInfo,
    );
  }

  static AuditLog create({
    required User user,
    required AuditAction action,
    required String entityType,
    String? entityId,
    Map<String, dynamic>? details,
    String? ipAddress,
    String? deviceInfo,
  }) {
    return AuditLog(
      id: 'log_${DateTime.now().millisecondsSinceEpoch}_${user.id}',
      userId: user.id,
      userEmail: user.email,
      action: action,
      entityType: entityType,
      entityId: entityId,
      details: details,
      ipAddress: ipAddress,
      deviceInfo: deviceInfo,
    );
  }

  String get actionDescription {
    switch (action) {
      case AuditAction.userLogin:
        return 'User logged in';
      case AuditAction.userLogout:
        return 'User logged out';
      case AuditAction.userProfileUpdate:
        return 'User profile updated';
      case AuditAction.passwordChange:
        return 'Password changed';
      case AuditAction.taxpayerCreate:
        return 'Taxpayer created';
      case AuditAction.taxpayerUpdate:
        return 'Taxpayer updated';
      case AuditAction.taxpayerDelete:
        return 'Taxpayer deleted';
      case AuditAction.paymentCreate:
        return 'Payment created';
      case AuditAction.paymentUpdate:
        return 'Payment updated';
      case AuditAction.paymentDelete:
        return 'Payment deleted';
      case AuditAction.receiptGenerated:
        return 'Receipt generated';
      case AuditAction.receiptPrinted:
        return 'Receipt printed';
      case AuditAction.dataSync:
        return 'Data synchronized';
      case AuditAction.dataExport:
        return 'Data exported';
      case AuditAction.settingsUpdate:
        return 'Settings updated';
      case AuditAction.systemBackup:
        return 'System backup created';
      case AuditAction.systemRestore:
        return 'System restored from backup';
    }
  }
}
