import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_routes.dart';
import '../../constants/firebase_constants.dart';
import '../../providers/auth_provider.dart';
import '../../services/sent_document_service.dart';
import '../../services/document_service.dart';
import '../../services/declaration_service.dart';
import '../../services/firebase_database_service.dart';
import '../../models/document_model.dart';
import '../../models/declaration_model.dart';
import '../notifications/notifications_screen.dart';
import 'documents_screen.dart';
import 'declarations_screen.dart';
import 'received_documents_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';

/// Dashboard Client (Basic et Premium)
class ClientDashboardScreen extends StatefulWidget {
  const ClientDashboardScreen({super.key});

  @override
  State<ClientDashboardScreen> createState() => _ClientDashboardScreenState();
}

class _ClientDashboardScreenState extends State<ClientDashboardScreen> {
  final SentDocumentService _sentDocumentService = SentDocumentService();
  final DocumentService _documentService = DocumentService();
  final DeclarationService _declarationService = DeclarationService();
  
  int _currentIndex = 0;
  int _unreadDocsCount = 0;
  bool _showPremiumCard = true; // Contrôler la visibilité de la carte premium
  
  // Donnees reelles
  List<DocumentModel> _allDocuments = [];
  List<DeclarationModel> _allDeclarations = [];
  bool _isLoadingData = false;

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    if (_isLoadingData) return;
    setState(() => _isLoadingData = true);
    try {
      await Future.wait([
        _loadUnreadCount(),
        _loadDocuments(),
        _loadDeclarations(),
      ]);
    } catch (e) {
      debugPrint('Erreur lors du chargement des donnees: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingData = false);
      }
    }
  }

  Future<void> _loadDocuments() async {
    try {
      final documents = await _documentService.getAllDocuments();
      if (mounted) {
        setState(() {
          _allDocuments = documents;
        });
      }
    } catch (e) {
      debugPrint('Erreur chargement documents: $e');
    }
  }

  Future<void> _loadDeclarations() async {
    try {
      final declarations = await _declarationService.getAllDeclarations();
      if (mounted) {
        setState(() {
          _allDeclarations = declarations;
        });
      }
    } catch (e) {
      debugPrint('Erreur chargement declarations: $e');
    }
  }

  Future<void> _loadUnreadCount() async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final userId = authProvider.currentUser?.uid ?? '';
      if (userId.isNotEmpty) {
        final count = await _sentDocumentService.getUnreadCount(userId);
        if (mounted) {
          setState(() => _unreadDocsCount = count);
        }
      }
    } catch (e) {
      // Ignorer les erreurs silencieusement
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, child) {
        final user = authProvider.currentUser;
        
        if (user == null) {
          // Rediriger vers login si pas d'utilisateur
          WidgetsBinding.instance.addPostFrameCallback((_) {
            Navigator.pushReplacementNamed(context, AppRoutes.login);
          });
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        return Scaffold(
          appBar: _buildAppBar(authProvider),
          body: _buildBody(authProvider),
          bottomNavigationBar: _buildBottomNav(),
        );
      },
    );
  }

  /// AppBar personnalisée
  PreferredSizeWidget _buildAppBar(AuthProvider authProvider) {
    final user = authProvider.currentUser!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    return AppBar(
      elevation: 0,
      title: Row(
        children: [
          // Logo
          Container(
            width: 36,
            height: 36,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Image.asset(
                'assets/Sunlog Conseil icon.png',
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return const Icon(Icons.business, color: AppColors.primary, size: 20);
                },
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sunlog Conseil',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  user.companyName,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withOpacity(0.8),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        // Bouton notifications
        NotificationBadge(
          userId: user.uid,
          child: IconButton(
            icon: const Icon(Icons.notifications_outlined, color: Colors.white),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => NotificationsScreen(userId: user.uid),
                ),
              );
            },
          ),
        ),
        // Badge Premium
        if (user.isPremium)
          Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.premium,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.star, color: Colors.white, size: 14),
                SizedBox(width: 4),
                Text(
                  'Premium',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        // Menu utilisateur
        PopupMenuButton<String>(
          icon: const Icon(Icons.account_circle, color: Colors.white, size: 28),
          onSelected: (value) => _handleMenuAction(value, authProvider),
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'profile',
              child: Row(
                children: [
                  Icon(Icons.person, color: AppColors.textPrimary),
                  SizedBox(width: 12),
                  Text('Mon profil'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'settings',
              child: Row(
                children: [
                  Icon(Icons.settings, color: AppColors.textPrimary),
                  SizedBox(width: 12),
                  Text('Paramètres'),
                ],
              ),
            ),
            const PopupMenuDivider(),
            const PopupMenuItem(
              value: 'logout',
              child: Row(
                children: [
                  Icon(Icons.logout, color: AppColors.error),
                  SizedBox(width: 12),
                  Text('Déconnexion', style: TextStyle(color: AppColors.error)),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Gestion des actions du menu
  void _handleMenuAction(String action, AuthProvider authProvider) {
    switch (action) {
      case 'profile':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const ProfileScreen()),
        );
        break;
      case 'settings':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const SettingsScreen()),
        );
        break;
      case 'logout':
        _showLogoutDialog(authProvider);
        break;
    }
  }

  /// Upgrader l'utilisateur à Premium
  Future<void> _upgradeToPremium(AuthProvider authProvider) async {
    try {
      final user = authProvider.currentUser;
      if (user == null) return;

      // Afficher un dialogue de confirmation
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.star, color: AppColors.premium, size: 28),
              const SizedBox(width: 12),
              const Text('Passer à Premium'),
            ],
          ),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Vous allez bénéficier de :'),
              SizedBox(height: 12),
              Row(
                children: [
                  Icon(Icons.check_circle, color: AppColors.success, size: 20),
                  SizedBox(width: 8),
                  Expanded(child: Text('Support prioritaire sous 24h')),
                ],
              ),
              SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.check_circle, color: AppColors.success, size: 20),
                  SizedBox(width: 8),
                  Expanded(child: Text('Déclarations illimitées')),
                ],
              ),
              SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.check_circle, color: AppColors.success, size: 20),
                  SizedBox(width: 8),
                  Expanded(child: Text('Fonctionnalités exclusives')),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.premium,
                foregroundColor: Colors.white,
              ),
              child: const Text('Confirmer'),
            ),
          ],
        ),
      );

      if (confirm != true) return;

      // Afficher un loader
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const Center(
            child: CircularProgressIndicator(),
          ),
        );
      }

      // Mettre à jour dans Firebase
      final databaseService = FirebaseDatabaseService();
      final updatedUser = user.copyWith(subscriptionType: SubscriptionType.premium);
      await databaseService.updateUser(updatedUser);

      // Recharger l'utilisateur dans le provider
      await authProvider.initialize();

      // Fermer le loader
      if (mounted) {
        Navigator.pop(context);
      }

      // Afficher un message de succès
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.celebration, color: Colors.white),
                SizedBox(width: 12),
                Expanded(
                  child: Text('Bienvenue dans Premium ! 🎉'),
                ),
              ],
            ),
            backgroundColor: AppColors.premium,
            duration: Duration(seconds: 3),
          ),
        );

        // Rafraîchir l'écran pour afficher le formulaire
        setState(() {});
      }
    } catch (e) {
      // Fermer le loader en cas d'erreur
      if (mounted) {
        Navigator.pop(context);
      }

      // Afficher l'erreur
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de l\'upgrade : $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  /// Dialogue de déconnexion
  void _showLogoutDialog(AuthProvider authProvider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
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
        return _buildHomePage(authProvider);
      case 1:
        return _buildDocumentsPage(authProvider);
      case 2:
        return _buildReceivedDocsPage(authProvider);
      case 3:
        return _buildDeclarationsPage(authProvider);
      case 4:
        return _buildSupportPage(authProvider);
      default:
        return _buildHomePage(authProvider);
    }
  }

  /// Page d'accueil / Dashboard
  Widget _buildHomePage(AuthProvider authProvider) {
    final user = authProvider.currentUser!;
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Premium en haut (si non-premium)
          if (!user.isPremium && _showPremiumCard) ...[
            _buildPremiumPromoCard(),
            const SizedBox(height: 20),
          ],
          
          // Message de bienvenue
          _buildWelcomeCard(user),
          
          const SizedBox(height: 20),
          
          // Statistiques rapides
          _buildQuickStats(),
          
          const SizedBox(height: 20),
          
          // Actions en cours et demandes en cours
          _buildPendingActionsSection(),
        ],
      ),
    );
  }

  /// Section Actions en cours et Demandes en cours
  Widget _buildPendingActionsSection() {
    final theme = Theme.of(context);
    
    // Filtrer les declarations en cours
    final inProgressDeclarations = _allDeclarations
        .where((d) => d.status == DeclarationStatus.inProgress || d.status == DeclarationStatus.pending)
        .toList();
    
    // Filtrer les documents en attente
    final pendingDocuments = _allDocuments
        .where((d) => d.status == DocumentStatus.pending)
        .toList();
    
    final totalPending = inProgressDeclarations.length + pendingDocuments.length;
    
    if (totalPending == 0) {
      return const SizedBox.shrink();
    }
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.warning.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.pending_actions,
                  color: AppColors.warning,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Actions en cours',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    Text(
                      '$totalPending element(s) a traiter',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          
          if (inProgressDeclarations.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.warning.withOpacity(0.05),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Declarations en cours: ${inProgressDeclarations.length}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.warning,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...inProgressDeclarations.take(2).map((decl) => Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        const Icon(Icons.circle, size: 6, color: AppColors.warning),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${decl.type.label} - ${decl.period}',
                            style: const TextStyle(fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  )),
                ],
              ),
            ),
          ],
          
          if (pendingDocuments.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.info.withOpacity(0.05),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Documents en attente: ${pendingDocuments.length}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.info,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...pendingDocuments.take(2).map((doc) => Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        const Icon(Icons.circle, size: 6, color: AppColors.info),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            doc.originalName,
                            style: const TextStyle(fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  )),
                ],
              ),
            ),
          ],
          
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: () => setState(() => _currentIndex = 3),
              child: const Text('Voir tous les details'),
            ),
          ),
        ],
      ),
    );
  }

  /// Carte de bienvenue
  Widget _buildWelcomeCard(user) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bonjour, ${user.fullName.split(' ').first} 👋',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Bienvenue sur votre espace ${user.isPremium ? "Premium" : "client"}',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white.withOpacity(0.9),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.dashboard,
              color: Colors.white,
              size: 32,
            ),
          ),
        ],
      ),
    );
  }

  /// Statistiques rapides
  Widget _buildQuickStats() {
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            'Documents',
            '${_allDocuments.length}',
            Icons.folder,
            AppColors.info,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            'Declarations',
            '${_allDeclarations.length}',
            Icons.description,
            AppColors.success,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            'Non lus',
            '$_unreadDocsCount',
            Icons.mail,
            AppColors.warning,
          ),
        ),
      ],
    );
  }

  /// Carte de statistique
  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: theme.textTheme.bodyLarge?.color,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
            ),
          ),
        ],
      ),
    );
  }

  /// Carte promo Premium
  Widget _buildPremiumPromoCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.premium.withOpacity(0.8),
            AppColors.primary.withOpacity(0.6),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: AppColors.premium.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(Icons.star, color: Colors.white, size: 24),
                    const SizedBox(width: 8),
                    const Text(
                      'Passer à Premium',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => setState(() => _showPremiumCard = false),
                icon: const Icon(Icons.close, color: Colors.white),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Débloquez le support prioritaire, les déclarations illimitées et bien plus !',
            style: TextStyle(
              fontSize: 14,
              color: Colors.white.withOpacity(0.9),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                setState(() => _currentIndex = 4); // Naviguer vers page support
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.premium,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              child: const Text(
                'En savoir plus',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Page Documents - Affiche l'écran de gestion des documents
  Widget _buildDocumentsPage(AuthProvider authProvider) {
    // Utiliser le widget documents complet mais sans le Scaffold (déjà dans le dashboard)
    return const _EmbeddedDocumentsScreen();
  }

  /// Page Documents Reçus (envoyés par l'admin/comptable)
  Widget _buildReceivedDocsPage(AuthProvider authProvider) {
    return const ReceivedDocumentsScreenContent();
  }

  /// Page Déclarations
  Widget _buildDeclarationsPage(AuthProvider authProvider) {
    return const ClientDeclarationsScreenContent();
  }

  /// Page Support
  Widget _buildSupportPage(AuthProvider authProvider) {
    final user = authProvider.currentUser!;
    
    // Vérifier si l'utilisateur est premium
    if (!user.isPremium) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.premium.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.lock_outline,
                  size: 60,
                  color: AppColors.premium,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Support Premium uniquement',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'Le formulaire de contact est réservé aux membres Premium.\nPassez à Premium pour bénéficier du support prioritaire.',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: () async {
                  // Upgrader l'utilisateur à Premium
                  await _upgradeToPremium(authProvider);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.premium,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                ),
                icon: const Icon(Icons.star),
                label: const Text('Découvrir le Support Premium'),
              ),
            ],
          ),
        ),
      );
    }
    
    // Formulaire de contact pour les premium
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // En-tête Premium
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.premium, AppColors.premiumDark],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.star, color: Colors.white, size: 28),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Support Premium',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'Réponse sous 24h garantie',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Titre
          const Text(
            'Formulaire de contact',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Notre équipe vous répondra dans les plus brefs délais.',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Formulaire
          _buildContactForm(),
        ],
      ),
    );
  }
  
  /// Formulaire de contact
  Widget _buildContactForm() {
    final theme = Theme.of(context);
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Sujet
          const Text(
            'Sujet',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            decoration: InputDecoration(
              hintText: 'Objet de votre demande',
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          ),
          
          const SizedBox(height: 20),
          
          // Catégorie
          const Text(
            'Catégorie',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            decoration: InputDecoration(
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
            hint: const Text('Sélectionner une catégorie'),
            items: const [
              DropdownMenuItem(value: 'technique', child: Text('Question technique')),
              DropdownMenuItem(value: 'facturation', child: Text('Facturation')),
              DropdownMenuItem(value: 'declaration', child: Text('Déclarations')),
              DropdownMenuItem(value: 'document', child: Text('Documents')),
              DropdownMenuItem(value: 'autre', child: Text('Autre')),
            ],
            onChanged: (value) {},
          ),
          
          const SizedBox(height: 20),
          
          // Message
          const Text(
            'Message',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            maxLines: 6,
            decoration: InputDecoration(
              hintText: 'Décrivez votre demande en détail...',
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.all(16),
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Bouton envoyer
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                // TODO: Envoyer le formulaire
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Votre message a été envoyé avec succès !'),
                    backgroundColor: AppColors.success,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              icon: const Icon(Icons.send),
              label: const Text(
                'Envoyer le message',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Info contact
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.info.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: AppColors.info, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'En cas d\'urgence : support@sunlogconseil.fr',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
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
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
          // Recharger le compteur quand on change d'onglet
          if (index == 2) {
            _loadUnreadCount();
          }
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: Theme.of(context).cardColor,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textSecondary,
        selectedFontSize: 12,
        unselectedFontSize: 12,
        items: [
          const BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Accueil',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.folder_outlined),
            activeIcon: Icon(Icons.folder),
            label: 'Documents',
          ),
          BottomNavigationBarItem(
            icon: _unreadDocsCount > 0
              ? Badge(
                  label: Text('$_unreadDocsCount'),
                  child: const Icon(Icons.inbox_outlined),
                )
              : const Icon(Icons.inbox_outlined),
            activeIcon: _unreadDocsCount > 0
              ? Badge(
                  label: Text('$_unreadDocsCount'),
                  child: const Icon(Icons.inbox),
                )
              : const Icon(Icons.inbox),
            label: 'Reçus',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.description_outlined),
            activeIcon: Icon(Icons.description),
            label: 'Déclarations',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.support_agent_outlined),
            activeIcon: Icon(Icons.support_agent),
            label: 'Support',
          ),
        ],
      ),
    );
  }
}

/// Widget embarqué pour afficher les documents dans le dashboard
/// Évite de naviguer vers une nouvelle page
class _EmbeddedDocumentsScreen extends StatelessWidget {
  const _EmbeddedDocumentsScreen();

  @override
  Widget build(BuildContext context) {
    // Retourne l'écran documents complet (il a son propre state)
    return const ClientDocumentsScreenContent();
  }
}
