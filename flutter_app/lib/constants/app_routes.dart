/// Routes de l'application Sunlog Conseil
class AppRoutes {
  // Auth
  static const String login = '/login';
  static const String forgotPassword = '/forgot-password';
  
  // Client
  static const String clientDashboard = '/client/dashboard';
  static const String clientDocuments = '/client/documents';
  static const String clientDeclarations = '/client/declarations';
  static const String clientActions = '/client/actions';
  static const String clientPayslips = '/client/payslips';
  static const String clientSupport = '/client/support';
  static const String clientProfile = '/client/profile';
  
  // Admin
  static const String adminDashboard = '/admin/dashboard';
  static const String adminUsers = '/admin/users';
  static const String adminUserCreate = '/admin/users/create';
  static const String adminUserEdit = '/admin/users/edit';
  static const String adminDocuments = '/admin/documents';
  static const String adminDeclarations = '/admin/declarations';
  static const String adminSupport = '/admin/support';
  
  // Common
  static const String splash = '/';
}
