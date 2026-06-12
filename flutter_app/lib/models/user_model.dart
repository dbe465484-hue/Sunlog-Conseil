import '../constants/firebase_constants.dart';

/// Modèle utilisateur pour Sunlog Conseil
class UserModel {
  final String uid;
  final String email;
  final String fullName;
  final String companyName;
  final String role; // 'user' ou 'admin'
  final String subscriptionType; // 'basic' ou 'premium'
  final bool isActive;
  final String? avatar;
  final String? phone;
  final DateTime? lastLogin;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? createdBy;
  final UserPreferences preferences;

  UserModel({
    required this.uid,
    required this.email,
    required this.fullName,
    required this.companyName,
    required this.role,
    required this.subscriptionType,
    this.isActive = true,
    this.avatar,
    this.phone,
    this.lastLogin,
    required this.createdAt,
    required this.updatedAt,
    this.createdBy,
    UserPreferences? preferences,
  }) : preferences = preferences ?? UserPreferences();

  /// Vérifier si l'utilisateur est admin
  bool get isAdmin => role == UserRole.admin;

  /// Vérifier si l'utilisateur est premium
  bool get isPremium => subscriptionType == SubscriptionType.premium;

  /// Vérifier si l'utilisateur est basic
  bool get isBasic => subscriptionType == SubscriptionType.basic;

  /// Créer UserModel depuis Map (Firebase)
  factory UserModel.fromMap(Map<dynamic, dynamic> map, String uid) {
    return UserModel(
      uid: uid,
      email: map['email'] ?? '',
      fullName: map['fullName'] ?? '',
      companyName: map['companyName'] ?? '',
      role: map['role'] ?? UserRole.user,
      subscriptionType: map['subscriptionType'] ?? SubscriptionType.basic,
      isActive: map['isActive'] ?? true,
      avatar: map['avatar'],
      phone: map['phone'],
      lastLogin: map['lastLogin'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(map['lastLogin']) 
          : null,
      createdAt: map['createdAt'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(map['createdAt']) 
          : DateTime.now(),
      updatedAt: map['updatedAt'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(map['updatedAt']) 
          : DateTime.now(),
      createdBy: map['createdBy'],
      preferences: map['preferences'] != null 
          ? UserPreferences.fromMap(map['preferences']) 
          : UserPreferences(),
    );
  }

  /// Convertir en Map pour Firebase
  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'fullName': fullName,
      'companyName': companyName,
      'role': role,
      'subscriptionType': subscriptionType,
      'isActive': isActive,
      'avatar': avatar,
      'phone': phone,
      'lastLogin': lastLogin?.millisecondsSinceEpoch,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
      'createdBy': createdBy,
      'preferences': preferences.toMap(),
    };
  }

  /// Copier avec modifications
  UserModel copyWith({
    String? email,
    String? fullName,
    String? companyName,
    String? role,
    String? subscriptionType,
    bool? isActive,
    String? avatar,
    String? phone,
    DateTime? lastLogin,
    DateTime? updatedAt,
    UserPreferences? preferences,
  }) {
    return UserModel(
      uid: uid,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      companyName: companyName ?? this.companyName,
      role: role ?? this.role,
      subscriptionType: subscriptionType ?? this.subscriptionType,
      isActive: isActive ?? this.isActive,
      avatar: avatar ?? this.avatar,
      phone: phone ?? this.phone,
      lastLogin: lastLogin ?? this.lastLogin,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
      createdBy: createdBy,
      preferences: preferences ?? this.preferences,
    );
  }

  @override
  String toString() {
    return 'UserModel(uid: $uid, email: $email, fullName: $fullName, role: $role, subscriptionType: $subscriptionType)';
  }
}

/// Préférences utilisateur
class UserPreferences {
  final bool notificationsEnabled;
  final bool emailNotifications;
  final bool autoSync;
  final String language;

  UserPreferences({
    this.notificationsEnabled = true,
    this.emailNotifications = true,
    this.autoSync = true,
    this.language = 'fr',
  });

  factory UserPreferences.fromMap(Map<dynamic, dynamic> map) {
    return UserPreferences(
      notificationsEnabled: map['notificationsEnabled'] ?? true,
      emailNotifications: map['emailNotifications'] ?? true,
      autoSync: map['autoSync'] ?? true,
      language: map['language'] ?? 'fr',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'notificationsEnabled': notificationsEnabled,
      'emailNotifications': emailNotifications,
      'autoSync': autoSync,
      'language': language,
    };
  }
}
