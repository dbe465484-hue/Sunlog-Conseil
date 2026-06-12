import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_routes.dart';
import '../../constants/firebase_constants.dart';
import '../../models/user_model.dart';
import '../../services/firebase_database_service.dart';
import '../../widgets/custom_button.dart';

/// Écran de configuration initiale pour créer les premiers comptes
/// Accessible directement pour le setup initial
class InitialSetupScreen extends StatefulWidget {
  const InitialSetupScreen({super.key});

  @override
  State<InitialSetupScreen> createState() => _InitialSetupScreenState();
}

class _InitialSetupScreenState extends State<InitialSetupScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseDatabaseService _databaseService = FirebaseDatabaseService();
  
  bool _isCreating = false;
  String _status = '';
  final List<String> _logs = [];

  /// Ajouter un log
  void _addLog(String message, {bool isError = false}) {
    setState(() {
      _logs.add('${isError ? "❌" : "✅"} $message');
      _status = message;
    });
  }

  /// Créer un compte admin
  Future<void> _createAdminAccount() async {
    setState(() {
      _isCreating = true;
      _logs.clear();
    });

    try {
      _addLog('Création du compte Admin...');
      
      // Créer le compte Firebase Auth
      final credential = await _auth.createUserWithEmailAndPassword(
        email: 'admin@sunlogconseil.fr',
        password: 'Admin123!',
      );

      if (credential.user != null) {
        // Créer le profil dans la base de données
        final adminUser = UserModel(
          uid: credential.user!.uid,
          email: 'admin@sunlogconseil.fr',
          fullName: 'Administrateur Sunlog',
          companyName: 'Sunlog Conseil',
          role: UserRole.admin,
          subscriptionType: SubscriptionType.premium,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );

        try {
          await _databaseService.createUser(adminUser);
          _addLog('Profil enregistré dans la base de données');
        } catch (dbError) {
          _addLog('Erreur DB: $dbError', isError: true);
        }
        _addLog('Compte Admin créé avec succès !');
        _addLog('Email: admin@sunlogconseil.fr');
        _addLog('Mot de passe: Admin123!');
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use') {
        _addLog('Le compte admin existe déjà', isError: true);
      } else {
        _addLog('Erreur: ${e.message}', isError: true);
      }
    } catch (e) {
      _addLog('Erreur: $e', isError: true);
    } finally {
      setState(() => _isCreating = false);
      await _auth.signOut();
    }
  }

  /// Créer un compte client Basic
  Future<void> _createBasicClientAccount() async {
    setState(() {
      _isCreating = true;
      _logs.clear();
    });

    try {
      _addLog('Création du compte Client Basic...');
      
      final credential = await _auth.createUserWithEmailAndPassword(
        email: 'client.basic@test.fr',
        password: 'Client123!',
      );

      if (credential.user != null) {
        final basicUser = UserModel(
          uid: credential.user!.uid,
          email: 'client.basic@test.fr',
          fullName: 'Jean Dupont',
          companyName: 'Entreprise ABC',
          role: UserRole.user,
          subscriptionType: SubscriptionType.basic,
          phone: '01 23 45 67 89',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );

        await _databaseService.createUser(basicUser);
        _addLog('Compte Client Basic créé avec succès !');
        _addLog('Email: client.basic@test.fr');
        _addLog('Mot de passe: Client123!');
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use') {
        _addLog('Le compte Basic existe déjà', isError: true);
      } else {
        _addLog('Erreur: ${e.message}', isError: true);
      }
    } catch (e) {
      _addLog('Erreur: $e', isError: true);
    } finally {
      setState(() => _isCreating = false);
      await _auth.signOut();
    }
  }

  /// Créer un compte client Premium
  Future<void> _createPremiumClientAccount() async {
    setState(() {
      _isCreating = true;
      _logs.clear();
    });

    try {
      _addLog('Création du compte Client Premium...');
      
      final credential = await _auth.createUserWithEmailAndPassword(
        email: 'client.premium@test.fr',
        password: 'Client123!',
      );

      if (credential.user != null) {
        final premiumUser = UserModel(
          uid: credential.user!.uid,
          email: 'client.premium@test.fr',
          fullName: 'Marie Martin',
          companyName: 'Société Premium SARL',
          role: UserRole.user,
          subscriptionType: SubscriptionType.premium,
          phone: '01 98 76 54 32',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );

        await _databaseService.createUser(premiumUser);
        _addLog('Compte Client Premium créé avec succès !');
        _addLog('Email: client.premium@test.fr');
        _addLog('Mot de passe: Client123!');
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use') {
        _addLog('Le compte Premium existe déjà', isError: true);
      } else {
        _addLog('Erreur: ${e.message}', isError: true);
      }
    } catch (e) {
      _addLog('Erreur: $e', isError: true);
    } finally {
      setState(() => _isCreating = false);
      await _auth.signOut();
    }
  }

  /// Créer tous les comptes de test
  Future<void> _createAllAccounts() async {
    setState(() {
      _isCreating = true;
      _logs.clear();
    });

    // Admin
    await _createSingleAccount(
      email: 'admin@sunlogconseil.fr',
      password: 'Admin123!',
      fullName: 'Administrateur Sunlog',
      companyName: 'Sunlog Conseil',
      role: UserRole.admin,
      subscriptionType: SubscriptionType.premium,
    );

    // Client Basic
    await _createSingleAccount(
      email: 'client.basic@test.fr',
      password: 'Client123!',
      fullName: 'Jean Dupont',
      companyName: 'Entreprise ABC',
      role: UserRole.user,
      subscriptionType: SubscriptionType.basic,
      phone: '01 23 45 67 89',
    );

    // Client Premium
    await _createSingleAccount(
      email: 'client.premium@test.fr',
      password: 'Client123!',
      fullName: 'Marie Martin',
      companyName: 'Société Premium SARL',
      role: UserRole.user,
      subscriptionType: SubscriptionType.premium,
      phone: '01 98 76 54 32',
    );

    setState(() => _isCreating = false);
    _addLog('---');
    _addLog('Configuration terminée !');
  }

  /// Créer un seul compte
  Future<void> _createSingleAccount({
    required String email,
    required String password,
    required String fullName,
    required String companyName,
    required String role,
    required String subscriptionType,
    String? phone,
  }) async {
    try {
      _addLog('Création: $email...');
      
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (credential.user != null) {
        final user = UserModel(
          uid: credential.user!.uid,
          email: email,
          fullName: fullName,
          companyName: companyName,
          role: role,
          subscriptionType: subscriptionType,
          phone: phone,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );

        try {
          await _databaseService.createUser(user);
          _addLog('$email créé + DB ✓');
        } catch (dbError) {
          _addLog('$email créé mais erreur DB: $dbError', isError: true);
        }
      }
      
      await _auth.signOut();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use') {
        _addLog('$email existe déjà', isError: true);
      } else {
        _addLog('Erreur $email: ${e.message}', isError: true);
      }
    } catch (e) {
      _addLog('Erreur: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        title: const Text('Configuration Initiale'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.login),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(13),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Column(
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withAlpha(30),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.settings,
                      size: 40,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Configuration Initiale',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Créez les comptes de test pour Sunlog Conseil',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 24),
            
            // Boutons de création
            _buildAccountButton(
              title: 'Créer tous les comptes',
              subtitle: 'Admin + Client Basic + Client Premium',
              icon: Icons.group_add,
              color: AppColors.success,
              onPressed: _isCreating ? null : _createAllAccounts,
            ),
            
            const SizedBox(height: 16),
            
            _buildAccountButton(
              title: 'Compte Admin',
              subtitle: 'admin@sunlogconseil.fr / Admin123!',
              icon: Icons.admin_panel_settings,
              color: AppColors.secondary,
              onPressed: _isCreating ? null : _createAdminAccount,
            ),
            
            const SizedBox(height: 12),
            
            _buildAccountButton(
              title: 'Client Basic',
              subtitle: 'client.basic@test.fr / Client123!',
              icon: Icons.person,
              color: AppColors.info,
              onPressed: _isCreating ? null : _createBasicClientAccount,
            ),
            
            const SizedBox(height: 12),
            
            _buildAccountButton(
              title: 'Client Premium',
              subtitle: 'client.premium@test.fr / Client123!',
              icon: Icons.star,
              color: AppColors.premium,
              onPressed: _isCreating ? null : _createPremiumClientAccount,
            ),
            
            const SizedBox(height: 24),
            
            // Logs
            if (_logs.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.terminal, size: 20),
                        const SizedBox(width: 8),
                        const Text(
                          'Logs',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        if (_isCreating)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                      ],
                    ),
                    const Divider(),
                    ..._logs.map((log) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        log,
                        style: TextStyle(
                          fontSize: 12,
                          fontFamily: 'monospace',
                          color: log.contains('❌') 
                            ? AppColors.error 
                            : AppColors.textPrimary,
                        ),
                      ),
                    )),
                  ],
                ),
              ),
            
            const SizedBox(height: 24),
            
            // Bouton retour login
            CustomButton(
              text: 'Aller à la page de connexion',
              type: CustomButtonType.primary,
              icon: Icons.login,
              onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.login),
            ),
            
            const SizedBox(height: 16),
            
            // Infos
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.info.withAlpha(20),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.info, color: AppColors.info, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Comptes de test',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.info,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildCredentialInfo('Admin', 'admin@sunlogconseil.fr', 'Admin123!'),
                  _buildCredentialInfo('Basic', 'client.basic@test.fr', 'Client123!'),
                  _buildCredentialInfo('Premium', 'client.premium@test.fr', 'Client123!'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Bouton de création de compte
  Widget _buildAccountButton({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    VoidCallback? onPressed,
  }) {
    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withAlpha(50)),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withAlpha(30),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                size: 16,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Info credentials
  Widget _buildCredentialInfo(String type, String email, String password) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 70,
            child: Text(
              type,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            child: Text(
              email,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          Text(
            password,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}
