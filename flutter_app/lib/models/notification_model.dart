/// Types de notifications
class NotificationType {
  static const String documentReceived = 'document_received';
  static const String documentSent = 'document_sent';
  static const String documentProcessed = 'document_processed';
  static const String declarationCreated = 'declaration_created';
  static const String declarationUpdated = 'declaration_updated';
  static const String declarationValidated = 'declaration_validated';
  static const String accountCreated = 'account_created';
  static const String accountUpdated = 'account_updated';
  static const String subscriptionChanged = 'subscription_changed';
  static const String general = 'general';
}

/// Modèle de notification pour Sunlog Conseil
class NotificationModel {
  final String id;
  final String userId;
  final String title;
  final String message;
  final String type;
  final bool isRead;
  final bool emailSent;
  final DateTime createdAt;
  final Map<String, dynamic>? data;

  NotificationModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.message,
    required this.type,
    this.isRead = false,
    this.emailSent = false,
    required this.createdAt,
    this.data,
  });

  /// Créer depuis Map (Firebase)
  factory NotificationModel.fromMap(Map<dynamic, dynamic> map, String id) {
    return NotificationModel(
      id: id,
      userId: map['userId'] ?? '',
      title: map['title'] ?? '',
      message: map['message'] ?? '',
      type: map['type'] ?? NotificationType.general,
      isRead: map['isRead'] ?? false,
      emailSent: map['emailSent'] ?? false,
      createdAt: map['createdAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['createdAt'])
          : DateTime.now(),
      data: map['data'] != null ? Map<String, dynamic>.from(map['data']) : null,
    );
  }

  /// Convertir en Map pour Firebase
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'title': title,
      'message': message,
      'type': type,
      'isRead': isRead,
      'emailSent': emailSent,
      'createdAt': createdAt.millisecondsSinceEpoch,
      if (data != null) 'data': data,
    };
  }

  /// Copier avec modifications
  NotificationModel copyWith({
    String? id,
    String? userId,
    String? title,
    String? message,
    String? type,
    bool? isRead,
    bool? emailSent,
    DateTime? createdAt,
    Map<String, dynamic>? data,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      message: message ?? this.message,
      type: type ?? this.type,
      isRead: isRead ?? this.isRead,
      emailSent: emailSent ?? this.emailSent,
      createdAt: createdAt ?? this.createdAt,
      data: data ?? this.data,
    );
  }

  /// Obtenir l'icône selon le type
  String get iconName {
    switch (type) {
      case NotificationType.documentReceived:
        return 'download';
      case NotificationType.documentSent:
        return 'upload';
      case NotificationType.documentProcessed:
        return 'check_circle';
      case NotificationType.declarationCreated:
        return 'add_circle';
      case NotificationType.declarationUpdated:
        return 'edit';
      case NotificationType.declarationValidated:
        return 'verified';
      case NotificationType.accountCreated:
        return 'person_add';
      case NotificationType.accountUpdated:
        return 'manage_accounts';
      case NotificationType.subscriptionChanged:
        return 'star';
      default:
        return 'notifications';
    }
  }

  /// Formater la date relative
  String get timeAgo {
    final now = DateTime.now();
    final difference = now.difference(createdAt);

    if (difference.inMinutes < 1) {
      return 'À l\'instant';
    } else if (difference.inMinutes < 60) {
      return 'Il y a ${difference.inMinutes} min';
    } else if (difference.inHours < 24) {
      return 'Il y a ${difference.inHours}h';
    } else if (difference.inDays < 7) {
      return 'Il y a ${difference.inDays}j';
    } else {
      return '${createdAt.day}/${createdAt.month}/${createdAt.year}';
    }
  }
}
