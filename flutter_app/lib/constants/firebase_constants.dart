/// Constants Firebase pour Sunlog Conseil
class FirebaseConstants {
  // URL Realtime Database
  static const String databaseUrl = 'https://sunlogconseil-6866e-default-rtdb.firebaseio.com/';
  
  // Collections/Paths
  static const String usersPath = 'users';
  static const String documentsPath = 'documents';
  static const String declarationsPath = 'declarations';
  static const String sentDocumentsPath = 'sent_documents';
  static const String actionsPath = 'actions';
  static const String payslipsPath = 'payslips';
  static const String supportTicketsPath = 'support_tickets';
  static const String notificationsPath = 'notifications';
}

/// Rôles utilisateurs
class UserRole {
  static const String user = 'user';
  static const String admin = 'admin';
}

/// Types d'abonnement
class SubscriptionType {
  static const String basic = 'basic';
  static const String premium = 'premium';
}
