import 'dart:io';
import 'dart:typed_data';
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';
import 'package:provider/provider.dart';
import 'package:universal_html/html.dart' as html;
import 'package:http/http.dart' as http;
import '../../constants/app_colors.dart';
import '../../constants/app_routes.dart';
import '../../constants/firebase_constants.dart';
import '../../models/user_model.dart';
import '../../models/document_model.dart';
import '../../models/declaration_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/firebase_database_service.dart';
import '../../services/document_service.dart';
import '../../services/declaration_service.dart';
import '../../services/notification_service.dart';
import '../../services/sent_document_service.dart';
import '../../models/sent_document_model.dart';
import '../../utils/file_download_helper.dart';
import '../notifications/notifications_screen.dart';
import 'settings_screen.dart';
import 'sent_documents_widget.dart';
import 'client_detail_bottom_sheet.dart';

/// Dashboard Admin - équipe comptable Sunlog
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final FirebaseDatabaseService _databaseService = FirebaseDatabaseService();
  final DocumentService _documentService = DocumentService();
  final DeclarationService _declarationService = DeclarationService();
  final TextEditingController _searchController = TextEditingController();
  
  int _currentIndex = 0;
  
  // Données utilisateurs
  List<UserModel> _allUsers = [];
  List<UserModel> _filteredUsers = [];
  bool _isLoadingUsers = true;
  String _filterType = 'all'; // all, premium, basic, inactive

  // Données documents
  List<DocumentModel> _allDocuments = [];
  List<DocumentModel> _filteredDocuments = [];
  bool _isLoadingDocuments = true;
  int _documentsTabIndex = 0; // 0 = Reçus, 1 = Envoyés
  VoidCallback? _showSendDocumentCallback;
  final TextEditingController _documentSearchController = TextEditingController();
  String _documentSearchQuery = '';

  // Données Déclarations
  List<DeclarationModel> _allDeclarations = [];
  List<DeclarationModel> _filteredDeclarations = [];
  bool _isLoadingDeclarations = true;
  String _declarationFilterStatus = 'all';
  String _declarationFilterType = 'all';
  final TextEditingController _declarationSearchController = TextEditingController();
  String _declarationSearchQuery = '';
  
  // Clé pour forcer le refresh du widget AdminSentDocumentsWidget
  Key _sentDocumentsKey = UniqueKey();

  @override
  void initState() {
    super.initState();
    _loadUsers();
    _loadDocuments();
    _loadDeclarations();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _documentSearchController.dispose();
    _declarationSearchController.dispose();
    super.dispose();
  }

  /// Charger les utilisateurs depuis Firebase
  Future<void> _loadUsers() async {
    setState(() => _isLoadingUsers = true);
    try {
      final users = await _databaseService.getAllUsers();
      setState(() {
        _allUsers = users;
        _applyFilters();
        _isLoadingUsers = false;
      });
    } catch (e) {
      setState(() => _isLoadingUsers = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur de chargement: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  /// Appliquer les filtres
  void _applyFilters() {
    List<UserModel> filtered = _allUsers.where((user) => user.role == UserRole.user).toList();
    
    switch (_filterType) {
      case 'premium':
        filtered = filtered.where((u) => u.isPremium).toList();
        break;
      case 'basic':
        filtered = filtered.where((u) => u.isBasic).toList();
        break;
      case 'inactive':
        filtered = filtered.where((u) => !u.isActive).toList();
        break;
    }
    
    final query = _searchController.text.toLowerCase();
    if (query.isNotEmpty) {
      filtered = filtered.where((u) =>
        u.fullName.toLowerCase().contains(query) ||
        u.email.toLowerCase().contains(query) ||
        u.companyName.toLowerCase().contains(query)
      ).toList();
    }
    
    filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _filteredUsers = filtered;
  }

  /// Charger les documents depuis Firebase
  Future<void> _loadDocuments() async {
    setState(() => _isLoadingDocuments = true);
    try {
      final documents = await _documentService.getAllDocuments();
      setState(() {
        _allDocuments = documents;
        _applyDocumentFilters();
        _isLoadingDocuments = false;
      });
    } catch (e) {
      setState(() => _isLoadingDocuments = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur chargement documents: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  /// Appliquer les filtres de documents
  void _applyDocumentFilters() {
    List<DocumentModel> filtered = _allDocuments;
    
    // Filtrer par recherche textuelle
    if (_documentSearchQuery.isNotEmpty) {
      final query = _documentSearchQuery.toLowerCase();
      filtered = filtered.where((d) =>
        d.originalName.toLowerCase().contains(query) ||
        d.userName.toLowerCase().contains(query) ||
        d.companyName.toLowerCase().contains(query) ||
        d.category.label.toLowerCase().contains(query) ||
        (d.description?.toLowerCase().contains(query) ?? false)
      ).toList();
    }
    
    // Tri par date (plus récent en premier)
    filtered.sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));
    _filteredDocuments = filtered;
  }

  /// Charger les Déclarations depuis Firebase
  Future<void> _loadDeclarations() async {
    print('🔄 [DashboardScreen] _loadDeclarations() appelé');
    setState(() => _isLoadingDeclarations = true);
    try {
      final declarations = await _declarationService.getAllDeclarations();
      print('🔄 [DashboardScreen] ${declarations.length} déclarations reçues');
      
      // Mettre à jour _allDeclarations
      _allDeclarations = declarations;
      
      // Appliquer les filtres et mettre à jour dans le même setState
      List<DeclarationModel> filtered = _allDeclarations;
      
      if (_declarationSearchQuery.isNotEmpty) {
        final query = _declarationSearchQuery.toLowerCase();
        filtered = filtered.where((d) {
          final client = _allUsers.firstWhere(
            (u) => u.uid == d.userId,
            orElse: () => UserModel(
              uid: '',
              email: '',
              fullName: '',
              companyName: '',
              phone: '',
              role: UserRole.user,
              subscriptionType: SubscriptionType.basic,
              isActive: true,
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
              lastLogin: DateTime.now(),
            ),
          );
          return d.type.label.toLowerCase().contains(query) ||
                 d.period.toLowerCase().contains(query) ||
                 d.status.label.toLowerCase().contains(query) ||
                 client.fullName.toLowerCase().contains(query) ||
                 client.companyName.toLowerCase().contains(query) ||
                 (d.notes?.toLowerCase().contains(query) ?? false);
        }).toList();
      }
      
      if (_declarationFilterStatus != 'all') {
        final status = DeclarationStatus.fromString(_declarationFilterStatus);
        filtered = filtered.where((d) => d.status == status).toList();
      }
      
      if (_declarationFilterType != 'all') {
        final type = DeclarationType.fromString(_declarationFilterType);
        filtered = filtered.where((d) => d.type == type).toList();
      }
      
      filtered.sort((a, b) => a.dueDate.compareTo(b.dueDate));
      
      setState(() {
        _filteredDeclarations = filtered;
        _isLoadingDeclarations = false;
      });
      
      print('🔄 [DashboardScreen] _filteredDeclarations: ${_filteredDeclarations.length}');
    } catch (e) {
      print('❌ [DashboardScreen] Erreur _loadDeclarations: $e');
      setState(() => _isLoadingDeclarations = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur chargement Déclarations: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  /// Appliquer les filtres de Déclarations
  void _applyDeclarationFilters() {
    List<DeclarationModel> filtered = _allDeclarations;
    
    // Filtre par recherche textuelle
    if (_declarationSearchQuery.isNotEmpty) {
      final query = _declarationSearchQuery.toLowerCase();
      filtered = filtered.where((d) {
        // Chercher le nom du client
        final client = _allUsers.firstWhere(
          (u) => u.uid == d.userId,
          orElse: () => UserModel(
            uid: '',
            email: '',
            fullName: '',
            companyName: '',
            phone: '',
            role: UserRole.user,
            subscriptionType: SubscriptionType.basic,
            isActive: true,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
            lastLogin: DateTime.now(),
          ),
        );
        return d.type.label.toLowerCase().contains(query) ||
               d.period.toLowerCase().contains(query) ||
               d.status.label.toLowerCase().contains(query) ||
               client.fullName.toLowerCase().contains(query) ||
               client.companyName.toLowerCase().contains(query) ||
               (d.notes?.toLowerCase().contains(query) ?? false);
      }).toList();
    }
    
    if (_declarationFilterStatus != 'all') {
      final status = DeclarationStatus.fromString(_declarationFilterStatus);
      filtered = filtered.where((d) => d.status == status).toList();
    }
    
    if (_declarationFilterType != 'all') {
      final type = DeclarationType.fromString(_declarationFilterType);
      filtered = filtered.where((d) => d.type == type).toList();
    }
    
    // Tri par date d'échéance (plus urgent en premier)
    filtered.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    _filteredDeclarations = filtered;
  }

  // Statistiques documents
  int get _pendingDocuments => _allDocuments.where((d) => d.status == DocumentStatus.pending).length;
  int get _validatedDocuments => _allDocuments.where((d) => d.status == DocumentStatus.validated).length;
  int get _rejectedDocuments => _allDocuments.where((d) => d.status == DocumentStatus.rejected).length;

  // Statistiques Déclarations
  int get _pendingDeclarations => _allDeclarations.where((d) => d.status == DeclarationStatus.pending).length;
  int get _inProgressDeclarations => _allDeclarations.where((d) => d.status == DeclarationStatus.inProgress).length;
  int get _overdueDeclarations => _allDeclarations.where((d) => d.isOverdue).length;
  int get _completedDeclarations => _allDeclarations.where((d) => d.status == DeclarationStatus.completed).length;

  // Statistiques
  int get _totalClients => _allUsers.where((u) => u.role == UserRole.user).length;
  int get _premiumClients => _allUsers.where((u) => u.role == UserRole.user && u.isPremium).length;
  int get _basicClients => _allUsers.where((u) => u.role == UserRole.user && u.isBasic).length;
  int get _inactiveClients => _allUsers.where((u) => u.role == UserRole.user && !u.isActive).length;

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, child) {
        final user = authProvider.currentUser;
        
        if (user == null || !user.isAdmin) {
          // Rediriger si pas admin
          WidgetsBinding.instance.addPostFrameCallback((_) {
            Navigator.pushReplacementNamed(context, AppRoutes.login);
          });
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        return Scaffold(
          appBar: _buildAppBar(authProvider),
          drawer: _buildDrawer(authProvider),
          body: _buildBody(authProvider),
          bottomNavigationBar: _buildBottomNav(),
          floatingActionButton: _buildFloatingActionButton(),
        );
      },
    );
  }

  /// FloatingActionButton selon l'onglet actif
  Widget? _buildFloatingActionButton() {
    switch (_currentIndex) {
      case 1: // Utilisateurs
        return FloatingActionButton.extended(
          onPressed: () => _showCreateUserDialog(),
          backgroundColor: AppColors.primary,
          icon: const Icon(Icons.person_add, color: Colors.white),
          label: const Text('Nouvel utilisateur', style: TextStyle(color: Colors.white)),
        );
      case 2: // Documents
        // Bouton pour envoyer un document (onglet Envoyés uniquement)
        if (_documentsTabIndex == 1 && _showSendDocumentCallback != null) {
          return FloatingActionButton.extended(
            onPressed: _showSendDocumentCallback,
            backgroundColor: AppColors.primary,
            icon: const Icon(Icons.send, color: Colors.white),
            label: const Text('Envoyer', style: TextStyle(color: Colors.white)),
          );
        }
        return null;
      case 3: // Déclarations
        return FloatingActionButton.extended(
          onPressed: () => _showCreateDeclarationDialog(),
          backgroundColor: AppColors.primary,
          icon: const Icon(Icons.add, color: Colors.white),
          label: const Text('Nouvelle Déclaration', style: TextStyle(color: Colors.white)),
        );
      default:
        return null;
    }
  }

  /// AppBar
  PreferredSizeWidget _buildAppBar(AuthProvider authProvider) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return AppBar(
      elevation: 0,
      leading: Builder(
        builder: (context) => IconButton(
          icon: Icon(Icons.menu, color: isDark ? Colors.white : Colors.white),
          onPressed: () => Scaffold.of(context).openDrawer(),
        ),
      ),
      title: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Image.asset(
              'assets/Sunlog Conseil icon.png',
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Administration',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.primary : Colors.white,
                ),
              ),
              Text(
                'Sunlog Conseil',
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? Colors.white70 : Colors.white70,
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: Icon(Icons.refresh, color: isDark ? Colors.white : Colors.white),
          onPressed: _loadUsers,
          tooltip: 'Actualiser',
        ),
        NotificationBadge(
          userId: authProvider.currentUser!.uid,
          child: IconButton(
            icon: Icon(Icons.notifications_outlined, color: isDark ? Colors.white : Colors.white),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => NotificationsScreen(
                    userId: authProvider.currentUser!.uid,
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: CircleAvatar(
            backgroundColor: AppColors.primary,
            child: Text(
              authProvider.currentUser!.fullName.substring(0, 1).toUpperCase(),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }

  /// Drawer latéral
  Widget _buildDrawer(AuthProvider authProvider) {
    final user = authProvider.currentUser!;
    
    return Drawer(
      child: Column(
        children: [
          // Header avec gradient
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 60, 20, 20),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.primary, AppColors.primaryDark],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: Colors.white.withAlpha(50),
                  child: Text(
                    user.fullName.substring(0, 1).toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  user.fullName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  user.email,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(50),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'ADMIN',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          // Menu items
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _buildDrawerItem(Icons.dashboard, 'Tableau de bord', 0),
                _buildDrawerItem(Icons.people, 'Utilisateurs', 1),
                _buildDrawerItem(Icons.folder, 'Documents', 2),
                _buildDrawerItem(Icons.assignment, 'Déclarations', 3),
                _buildDrawerItem(Icons.business, 'Clients', 4),
                const Divider(),
                _buildDrawerItem(Icons.settings, 'Paramètres', -1),
              ],
            ),
          ),
          
          // Déconnexion
          Container(
            padding: const EdgeInsets.all(16),
            child: ListTile(
              leading: const Icon(Icons.logout, color: AppColors.error),
              title: const Text(
                'Déconnexion',
                style: TextStyle(color: AppColors.error),
              ),
              onTap: () => _handleLogout(authProvider),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: const BorderSide(color: AppColors.error),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Item du drawer
  Widget _buildDrawerItem(IconData icon, String title, int index) {
    final isSelected = _currentIndex == index;
    
    return ListTile(
      leading: Icon(
        icon,
        color: isSelected ? AppColors.primary : AppColors.textPrimary,
      ),
      title: Text(
        title,
        style: TextStyle(
          color: isSelected ? AppColors.primary : AppColors.textPrimary,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      selected: isSelected,
      selectedTileColor: AppColors.primary.withAlpha(25),
      onTap: () {
        Navigator.pop(context);
        if (index >= 0) {
          setState(() => _currentIndex = index);
        } else if (index == -1) {
          // Paramétres
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const AdminSettingsScreen()),
          );
        }
      },
    );
  }

  /// Déconnexion
  void _handleLogout(AuthProvider authProvider) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Déconnexion'),
        content: const Text('Êtes-vous sûr de vouloir vous déconnecter ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await authProvider.signOut();
              if (mounted) {
                Navigator.pushReplacementNamed(context, AppRoutes.login);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Déconnexion'),
          ),
        ],
      ),
    );
  }

  /// Corps principal
  Widget _buildBody(AuthProvider authProvider) {
    switch (_currentIndex) {
      case 0:
        return _buildDashboardPage();
      case 1:
        return _buildUsersPage();
      case 2:
        return _buildDocumentsPage();
      case 3:
        return _buildDeclarationsPage();
      case 4:
        return _buildClientsPage();
      default:
        return _buildDashboardPage();
    }
  }

  /// Page Dashboard
  Widget _buildDashboardPage() {
    return RefreshIndicator(
      onRefresh: _loadUsers,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // En-tête
            const Text(
              'Tableau de bord',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Vue d\'ensemble de l\'activité',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            
            const SizedBox(height: 20),
            
            // Statistiques principales
            _buildMainStats(),
            
            const SizedBox(height: 20),
            
            // Graphique / Activité récente
            _buildRecentActivity(),
            
            const SizedBox(height: 20),
            
            // Utilisateurs récents
            _buildRecentUsers(),
          ],
        ),
      ),
    );
  }

  /// Statistiques principales - Design moderne en liste
  Widget _buildMainStats() {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(13),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Statistiques clients',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: theme.textTheme.bodyLarge?.color,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildStatItem('Total', _totalClients, AppColors.primary),
              _buildStatItem('Premium', _premiumClients, AppColors.premium),
              _buildStatItem('Basic', _basicClients, AppColors.info),
              _buildStatItem('Inactifs', _inactiveClients, AppColors.error),
            ],
          ),
        ],
      ),
    );
  }

  /// Item de statistique compact
  Widget _buildStatItem(String label, int count, Color color) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withAlpha(30),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: theme.textTheme.bodyMedium?.color?.withAlpha(178),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Activité récente
  Widget _buildRecentActivity() {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(13),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Activité récente',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 16),
          _buildActivityItem(
            'Nouveau client',
            'Entreprise ABC a rejoint la plateforme',
            Icons.person_add,
            AppColors.success,
            'Il y a 2h',
          ),
          _buildActivityItem(
            'Document déposé',
            'Client XYZ a déposé une facture',
            Icons.upload_file,
            AppColors.info,
            'Il y a 4h',
          ),
          _buildActivityItem(
            'Déclaration validée',
            'TVA Q4 2024 pour Client DEF',
            Icons.check_circle,
            AppColors.success,
            'Il y a 6h',
          ),
        ],
      ),
    );
  }

  /// Item d'activité
  Widget _buildActivityItem(String title, String description, IconData icon, Color color, String time) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withAlpha(25),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            time,
            style: TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  /// Utilisateurs récents
  Widget _buildRecentUsers() {
    final theme = Theme.of(context);
    final recentClients = _allUsers
        .where((u) => u.role == UserRole.user)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final displayUsers = recentClients.take(3).toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(13),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Derniers clients',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _currentIndex = 1),
                child: const Text('Voir tout'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_isLoadingUsers)
            const Center(child: CircularProgressIndicator())
          else if (displayUsers.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Aucun client pour le moment',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            )
          else
            ...displayUsers.map((user) => _buildUserItemSimple(user)),
        ],
      ),
    );
  }

  /// Item utilisateur simple (pour dashboard)
  Widget _buildUserItemSimple(UserModel user) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppColors.primary.withAlpha(25),
            child: Text(
              user.fullName.isNotEmpty ? user.fullName.substring(0, 1).toUpperCase() : '?',
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.fullName,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  user.companyName,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: user.isPremium ? AppColors.premium : AppColors.info,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              user.isPremium ? 'Premium' : 'Basic',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: user.isActive ? AppColors.success : AppColors.error,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ),
    );
  }

  /// Page Gestion Utilisateurs
  Widget _buildUsersPage() {
    final theme = Theme.of(context);
    return Column(
      children: [
        // En-tête avec recherche
        Container(
          padding: const EdgeInsets.all(16),
          color: theme.cardColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Gestion des utilisateurs',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  Text(
                    '${_filteredUsers.length} / $_totalClients',
                    style: TextStyle(
                      color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() => _applyFilters()),
                decoration: InputDecoration(
                  hintText: 'Rechercher par nom, email ou entreprise...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _applyFilters());
                        },
                      )
                    : null,
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
        ),
        
        // Filtres
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: theme.cardColor,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChipReal('Tous', 'all', _totalClients),
                const SizedBox(width: 8),
                _buildFilterChipReal('Premium', 'premium', _premiumClients),
                const SizedBox(width: 8),
                _buildFilterChipReal('Basic', 'basic', _basicClients),
                const SizedBox(width: 8),
                _buildFilterChipReal('Inactifs', 'inactive', _inactiveClients),
              ],
            ),
          ),
        ),
        
        const Divider(height: 1),
        
        // Liste des utilisateurs
        Expanded(
          child: _isLoadingUsers
            ? const Center(child: CircularProgressIndicator())
            : _filteredUsers.isEmpty
              ? _buildEmptyUsersState()
              : RefreshIndicator(
                  onRefresh: _loadUsers,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _filteredUsers.length,
                    itemBuilder: (context, index) {
                      return _buildUserCardReal(_filteredUsers[index]);
                    },
                  ),
                ),
        ),
      ],
    );
  }

  /// Chip de filtre avec compteur
  Widget _buildFilterChipReal(String label, String value, int count) {
    final isSelected = _filterType == value;
    return FilterChip(
      label: Text('$label ($count)'),
      selected: isSelected,
      onSelected: (_) {
        setState(() {
          _filterType = value;
          _applyFilters();
        });
      },
      selectedColor: AppColors.primary.withAlpha(40),
      checkmarkColor: AppColors.primary,
      labelStyle: TextStyle(
        color: isSelected ? AppColors.primary : AppColors.textSecondary,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
    );
  }

  /// état vide
  Widget _buildEmptyUsersState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.people_outline,
            size: 80,
            color: AppColors.textSecondary.withAlpha(100),
          ),
          const SizedBox(height: 16),
          Text(
            'Aucun utilisateur trouvé',
            style: TextStyle(
              fontSize: 18,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _searchController.text.isNotEmpty 
              ? 'Essayez une autre recherche'
              : 'Créez votre premier client',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary.withAlpha(150),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _showCreateUserDialog,
            icon: const Icon(Icons.person_add),
            label: const Text('Créer un client'),
          ),
        ],
      ),
    );
  }

  /// Carte utilisateur réelle
  Widget _buildUserCardReal(UserModel user) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(13),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Avatar
          CircleAvatar(
            radius: 24,
            backgroundColor: AppColors.primary.withAlpha(25),
            child: Text(
              user.fullName.isNotEmpty ? user.fullName.substring(0, 1).toUpperCase() : '?',
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          
          // Infos
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        user.fullName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: user.isPremium ? AppColors.premium : AppColors.info,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        user.isPremium ? 'Premium' : 'Basic',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  user.companyName,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  user.email,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          
          // Status et actions
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: user.isActive ? AppColors.success.withAlpha(25) : AppColors.error.withAlpha(25),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  user.isActive ? 'Actif' : 'Inactif',
                  style: TextStyle(
                    color: user.isActive ? AppColors.success : AppColors.error,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, color: AppColors.textPrimary),
                onSelected: (value) => _handleUserActionReal(value, user),
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'view', child: Text('Voir Détails')),
                  const PopupMenuItem(value: 'edit', child: Text('Modifier')),
                  PopupMenuItem(
                    value: user.isActive ? 'deactivate' : 'activate',
                    child: Text(user.isActive ? 'Désactiver' : 'Activer'),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text('Supprimer', style: TextStyle(color: AppColors.error)),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Gérer les actions sur un utilisateur réel
  void _handleUserActionReal(String action, UserModel user) {
    switch (action) {
      case 'view':
        _showUserDetailsDialog(user);
        break;
      case 'edit':
        _showEditUserDialog(user);
        break;
      case 'activate':
        _toggleUserStatusReal(user, true);
        break;
      case 'deactivate':
        _toggleUserStatusReal(user, false);
        break;
      case 'delete':
        _showDeleteUserDialogReal(user);
        break;
    }
  }

  /// Voir les Détails d'un utilisateur
  void _showUserDetailsDialog(UserModel user) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: AppColors.primary.withAlpha(25),
              child: Text(
                user.fullName.substring(0, 1).toUpperCase(),
                style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.fullName, style: const TextStyle(fontSize: 18)),
                  Text(
                    user.isPremium ? 'Premium' : 'Basic',
                    style: TextStyle(
                      fontSize: 12,
                      color: user.isPremium ? AppColors.premium : AppColors.info,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow(Icons.email, 'Email', user.email),
              _buildDetailRow(Icons.business, 'Entreprise', user.companyName),
              _buildDetailRow(Icons.phone, 'Téléphone', user.phone ?? 'Non renseigné'),
              _buildDetailRow(
                Icons.circle, 
                'Statut', 
                user.isActive ? 'Actif' : 'Inactif',
                color: user.isActive ? AppColors.success : AppColors.error,
              ),
              _buildDetailRow(Icons.calendar_today, 'Créé le', _formatDate(user.createdAt)),
              if (user.lastLogin != null)
                _buildDetailRow(Icons.login, 'Derniére connexion', _formatDate(user.lastLogin!)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _showEditUserDialog(user);
            },
            icon: const Icon(Icons.edit, size: 18),
            label: const Text('Modifier'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color ?? AppColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                Text(value, style: TextStyle(fontSize: 14, color: color ?? AppColors.textPrimary)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  /// Modifier un utilisateur
  void _showEditUserDialog(UserModel user) {
    final formKey = GlobalKey<FormState>();
    final fullNameController = TextEditingController(text: user.fullName);
    final companyController = TextEditingController(text: user.companyName);
    final phoneController = TextEditingController(text: user.phone ?? '');
    String selectedType = user.subscriptionType;
    bool isUpdating = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Modifier ${user.fullName}'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: fullNameController,
                    decoration: const InputDecoration(
                      labelText: 'Nom complet *',
                      prefixIcon: Icon(Icons.person),
                    ),
                    validator: (v) => v?.isEmpty ?? true ? 'Requis' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: user.email,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.email),
                    ),
                    enabled: false,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: companyController,
                    decoration: const InputDecoration(
                      labelText: 'Entreprise *',
                      prefixIcon: Icon(Icons.business),
                    ),
                    validator: (v) => v?.isEmpty ?? true ? 'Requis' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: phoneController,
                    decoration: const InputDecoration(
                      labelText: 'Téléphone',
                      prefixIcon: Icon(Icons.phone),
                    ),
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: selectedType,
                    decoration: const InputDecoration(
                      labelText: 'Type d\'abonnement',
                      prefixIcon: Icon(Icons.card_membership),
                    ),
                    items: const [
                      DropdownMenuItem(value: SubscriptionType.basic, child: Text('Basic')),
                      DropdownMenuItem(value: SubscriptionType.premium, child: Text('Premium')),
                    ],
                    onChanged: (v) => setDialogState(() => selectedType = v!),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isUpdating ? null : () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            ElevatedButton.icon(
              onPressed: isUpdating ? null : () async {
                if (formKey.currentState!.validate()) {
                  setDialogState(() => isUpdating = true);
                  
                  try {
                    final updatedUser = user.copyWith(
                      fullName: fullNameController.text.trim(),
                      companyName: companyController.text.trim(),
                      phone: phoneController.text.trim().isNotEmpty ? phoneController.text.trim() : null,
                      subscriptionType: selectedType,
                      updatedAt: DateTime.now(),
                    );

                    await _databaseService.updateUser(updatedUser);
                    
                    Navigator.pop(context);
                    await _loadUsers();
                    
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('${fullNameController.text} modifié avec succés'),
                          backgroundColor: AppColors.success,
                        ),
                      );
                    }
                  } catch (e) {
                    setDialogState(() => isUpdating = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
                    );
                  }
                }
              },
              icon: isUpdating 
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.save),
              label: Text(isUpdating ? 'Enregistrement...' : 'Enregistrer'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Activer/Désactiver un utilisateur
  Future<void> _toggleUserStatusReal(UserModel user, bool activate) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(activate ? 'Activer le compte' : 'Désactiver le compte'),
        content: Text('Voulez-vous ${activate ? "activer" : "Désactiver"} le compte de ${user.fullName} ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              
              try {
                final updatedUser = user.copyWith(
                  isActive: activate,
                  updatedAt: DateTime.now(),
                );
                await _databaseService.updateUser(updatedUser);
                await _loadUsers();
                
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('${user.fullName} ${activate ? "activé" : "Désactivé"}'),
                      backgroundColor: activate ? AppColors.success : AppColors.warning,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: activate ? AppColors.success : AppColors.warning,
              foregroundColor: Colors.white,
            ),
            child: Text(activate ? 'Activer' : 'Désactiver'),
          ),
        ],
      ),
    );
  }

  /// Supprimer un utilisateur (réel)
  void _showDeleteUserDialogReal(UserModel user) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Supprimer le compte'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Voulez-vous vraiment supprimer le compte de ${user.fullName} ?'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.error.withAlpha(20),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Icon(Icons.warning, color: AppColors.error, size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Cette action est irréversible.',
                      style: TextStyle(fontSize: 12, color: AppColors.error),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              
              try {
                await _databaseService.deleteUser(user.uid);
                await _loadUsers();
                
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('${user.fullName} supprimé'),
                      backgroundColor: AppColors.error,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
  }

  /// Dialogue création utilisateur (avec Firebase)
  void _showCreateUserDialog() {
    final formKey = GlobalKey<FormState>();
    final emailController = TextEditingController();
    final passwordController = TextEditingController(text: 'Client123!');
    final fullNameController = TextEditingController();
    final companyController = TextEditingController();
    final phoneController = TextEditingController();
    String selectedType = SubscriptionType.basic;
    bool isCreating = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Nouveau client'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: fullNameController,
                    decoration: const InputDecoration(
                      labelText: 'Nom complet *',
                      prefixIcon: Icon(Icons.person),
                    ),
                    validator: (v) => v?.isEmpty ?? true ? 'Requis' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: emailController,
                    decoration: const InputDecoration(
                      labelText: 'Email *',
                      prefixIcon: Icon(Icons.email),
                    ),
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) {
                      if (v?.isEmpty ?? true) return 'Requis';
                      if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(v!)) {
                        return 'Email invalide';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: passwordController,
                    decoration: const InputDecoration(
                      labelText: 'Mot de passe *',
                      prefixIcon: Icon(Icons.lock),
                      helperText: 'Par Défaut: Client123!',
                    ),
                    validator: (v) {
                      if (v?.isEmpty ?? true) return 'Requis';
                      if (v!.length < 6) return 'Min 6 caractéres';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: companyController,
                    decoration: const InputDecoration(
                      labelText: 'Entreprise *',
                      prefixIcon: Icon(Icons.business),
                    ),
                    validator: (v) => v?.isEmpty ?? true ? 'Requis' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: phoneController,
                    decoration: const InputDecoration(
                      labelText: 'Téléphone',
                      prefixIcon: Icon(Icons.phone),
                    ),
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: selectedType,
                    decoration: const InputDecoration(
                      labelText: 'Type d\'abonnement',
                      prefixIcon: Icon(Icons.card_membership),
                    ),
                    items: const [
                      DropdownMenuItem(value: SubscriptionType.basic, child: Text('Basic')),
                      DropdownMenuItem(value: SubscriptionType.premium, child: Text('Premium')),
                    ],
                    onChanged: (v) => setDialogState(() => selectedType = v!),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isCreating ? null : () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            ElevatedButton.icon(
              onPressed: isCreating ? null : () async {
                if (formKey.currentState!.validate()) {
                  setDialogState(() => isCreating = true);
                  
                  try {
                    // Utiliser l'API REST Firebase pour créer l'utilisateur
                    // sans affecter la session de l'admin
                    final email = emailController.text.trim();
                    final password = passwordController.text;
                    
                    // Appeler l'API REST Firebase Auth
                    final response = await http.post(
                      Uri.parse('https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=AIzaSyBhew30iitFOU1Jh1OxvD9K7ycXP7SEAYY'),
                      headers: {'Content-Type': 'application/json'},
                      body: json.encode({
                        'email': email,
                        'password': password,
                        'returnSecureToken': false,
                      }),
                    );
                    
                    if (response.statusCode == 200) {
                      final data = json.decode(response.body);
                      final newUid = data['localId'];
                      
                      // Créer le profil dans la base de données
                      final newUser = UserModel(
                        uid: newUid,
                        email: email,
                        fullName: fullNameController.text.trim(),
                        companyName: companyController.text.trim(),
                        role: UserRole.user,
                        subscriptionType: selectedType,
                        phone: phoneController.text.trim().isNotEmpty ? phoneController.text.trim() : null,
                        createdAt: DateTime.now(),
                        updatedAt: DateTime.now(),
                      );

                      await _databaseService.createUser(newUser);
                      
                      // Envoyer notification + email avec les credentials
                      try {
                        print('📨 [AdminDashboard] Envoi notification de création de compte...');
                        await NotificationService().onAccountCreated(
                          client: newUser,
                          temporaryPassword: password,
                        );
                        print('✅ [AdminDashboard] Notification de création envoyée');
                      } catch (e) {
                        print('⚠️ [AdminDashboard] Erreur notification création compte: $e');
                        // Ne pas bloquer si la notification échoue
                      }
                      
                      Navigator.pop(context);
                      await _loadUsers();
                      
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('${fullNameController.text} créé avec succès'),
                            backgroundColor: AppColors.success,
                          ),
                        );
                      }
                    } else {
                      final error = json.decode(response.body);
                      String errorMsg = 'Erreur lors de la création';
                      if (error['error']?['message'] == 'EMAIL_EXISTS') {
                        errorMsg = 'Cet email existe déjà';
                      } else if (error['error']?['message'] == 'WEAK_PASSWORD') {
                        errorMsg = 'Mot de passe trop faible (min 6 caractères)';
                      }
                      throw Exception(errorMsg);
                    }
                  } catch (e) {
                    setDialogState(() => isCreating = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
                    );
                  }
                }
              },
              icon: isCreating 
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.add),
              label: Text(isCreating ? 'Création...' : 'Créer'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Page Documents avec onglets (Reçus / Envoyés)
  Widget _buildDocumentsPage() {
    final theme = Theme.of(context);
    return Column(
      children: [
        // Onglets Reçus / Envoyés
        Container(
          color: theme.cardColor,
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => setState(() {
                    _documentsTabIndex = 0;
                    _showSendDocumentCallback = null;
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: _documentsTabIndex == 0 ? AppColors.primary : Colors.transparent,
                          width: 3,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.download,
                          color: _documentsTabIndex == 0 ? AppColors.primary : AppColors.textSecondary,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Reçus des clients',
                          style: TextStyle(
                            fontWeight: _documentsTabIndex == 0 ? FontWeight.bold : FontWeight.normal,
                            color: _documentsTabIndex == 0 ? AppColors.primary : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: InkWell(
                  onTap: () => setState(() => _documentsTabIndex = 1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: _documentsTabIndex == 1 ? AppColors.primary : Colors.transparent,
                          width: 3,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.upload,
                          color: _documentsTabIndex == 1 ? AppColors.primary : AppColors.textSecondary,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Envoyés aux clients',
                          style: TextStyle(
                            fontWeight: _documentsTabIndex == 1 ? FontWeight.bold : FontWeight.normal,
                            color: _documentsTabIndex == 1 ? AppColors.primary : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        // Contenu selon l'onglet
        Expanded(
          child: _documentsTabIndex == 0
            ? _buildReceivedDocumentsTab()
            : AdminSentDocumentsWidget(
                key: _sentDocumentsKey,
                onSendCallbackReady: (callback) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) {
                      setState(() => _showSendDocumentCallback = callback);
                    }
                  });
                },
                onDocumentSent: () {
                  // Forcer un rebuild du widget après envoi
                  setState(() {
                    _sentDocumentsKey = UniqueKey();
                  });
                },
              ),
        ),
      ],
    );
  }

  /// Onglet Documents reçus des clients
  Widget _buildReceivedDocumentsTab() {
    return Column(
      children: [
        // En-tête avec stats
        _buildDocumentStats(),
        // Barre de recherche
        _buildDocumentSearchBar(),
        // Liste des documents
        Expanded(
          child: _isLoadingDocuments
              ? const Center(child: CircularProgressIndicator())
              : _filteredDocuments.isEmpty
                  ? _buildEmptyDocumentsState()
                  : RefreshIndicator(
                      onRefresh: _loadDocuments,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _filteredDocuments.length,
                        itemBuilder: (context, index) {
                          return _buildAdminDocumentCard(_filteredDocuments[index]);
                        },
                      ),
                    ),
        ),
      ],
    );
  }

  /// Barre de recherche pour les documents
  Widget _buildDocumentSearchBar() {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: TextField(
        controller: _documentSearchController,
        decoration: InputDecoration(
          hintText: 'Rechercher par nom, client, société, catégorie...',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _documentSearchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _documentSearchController.clear();
                    setState(() {
                      _documentSearchQuery = '';
                      _applyDocumentFilters();
                    });
                  },
                )
              : null,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.primary),
          ),
          filled: true,
          fillColor: theme.cardColor,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
        onChanged: (value) {
          setState(() {
            _documentSearchQuery = value;
            _applyDocumentFilters();
          });
        },
      ),
    );
  }

  Widget _buildDocumentStats() {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(13),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildDocStatItem('En attente', _pendingDocuments, Colors.orange),
          _buildDocStatItem('Validés', _validatedDocuments, AppColors.success),
          _buildDocStatItem('Rejetés', _rejectedDocuments, AppColors.error),
          _buildDocStatItem('Total', _allDocuments.length, AppColors.primary),
        ],
      ),
    );
  }

  Widget _buildDocStatItem(String label, int count, Color color) {
    return Column(
      children: [
        Text(
          '$count',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyDocumentsState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.folder_open,
            size: 80,
            color: AppColors.textSecondary.withAlpha(100),
          ),
          const SizedBox(height: 16),
          Text(
            'Aucun document',
            style: TextStyle(
              fontSize: 18,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Les documents clients apparaétront ici',
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminDocumentCard(DocumentModel document) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: document.status == DocumentStatus.pending
            ? Border.all(color: Colors.orange, width: 2)
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(13),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: AppColors.primary.withAlpha(25),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  document.fileIcon,
                  style: const TextStyle(fontSize: 24),
                ),
              ),
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    document.originalName,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                _buildDocStatusBadge(document.status),
              ],
            ),
            trailing: PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              onSelected: (value) {
                switch (value) {
                  case 'download':
                    _downloadDocumentAdmin(document);
                    break;
                  case 'delete':
                    _confirmDeleteDocument(document);
                    break;
                  case 'view':
                    _showDocumentDetails(document);
                    break;
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'view',
                  child: ListTile(
                    leading: Icon(Icons.visibility),
                    title: Text('Voir'),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                  ),
                ),
                const PopupMenuItem(
                  value: 'download',
                  child: ListTile(
                    leading: Icon(Icons.download),
                    title: Text('Télécharger'),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    leading: Icon(Icons.delete, color: AppColors.error),
                    title: Text('Supprimer', style: TextStyle(color: AppColors.error)),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                  ),
                ),
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.person, size: 14, color: Colors.grey),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '${document.userName} - ${document.companyName}',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      '${document.category.icon} ${document.category.label}',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      document.formattedSize,
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const Spacer(),
                    Text(
                      _formatDocDate(document.uploadedAt),
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ],
                ),
                if (document.description != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    document.description!,
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary, fontStyle: FontStyle.italic),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          // Actions pour documents en attente
          if (document.status == DocumentStatus.pending)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(12),
                  bottomRight: Radius.circular(12),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _showDocumentDetails(document),
                    icon: const Icon(Icons.visibility, size: 18),
                    label: const Text('Voir'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => _showRejectDialog(document),
                    icon: const Icon(Icons.close, size: 18, color: AppColors.error),
                    label: const Text('Rejeter', style: TextStyle(color: AppColors.error)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.error),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () => _validateDocument(document),
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Valider'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDocStatusBadge(DocumentStatus status) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Color(status.colorValue).withAlpha(25),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: Color(status.colorValue),
        ),
      ),
    );
  }

  String _formatDocDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  void _showDocumentDetails(DocumentModel document) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Text(document.fileIcon, style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                document.originalName,
                style: const TextStyle(fontSize: 16),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDocDetailRow('Client', document.userName),
              _buildDocDetailRow('Société', document.companyName),
              _buildDocDetailRow('Catégorie', '${document.category.icon} ${document.category.label}'),
              _buildDocDetailRow('Taille', document.formattedSize),
              _buildDocDetailRow('Type', document.fileType.toUpperCase()),
              _buildDocDetailRow('Statut', document.status.label),
              _buildDocDetailRow('Déposé le', _formatDocDate(document.uploadedAt)),
              if (document.description != null)
                _buildDocDetailRow('Description', document.description!),
              if (document.adminComment != null)
                _buildDocDetailRow('Commentaire', document.adminComment!),
              if (document.processedAt != null)
                _buildDocDetailRow('Traité le', _formatDocDate(document.processedAt!)),
              if (document.processedBy != null)
                _buildDocDetailRow('Traité par', document.processedBy!),
            ],
          ),
        ),
        actions: [
          // Bouton Supprimer
          TextButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _confirmDeleteDocument(document);
            },
            icon: const Icon(Icons.delete, size: 18, color: AppColors.error),
            label: const Text('Supprimer', style: TextStyle(color: AppColors.error)),
          ),
          TextButton.icon(
            onPressed: () => _downloadDocumentAdmin(document),
            icon: const Icon(Icons.download, size: 18),
            label: const Text('Télécharger'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
          if (document.status == DocumentStatus.pending) ...[
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                _showRejectDialog(document);
              },
              icon: const Icon(Icons.close, size: 18),
              label: const Text('Rejeter'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
              ),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                _validateDocument(document);
              },
              icon: const Icon(Icons.check, size: 18),
              label: const Text('Valider'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDocDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _validateDocument(DocumentModel document) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final adminUser = authProvider.currentUser;
    
    try {
      await _documentService.updateDocumentStatus(
        documentId: document.id,
        status: DocumentStatus.validated,
        adminComment: 'Document validé',
        processedBy: adminUser?.fullName ?? 'Admin',
      );
      
      await _loadDocuments();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Document validé avec succés'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  void _showRejectDialog(DocumentModel document) {
    final commentController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Rejeter le document'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Voulez-vous rejeter "${document.originalName}" ?'),
            const SizedBox(height: 16),
            TextField(
              controller: commentController,
              decoration: const InputDecoration(
                labelText: 'Raison du rejet',
                hintText: 'Expliquez la raison du rejet...',
                prefixIcon: Icon(Icons.comment),
              ),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              if (commentController.text.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Veuillez indiquer la raison du rejet'),
                    backgroundColor: AppColors.error,
                  ),
                );
                return;
              }
              
              Navigator.pop(context);
              
              final authProvider = Provider.of<AuthProvider>(context, listen: false);
              final adminUser = authProvider.currentUser;
              
              try {
                await _documentService.updateDocumentStatus(
                  documentId: document.id,
                  status: DocumentStatus.rejected,
                  adminComment: commentController.text,
                  processedBy: adminUser?.fullName ?? 'Admin',
                );
                
                await _loadDocuments();
                
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Document rejeté'),
                      backgroundColor: AppColors.error,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
                  );
                }
              }
            },
            icon: const Icon(Icons.close, size: 18),
            label: const Text('Rejeter'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  /// Télécharger un document (Admin)
  Future<void> _downloadDocumentAdmin(DocumentModel document) async {
    // Afficher un indicateur de chargement
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
            SizedBox(width: 12),
            Text('Téléchargement en cours...'),
          ],
        ),
        duration: Duration(seconds: 2),
      ),
    );

    try {
      final data = await _documentService.getFileData(document.id);
      if (data == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Fichier non trouvé'), backgroundColor: AppColors.error),
          );
        }
        return;
      }
      
      if (kIsWeb) {
        // Pour le web - télécharger le fichier avec html.Blob
        final mimeType = FileDownloadHelper.getMimeType(document.originalName);
        final blob = html.Blob([data], mimeType);
        final url = html.Url.createObjectUrlFromBlob(blob);
        
        final anchor = html.AnchorElement(href: url)
          ..setAttribute('download', document.originalName)
          ..style.display = 'none';
        html.document.body?.append(anchor);
        anchor.click();
        anchor.remove();
        html.Url.revokeObjectUrl(url);
        
        if (mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Document "${document.originalName}" téléchargé'),
              backgroundColor: AppColors.success,
            ),
          );
        }
      } else {
        // Pour mobile/desktop, sauvegarder le fichier
        final directory = await getApplicationDocumentsDirectory();
        final filePath = '${directory.path}/${document.originalName}';
        final file = File(filePath);
        await file.writeAsBytes(data);
        
        // Ouvrir le fichier
        await OpenFile.open(filePath);
        
        if (mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Document "${document.originalName}" téléchargé'),
              backgroundColor: AppColors.success,
              action: SnackBarAction(
                label: 'Ouvrir',
                textColor: Colors.white,
                onPressed: () => OpenFile.open(filePath),
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  /// Confirmer suppression document
  void _confirmDeleteDocument(DocumentModel document) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning, color: AppColors.error),
            SizedBox(width: 8),
            Text('Supprimer le document'),
          ],
        ),
        content: Text(
          'Êtes-vous sûr de vouloir supprimer "${document.originalName}" ?\n\nCette action est irréversible.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _deleteDocument(document);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Supprimer', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  /// Supprimer un document
  Future<void> _deleteDocument(DocumentModel document) async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Suppression en cours...'), duration: Duration(seconds: 1)),
      );

      await _documentService.deleteDocument(document.id);
      await _loadDocuments();

      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Document supprimé'), backgroundColor: AppColors.success),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  /// Page Déclarations Admin
  Widget _buildDeclarationsPage() {
    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: _loadDeclarations,
      child: Column(
        children: [
          // En-tête et filtres
          Container(
            padding: const EdgeInsets.all(16),
            color: theme.cardColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Gestion des Déclarations',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 16),
                
                // Barre de recherche
                TextField(
                  controller: _declarationSearchController,
                  onChanged: (value) {
                    setState(() {
                      _declarationSearchQuery = value;
                      _applyDeclarationFilters();
                    });
                  },
                  decoration: InputDecoration(
                    hintText: 'Rechercher par type, période, client...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _declarationSearchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _declarationSearchController.clear();
                            setState(() {
                              _declarationSearchQuery = '';
                              _applyDeclarationFilters();
                            });
                          },
                        )
                      : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.primary),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
                
                const SizedBox(height: 16),
                
                // Stats rapides
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildDeclarationStatChip('En attente', _pendingDeclarations, AppColors.warning),
                      const SizedBox(width: 8),
                      _buildDeclarationStatChip('En cours', _inProgressDeclarations, AppColors.info),
                      const SizedBox(width: 8),
                      _buildDeclarationStatChip('En retard', _overdueDeclarations, AppColors.error),
                      const SizedBox(width: 8),
                      _buildDeclarationStatChip('Terminées', _completedDeclarations, AppColors.success),
                    ],
                  ),
                ),
                
                const SizedBox(height: 16),
                
                // Filtres
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _declarationFilterStatus,
                        decoration: InputDecoration(
                          labelText: 'Statut',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'all', child: Text('Tous')),
                          DropdownMenuItem(value: 'pending', child: Text('En attente')),
                          DropdownMenuItem(value: 'in_progress', child: Text('En cours')),
                          DropdownMenuItem(value: 'submitted', child: Text('Soumis')),
                          DropdownMenuItem(value: 'completed', child: Text('Terminé')),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _declarationFilterStatus = value!;
                            _applyDeclarationFilters();
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _declarationFilterType,
                        decoration: InputDecoration(
                          labelText: 'Type',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'all', child: Text('Tous')),
                          DropdownMenuItem(value: 'tva', child: Text('TVA')),
                          DropdownMenuItem(value: 'urssaf', child: Text('URSSAF')),
                          DropdownMenuItem(value: 'is', child: Text('IS')),
                          DropdownMenuItem(value: 'ir', child: Text('IR')),
                          DropdownMenuItem(value: 'cfe', child: Text('CFE')),
                          DropdownMenuItem(value: 'bilan', child: Text('Bilan')),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _declarationFilterType = value!;
                            _applyDeclarationFilters();
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          
          const Divider(height: 1),
          
          // Liste des Déclarations
          Expanded(
            child: _isLoadingDeclarations
              ? const Center(child: CircularProgressIndicator())
              : _filteredDeclarations.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.assignment_outlined, size: 64, color: AppColors.textSecondary.withAlpha(100)),
                        const SizedBox(height: 16),
                        const Text(
                          'Aucune Déclaration trouvée',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _filteredDeclarations.length,
                    itemBuilder: (context, index) {
                      final declaration = _filteredDeclarations[index];
                      return _buildAdminDeclarationCard(declaration);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  /// Chip pour statistique Déclaration
  Widget _buildDeclarationStatChip(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withAlpha(100)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$count',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  /// Carte Déclaration admin
  Widget _buildAdminDeclarationCard(DeclarationModel declaration) {
    // Trouver le nom du client
    final client = _allUsers.firstWhere(
      (u) => u.uid == declaration.userId,
      orElse: () => UserModel(
        uid: declaration.userId,
        email: 'inconnu@email.com',
        fullName: 'Client inconnu',
        companyName: '',
        phone: '',
        role: UserRole.user,
        subscriptionType: SubscriptionType.basic,
        isActive: true,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        lastLogin: DateTime.now(),
      ),
    );

    final isOverdue = declaration.isOverdue;
    final daysUntilDue = declaration.daysUntilDue;
    final typeColor = _getDeclarationTypeColor(declaration.type);
    final typeIcon = _getDeclarationTypeIcon(declaration.type);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isOverdue 
          ? const BorderSide(color: AppColors.error, width: 1.5)
          : BorderSide.none,
      ),
      child: InkWell(
        onTap: () => _showDeclarationDetailsDialog(declaration, client),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // En-tête avec type et statut
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: typeColor.withAlpha(25),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      typeIcon,
                      color: typeColor,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          declaration.type.label,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          declaration.period,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildStatusBadge(declaration.status, isOverdue),
                ],
              ),
              
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 8),
              
              // Infos client
              Row(
                children: [
                  const Icon(Icons.person_outline, size: 16, color: AppColors.textSecondary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      client.fullName,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  if (client.companyName.isNotEmpty) ...[
                    const Icon(Icons.business, size: 16, color: AppColors.textSecondary),
                    const SizedBox(width: 6),
                    Text(
                      client.companyName,
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                  ],
                ],
              ),
              
              const SizedBox(height: 8),
              
              // Date d'échéance
              Row(
                children: [
                  Icon(
                    Icons.event,
                    size: 16,
                    color: isOverdue ? AppColors.error : AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'échéance: ${_formatDate(declaration.dueDate)}',
                    style: TextStyle(
                      fontSize: 13,
                      color: isOverdue ? AppColors.error : AppColors.textSecondary,
                      fontWeight: isOverdue ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  const Spacer(),
                  if (isOverdue)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.error.withAlpha(25),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'Retard ${-daysUntilDue} jours',
                        style: const TextStyle(
                          color: AppColors.error,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    )
                  else if (daysUntilDue <= 7 && daysUntilDue > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withAlpha(25),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'Dans $daysUntilDue jours',
                        style: const TextStyle(
                          color: AppColors.warning,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              
              const SizedBox(height: 12),
              
              // Bouton de téléchargement - toujours visible si un fichier est associé
              if (declaration.hasFile)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _downloadDeclarationFile(declaration),
                    icon: const Icon(Icons.download),
                    label: const Text('Télécharger le document'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Badge de statut
  Widget _buildStatusBadge(DeclarationStatus status, bool isOverdue) {
    Color color;
    String text;
    
    if (isOverdue && status != DeclarationStatus.completed) {
      color = AppColors.error;
      text = 'En retard';
    } else {
      switch (status) {
        case DeclarationStatus.pending:
          color = AppColors.warning;
          text = 'En attente';
          break;
        case DeclarationStatus.inProgress:
          color = AppColors.info;
          text = 'En cours';
          break;
        case DeclarationStatus.submitted:
          color = AppColors.primary;
          text = 'Soumis';
          break;
        case DeclarationStatus.completed:
          color = AppColors.success;
          text = 'Terminé';
          break;
        case DeclarationStatus.overdue:
          color = AppColors.error;
          text = 'En retard';
          break;
      }
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withAlpha(100)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  /// Obtenir la couleur pour un type de Déclaration
  Color _getDeclarationTypeColor(DeclarationType type) {
    switch (type) {
      case DeclarationType.tva:
        return AppColors.primary;
      case DeclarationType.urssaf:
        return AppColors.info;
      case DeclarationType.impotSociete:
        return const Color(0xFF9C27B0);
      case DeclarationType.impotRevenu:
        return AppColors.warning;
      case DeclarationType.cfe:
        return const Color(0xFF795548);
      case DeclarationType.cvae:
        return const Color(0xFF607D8B);
      case DeclarationType.das2:
        return const Color(0xFF009688);
      case DeclarationType.bilan:
        return AppColors.success;
      case DeclarationType.liasse:
        return const Color(0xFFFF5722);
      case DeclarationType.other:
        return AppColors.textSecondary;
    }
  }

  /// Obtenir l'icéne pour un type de Déclaration
  IconData _getDeclarationTypeIcon(DeclarationType type) {
    switch (type) {
      case DeclarationType.tva:
        return Icons.receipt_long;
      case DeclarationType.urssaf:
        return Icons.business;
      case DeclarationType.impotSociete:
        return Icons.account_balance;
      case DeclarationType.impotRevenu:
        return Icons.person;
      case DeclarationType.cfe:
        return Icons.factory;
      case DeclarationType.cvae:
        return Icons.trending_up;
      case DeclarationType.das2:
        return Icons.description;
      case DeclarationType.bilan:
        return Icons.assessment;
      case DeclarationType.liasse:
        return Icons.folder_copy;
      case DeclarationType.other:
        return Icons.article;
    }
  }

  /// Dialog Détails Déclaration
  void _showDeclarationDetailsDialog(DeclarationModel declaration, UserModel client) {
    final typeColor = _getDeclarationTypeColor(declaration.type);
    final typeIcon = _getDeclarationTypeIcon(declaration.type);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: typeColor.withAlpha(25),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(typeIcon, color: typeColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(declaration.type.label, style: const TextStyle(fontSize: 16)),
                  Text(
                    declaration.period,
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Infos client
              _buildInfoRow(Icons.person, 'Client', client.fullName),
              if (client.companyName.isNotEmpty)
                _buildInfoRow(Icons.business, 'Entreprise', client.companyName),
              _buildInfoRow(Icons.email, 'Email', client.email),
              
              const Divider(height: 24),
              
              // Infos Déclaration
              _buildInfoRow(Icons.event, 'échéance', _formatDate(declaration.dueDate)),
              _buildInfoRow(Icons.euro, 'Montant', declaration.amount != null 
                ? '${declaration.amount!.toStringAsFixed(2)} €' 
                : 'Non Défini'),
              _buildInfoRow(Icons.flag, 'Statut', declaration.status.label),
              
              if (declaration.notes != null && declaration.notes!.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text(
                  'Notes:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  declaration.notes!,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ],
              
              const SizedBox(height: 20),
              
              // Changer le statut
              const Text(
                'Mettre à jour le statut:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: DeclarationStatus.values.where((s) => s != DeclarationStatus.overdue).map((status) {
                  final isSelected = declaration.status == status;
                  return ChoiceChip(
                    label: Text(status.label),
                    selected: isSelected,
                    onSelected: isSelected ? null : (selected) {
                      Navigator.pop(context);
                      _updateDeclarationStatus(declaration, status);
                    },
                    selectedColor: AppColors.primary.withAlpha(50),
                    labelStyle: TextStyle(
                      color: isSelected ? AppColors.primary : AppColors.textPrimary,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        actions: [
          // Bouton Supprimer
          TextButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _confirmDeleteDeclaration(declaration);
            },
            icon: const Icon(Icons.delete, color: AppColors.error, size: 18),
            label: const Text('Supprimer', style: TextStyle(color: AppColors.error)),
          ),
          // Bouton Modifier
          TextButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _showEditDeclarationDialog(declaration);
            },
            icon: const Icon(Icons.edit, color: AppColors.info, size: 18),
            label: const Text('Modifier', style: TextStyle(color: AppColors.info)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  /// Ligne d'info pour le dialog
  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Text('$label: ', style: const TextStyle(fontWeight: FontWeight.w500)),
          Expanded(child: Text(value, style: TextStyle(color: AppColors.textSecondary))),
        ],
      ),
    );
  }

  /// Télécharger le fichier associé à une déclaration
  Future<void> _downloadDeclarationFile(DeclarationModel declaration) async {
    if (!declaration.hasFile) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aucun fichier associé'), backgroundColor: AppColors.warning),
      );
      return;
    }

    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
              SizedBox(width: 12),
              Text('Téléchargement en cours...'),
            ],
          ),
          duration: Duration(seconds: 2),
        ),
      );

      // Récupérer les données du fichier depuis le service
      final data = await _declarationService.getFileData(declaration.id);
      if (data == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Fichier non trouvé'), backgroundColor: AppColors.error),
          );
        }
        return;
      }

      final fileName = declaration.fileName ?? 'declaration_${declaration.type.label}_${declaration.period}.pdf';
      final mimeType = FileDownloadHelper.getMimeType(fileName);

      if (kIsWeb) {
        // Téléchargement Web
        final blob = html.Blob([data], mimeType);
        final url = html.Url.createObjectUrlFromBlob(blob);
        final anchor = html.AnchorElement(href: url)
          ..setAttribute('download', fileName)
          ..style.display = 'none';
        html.document.body?.append(anchor);
        anchor.click();
        anchor.remove();
        html.Url.revokeObjectUrl(url);
      } else {
        // Mobile/Desktop
        final directory = await getApplicationDocumentsDirectory();
        final filePath = '${directory.path}/$fileName';
        final file = File(filePath);
        await file.writeAsBytes(data);
        await OpenFile.open(filePath);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Document "$fileName" téléchargé'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  /// Mettre é jour le statut d'une Déclaration
  Future<void> _updateDeclarationStatus(DeclarationModel declaration, DeclarationStatus newStatus) async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
              SizedBox(width: 12),
              Text('Mise é jour en cours...'),
            ],
          ),
          duration: Duration(seconds: 1),
        ),
      );

      await _declarationService.updateDeclarationStatus(
        declarationId: declaration.id, 
        status: newStatus,
      );
      await _loadDeclarations();

      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Statut mis é jour: ${newStatus.label}'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  /// Confirmer la suppression d'une Déclaration
  void _confirmDeleteDeclaration(DeclarationModel declaration) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning, color: AppColors.error),
            SizedBox(width: 8),
            Text('Supprimer la Déclaration'),
          ],
        ),
        content: Text(
          'Êtes-vous sûr de vouloir supprimer la déclaration ${declaration.type.label} - ${declaration.period} ?\n\nCette action est irréversible.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _deleteDeclaration(declaration);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Supprimer', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  /// Supprimer une Déclaration
  Future<void> _deleteDeclaration(DeclarationModel declaration) async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Suppression en cours...'), duration: Duration(seconds: 1)),
      );

      await _declarationService.deleteDeclaration(declaration.id);
      await _loadDeclarations();

      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Déclaration supprimée'), backgroundColor: AppColors.success),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  /// Dialog pour modifier une Déclaration
  void _showEditDeclarationDialog(DeclarationModel declaration) {
    final formKey = GlobalKey<FormState>();
    DeclarationType selectedType = declaration.type;
    final periodController = TextEditingController(text: declaration.period);
    DateTime selectedDueDate = declaration.dueDate;
    final amountController = TextEditingController(
      text: declaration.amount?.toString() ?? '',
    );
    final notesController = TextEditingController(text: declaration.notes ?? '');

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.info.withAlpha(25),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.edit, color: AppColors.info),
              ),
              const SizedBox(width: 12),
              const Text('Modifier Déclaration'),
            ],
          ),
          content: SizedBox(
            width: MediaQuery.of(context).size.width * 0.9,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Client (non modifiable)
                    InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Client',
                        prefixIcon: const Icon(Icons.person),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        filled: true,
                        fillColor: Colors.grey.shade100,
                      ),
                      child: Text('${declaration.userName} - ${declaration.companyName}'),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Type
                    DropdownButtonFormField<DeclarationType>(
                      value: selectedType,
                      decoration: InputDecoration(
                        labelText: 'Type',
                        prefixIcon: const Icon(Icons.category),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      items: DeclarationType.values.map((type) => DropdownMenuItem(
                        value: type,
                        child: Text('${type.icon} ${type.label}'),
                      )).toList(),
                      onChanged: (value) => setDialogState(() => selectedType = value!),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Période
                    TextFormField(
                      controller: periodController,
                      decoration: InputDecoration(
                        labelText: 'Période',
                        prefixIcon: const Icon(Icons.date_range),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      validator: (v) => v?.isEmpty ?? true ? 'Requis' : null,
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Date d'échéance
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDueDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030),
                        );
                        if (picked != null) {
                          setDialogState(() => selectedDueDate = picked);
                        }
                      },
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Date d\'échéance',
                          prefixIcon: const Icon(Icons.event),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        child: Text(
                          '${selectedDueDate.day.toString().padLeft(2, '0')}/${selectedDueDate.month.toString().padLeft(2, '0')}/${selectedDueDate.year}',
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Montant
                    TextFormField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Montant',
                        prefixIcon: const Icon(Icons.euro),
                        suffixText: '€',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Notes
                    TextFormField(
                      controller: notesController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: 'Notes',
                        prefixIcon: const Icon(Icons.notes),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            ElevatedButton.icon(
              onPressed: () async {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(context);
                  await _updateDeclaration(
                    declaration: declaration,
                    type: selectedType,
                    period: periodController.text,
                    dueDate: selectedDueDate,
                    amount: double.tryParse(amountController.text),
                    notes: notesController.text.isEmpty ? null : notesController.text,
                  );
                }
              },
              icon: const Icon(Icons.save, color: Colors.white),
              label: const Text('Enregistrer', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            ),
          ],
        ),
      ),
    );
  }

  /// Mettre é jour une Déclaration
  Future<void> _updateDeclaration({
    required DeclarationModel declaration,
    required DeclarationType type,
    required String period,
    required DateTime dueDate,
    double? amount,
    String? notes,
  }) async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mise é jour en cours...'), duration: Duration(seconds: 1)),
      );

      await _declarationService.updateDeclaration(
        declarationId: declaration.id,
        type: type,
        period: period,
        dueDate: dueDate,
        amount: amount,
        notes: notes,
      );
      await _loadDeclarations();

      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Déclaration mise é jour'), backgroundColor: AppColors.success),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  /// Dialog pour créer une nouvelle Déclaration
  void _showCreateDeclarationDialog() {
    // Controllers
    final formKey = GlobalKey<FormState>();
    UserModel? selectedClient;
    DeclarationType selectedType = DeclarationType.tva;
    final periodController = TextEditingController();
    DateTime selectedDueDate = DateTime.now().add(const Duration(days: 30));
    final amountController = TextEditingController();
    final notesController = TextEditingController();
    
    // Variables pour le fichier
    PlatformFile? selectedFile;
    Uint8List? fileBytes;

    // Liste des clients (utilisateurs non-admin)
    final clients = _allUsers.where((u) => u.role == UserRole.user).toList();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withAlpha(25),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.add_task, color: AppColors.primary),
              ),
              const SizedBox(width: 12),
              const Text('Nouvelle Déclaration'),
            ],
          ),
          content: SizedBox(
            width: MediaQuery.of(context).size.width * 0.9,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // sélection du client
                    DropdownButtonFormField<UserModel>(
                      decoration: InputDecoration(
                        labelText: 'Client *',
                        prefixIcon: const Icon(Icons.person),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      items: clients.map((client) => DropdownMenuItem(
                        value: client,
                        child: Text('${client.fullName} - ${client.companyName}'),
                      )).toList(),
                      onChanged: (value) => setDialogState(() => selectedClient = value),
                      validator: (value) => value == null ? 'sélectionnez un client' : null,
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Type de Déclaration
                    DropdownButtonFormField<DeclarationType>(
                      value: selectedType,
                      decoration: InputDecoration(
                        labelText: 'Type de Déclaration *',
                        prefixIcon: const Icon(Icons.category),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      items: DeclarationType.values.map((type) => DropdownMenuItem(
                        value: type,
                        child: Text('${type.icon} ${type.label}'),
                      )).toList(),
                      onChanged: (value) => setDialogState(() => selectedType = value!),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Période
                    TextFormField(
                      controller: periodController,
                      decoration: InputDecoration(
                        labelText: 'Période *',
                        hintText: 'Ex: Janvier 2026, T1 2026, Année 2025',
                        prefixIcon: const Icon(Icons.date_range),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      validator: (value) => value?.isEmpty ?? true ? 'Entrez la période' : null,
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Date d'échéance
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDueDate,
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (picked != null) {
                          setDialogState(() => selectedDueDate = picked);
                        }
                      },
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Date d\'échéance *',
                          prefixIcon: const Icon(Icons.event),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        child: Text(
                          '${selectedDueDate.day.toString().padLeft(2, '0')}/${selectedDueDate.month.toString().padLeft(2, '0')}/${selectedDueDate.year}',
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Montant (optionnel)
                    TextFormField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Montant (optionnel)',
                        hintText: 'Ex: 1500.00',
                        prefixIcon: const Icon(Icons.euro),
                        suffixText: '€',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Notes
                    TextFormField(
                      controller: notesController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: 'Notes (optionnel)',
                        hintText: 'Informations complémentaires...',
                        prefixIcon: const Icon(Icons.notes),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // sélection de fichier
                    const Text(
                      'Fichier joint (optionnel)',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: () async {
                        final result = await FilePicker.platform.pickFiles(
                          type: FileType.custom,
                          allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'doc', 'docx', 'xls', 'xlsx'],
                          withData: true,
                        );
                        if (result != null && result.files.isNotEmpty) {
                          setDialogState(() {
                            selectedFile = result.files.first;
                            fileBytes = selectedFile!.bytes;
                          });
                        }
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: selectedFile != null ? AppColors.success : AppColors.divider,
                            width: selectedFile != null ? 2 : 1,
                          ),
                          borderRadius: BorderRadius.circular(8),
                          color: selectedFile != null 
                              ? AppColors.success.withAlpha(20) 
                              : AppColors.background,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              selectedFile != null ? Icons.check_circle : Icons.attach_file,
                              color: selectedFile != null ? AppColors.success : AppColors.textSecondary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    selectedFile != null 
                                        ? selectedFile!.name 
                                        : 'Cliquez pour joindre un fichier',
                                    style: TextStyle(
                                      color: selectedFile != null ? AppColors.success : AppColors.textSecondary,
                                      fontWeight: selectedFile != null ? FontWeight.bold : FontWeight.normal,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (selectedFile != null)
                                    Text(
                                      '${(selectedFile!.size / 1024).toStringAsFixed(1)} KB',
                                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                    ),
                                ],
                              ),
                            ),
                            if (selectedFile != null)
                              IconButton(
                                icon: const Icon(Icons.close, size: 20),
                                onPressed: () {
                                  setDialogState(() {
                                    selectedFile = null;
                                    fileBytes = null;
                                  });
                                },
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            ElevatedButton.icon(
              onPressed: () async {
                if (formKey.currentState!.validate() && selectedClient != null) {
                  Navigator.pop(context);
                  await _createDeclaration(
                    client: selectedClient!,
                    type: selectedType,
                    period: periodController.text,
                    dueDate: selectedDueDate,
                    amount: double.tryParse(amountController.text),
                    notes: notesController.text.isEmpty ? null : notesController.text,
                    fileName: selectedFile?.name,
                    fileBytes: fileBytes,
                  );
                }
              },
              icon: const Icon(Icons.check, color: Colors.white),
              label: const Text('Créer', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Créer une nouvelle Déclaration
  Future<void> _createDeclaration({
    required UserModel client,
    required DeclarationType type,
    required String period,
    required DateTime dueDate,
    double? amount,
    String? notes,
    String? fileName,
    Uint8List? fileBytes,
  }) async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
              SizedBox(width: 12),
              Text('Création en cours...'),
            ],
          ),
          duration: Duration(seconds: 2),
        ),
      );

      await _declarationService.createDeclaration(
        userId: client.uid,
        userName: client.fullName,
        companyName: client.companyName,
        type: type,
        period: period,
        dueDate: dueDate,
        amount: amount,
        notes: notes,
        fileName: fileName,
        fileBytes: fileBytes,
      );
      await _loadDeclarations();

      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Déclaration ${type.label} créée pour ${client.fullName}'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  // ==================== PAGE CLIENTS ====================

  /// Contrôleur de recherche pour la page clients
  final TextEditingController _clientSearchController = TextEditingController();
  String _clientSearchQuery = '';

  /// Obtenir la liste des clients filtrés (non-admins uniquement)
  List<UserModel> get _clientsList {
    // S'assurer que _allUsers est chargé
    if (_allUsers.isEmpty) return [];
    
    final clients = _allUsers.where((u) => !u.isAdmin).toList();
    if (_clientSearchQuery.isEmpty) return clients;
    
    final query = _clientSearchQuery.toLowerCase();
    return clients.where((u) =>
      u.fullName.toLowerCase().contains(query) ||
      u.companyName.toLowerCase().contains(query) ||
      u.email.toLowerCase().contains(query)
    ).toList();
  }

  /// Page Clients
  Widget _buildClientsPage() {
    final theme = Theme.of(context);
    
    return RefreshIndicator(
      onRefresh: _loadUsers,
      child: Column(
        children: [
          // En-tête
          Container(
            padding: const EdgeInsets.all(16),
            color: theme.cardColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.business, color: AppColors.primary, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Gestion des Clients',
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '${_clientsList.length} client(s)',
                            style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Barre de recherche
                TextField(
                  controller: _clientSearchController,
                  decoration: InputDecoration(
                    hintText: 'Rechercher un client...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _clientSearchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              setState(() {
                                _clientSearchController.clear();
                                _clientSearchQuery = '';
                              });
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    filled: true,
                    fillColor: theme.brightness == Brightness.dark
                        ? Colors.grey.shade800
                        : Colors.grey.shade100,
                  ),
                  onChanged: (value) => setState(() => _clientSearchQuery = value),
                ),
              ],
            ),
          ),
          
          const Divider(height: 1),
          
          // Liste des clients
          Expanded(
            child: _isLoadingUsers
                ? const Center(child: CircularProgressIndicator())
                : _clientsList.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.search_off, size: 64, color: AppColors.textSecondary.withOpacity(0.5)),
                            const SizedBox(height: 16),
                            Text(
                              _clientSearchQuery.isEmpty ? 'Aucun client' : 'Aucun résultat pour "$_clientSearchQuery"',
                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _clientsList.length,
                        itemBuilder: (context, index) {
                          final client = _clientsList[index];
                          return _buildClientCard(client);
                        },
                      ),
          ),
        ],
      ),
    );
  }

  /// Carte client
  Widget _buildClientCard(UserModel client) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _showClientDetailDialog(client),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Avatar
              CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.primary.withOpacity(0.1),
                child: Text(
                  client.fullName.isNotEmpty ? client.fullName[0].toUpperCase() : '?',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              // Infos
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      client.fullName,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      client.companyName,
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.email_outlined, size: 14, color: AppColors.textSecondary),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            client.email,
                            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Badge abonnement
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: client.isPremium ? AppColors.premium.withOpacity(0.1) : Colors.grey.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  client.isPremium ? 'Premium' : 'Basic',
                  style: TextStyle(
                    color: client.isPremium ? AppColors.premium : AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  /// Dialog de détail client avec les 3 sections
  void _showClientDetailDialog(UserModel client) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ClientDetailBottomSheet(
        client: client,
        onSendDocument: () => _showSendDocumentToClientDialog(client),
        onAddDeclaration: () => _showCreateDeclarationForClientDialog(client),
      ),
    );
  }

  /// Dialog pour envoyer un document à un client spécifique
  void _showSendDocumentToClientDialog(UserModel client) {
    Navigator.pop(context); // Fermer le bottom sheet
    // Utiliser le callback existant mais avec le client pré-sélectionné
    _showSendDocumentDialogForClient(client);
  }

  /// Dialog pour créer une déclaration pour un client spécifique
  void _showCreateDeclarationForClientDialog(UserModel client) {
    Navigator.pop(context); // Fermer le bottom sheet
    _showCreateDeclarationDialogForClient(client);
  }

  /// Envoyer un document à un client spécifique
  void _showSendDocumentDialogForClient(UserModel client) async {
    String? selectedCategory;
    String description = '';
    PlatformFile? selectedFile;
    Uint8List? fileBytes;

    final categories = ['Bulletin de paie', 'Contrat', 'Attestation', 'Facture', 'Autre'];

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.send, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Envoyer à ${client.fullName}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Catégorie
                DropdownButtonFormField<String>(
                  value: selectedCategory,
                  decoration: InputDecoration(
                    labelText: 'Catégorie',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  items: categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (value) => setDialogState(() => selectedCategory = value),
                ),
                const SizedBox(height: 16),
                // Description
                TextField(
                  decoration: InputDecoration(
                    labelText: 'Description (optionnel)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  maxLines: 2,
                  onChanged: (value) => description = value,
                ),
                const SizedBox(height: 16),
                // Fichier
                OutlinedButton.icon(
                  onPressed: () async {
                    final result = await FilePicker.platform.pickFiles(
                      type: FileType.custom,
                      allowedExtensions: ['pdf', 'doc', 'docx', 'xls', 'xlsx', 'jpg', 'jpeg', 'png'],
                      withData: true,
                    );
                    if (result != null && result.files.isNotEmpty) {
                      setDialogState(() {
                        selectedFile = result.files.first;
                        fileBytes = selectedFile!.bytes;
                      });
                    }
                  },
                  icon: const Icon(Icons.attach_file),
                  label: Text(selectedFile?.name ?? 'Sélectionner un fichier'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                  ),
                ),
                if (selectedFile != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Taille: ${(selectedFile!.size / 1024).toStringAsFixed(1)} KB',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: (selectedCategory != null && selectedFile != null && fileBytes != null)
                  ? () async {
                      Navigator.pop(context);
                      await _sendDocumentToClient(
                        client: client,
                        category: selectedCategory!,
                        description: description,
                        fileName: selectedFile!.name,
                        fileBytes: fileBytes!,
                      );
                    }
                  : null,
              child: const Text('Envoyer'),
            ),
          ],
        ),
      ),
    );
  }

  /// Envoyer le document au client
  Future<void> _sendDocumentToClient({
    required UserModel client,
    required String category,
    required String description,
    required String fileName,
    required Uint8List fileBytes,
  }) async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Envoi en cours...'), duration: Duration(seconds: 2)),
      );

      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final adminName = authProvider.currentUser?.fullName ?? 'Admin';

      // Convertir les bytes en base64 pour le stockage
      final fileData = base64Encode(fileBytes);
      
      // Déterminer le type de fichier
      final extension = fileName.split('.').last.toLowerCase();
      String fileType = 'application/octet-stream';
      if (extension == 'pdf') fileType = 'application/pdf';
      else if (['jpg', 'jpeg'].contains(extension)) fileType = 'image/jpeg';
      else if (extension == 'png') fileType = 'image/png';
      
      // Convertir la catégorie en enum
      SentDocumentCategory docCategory;
      switch (category) {
        case 'Facture':
          docCategory = SentDocumentCategory.facture;
          break;
        case 'Contrat':
          docCategory = SentDocumentCategory.contrat;
          break;
        case 'Déclaration':
          docCategory = SentDocumentCategory.declaration;
          break;
        case 'Bilan':
          docCategory = SentDocumentCategory.bilan;
          break;
        case 'Attestation':
          docCategory = SentDocumentCategory.attestation;
          break;
        case 'Rapport':
          docCategory = SentDocumentCategory.rapport;
          break;
        case 'Courrier':
          docCategory = SentDocumentCategory.courrier;
          break;
        default:
          docCategory = SentDocumentCategory.other;
      }

      await SentDocumentService().createSentDocument(
        userId: client.uid,
        userName: client.fullName,
        companyName: client.companyName,
        title: fileName,
        description: description.isNotEmpty ? description : 'Document envoyé par l\'équipe comptable',
        fileName: fileName,
        fileType: fileType,
        fileSize: fileBytes.length,
        fileData: fileData,
        category: docCategory,
        sentBy: adminName,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Document envoyé à ${client.fullName}'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  /// Dialog pour créer une déclaration pour un client spécifique
  void _showCreateDeclarationDialogForClient(UserModel client) {
    DeclarationType? selectedType;
    String period = '';
    DateTime dueDate = DateTime.now().add(const Duration(days: 30));
    double? amount;
    String notes = '';
    PlatformFile? selectedFile;
    Uint8List? fileBytes;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.assignment_add, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Déclaration pour ${client.fullName}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Type
                DropdownButtonFormField<DeclarationType>(
                  value: selectedType,
                  decoration: InputDecoration(
                    labelText: 'Type de déclaration',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  items: DeclarationType.values.map((t) => 
                    DropdownMenuItem(value: t, child: Text(t.label))
                  ).toList(),
                  onChanged: (value) => setDialogState(() => selectedType = value),
                ),
                const SizedBox(height: 16),
                // Période
                TextField(
                  decoration: InputDecoration(
                    labelText: 'Période (ex: Janvier 2026)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onChanged: (value) => period = value,
                ),
                const SizedBox(height: 16),
                // Date limite
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Date limite'),
                  subtitle: Text('${dueDate.day}/${dueDate.month}/${dueDate.year}'),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: dueDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) {
                      setDialogState(() => dueDate = picked);
                    }
                  },
                ),
                const SizedBox(height: 16),
                // Montant
                TextField(
                  decoration: InputDecoration(
                    labelText: 'Montant (optionnel)',
                    prefixText: '€ ',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  keyboardType: TextInputType.number,
                  onChanged: (value) => amount = double.tryParse(value),
                ),
                const SizedBox(height: 16),
                // Notes
                TextField(
                  decoration: InputDecoration(
                    labelText: 'Notes (optionnel)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  maxLines: 2,
                  onChanged: (value) => notes = value,
                ),
                const SizedBox(height: 16),
                // Fichier
                OutlinedButton.icon(
                  onPressed: () async {
                    final result = await FilePicker.platform.pickFiles(
                      type: FileType.custom,
                      allowedExtensions: ['pdf', 'doc', 'docx', 'xls', 'xlsx'],
                      withData: true,
                    );
                    if (result != null && result.files.isNotEmpty) {
                      setDialogState(() {
                        selectedFile = result.files.first;
                        fileBytes = selectedFile!.bytes;
                      });
                    }
                  },
                  icon: const Icon(Icons.attach_file),
                  label: Text(selectedFile?.name ?? 'Joindre un fichier (optionnel)'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: (selectedType != null && period.isNotEmpty)
                  ? () async {
                      Navigator.pop(context);
                      await _createDeclarationForClient(
                        client: client,
                        type: selectedType!,
                        period: period,
                        dueDate: dueDate,
                        amount: amount,
                        notes: notes.isNotEmpty ? notes : null,
                        fileName: selectedFile?.name,
                        fileBytes: fileBytes,
                      );
                    }
                  : null,
              child: const Text('Créer'),
            ),
          ],
        ),
      ),
    );
  }

  /// Créer une déclaration pour un client
  Future<void> _createDeclarationForClient({
    required UserModel client,
    required DeclarationType type,
    required String period,
    required DateTime dueDate,
    double? amount,
    String? notes,
    String? fileName,
    Uint8List? fileBytes,
  }) async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Création en cours...'), duration: Duration(seconds: 2)),
      );

      await _declarationService.createDeclaration(
        userId: client.uid,
        userName: client.fullName,
        companyName: client.companyName,
        type: type,
        period: period,
        dueDate: dueDate,
        amount: amount,
        notes: notes,
        fileName: fileName,
        fileBytes: fileBytes,
      );

      await _loadDeclarations();

      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Déclaration ${type.label} créée pour ${client.fullName}'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  /// Navigation inférieure
  Widget _buildBottomNav() {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      child: BottomNavigationBar(
        currentIndex: _currentIndex,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Accueil'),
          BottomNavigationBarItem(icon: Icon(Icons.people), label: 'Utilisateurs'),
          BottomNavigationBarItem(icon: Icon(Icons.folder), label: 'Documents'),
          BottomNavigationBarItem(icon: Icon(Icons.assignment), label: 'Déclarations'),
          BottomNavigationBarItem(icon: Icon(Icons.business), label: 'Clients'),
        ],
        onTap: (index) {
          setState(() => _currentIndex = index);
        },
      ),
    );
  }
}
