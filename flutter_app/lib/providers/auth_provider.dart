import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';
import '../services/firebase_auth_service.dart';
import '../services/firebase_database_service.dart';
import '../services/notification_service.dart';
import '../constants/firebase_constants.dart';

/// État de l'authentification
enum AuthState {
  initial,
  loading,
  authenticated,
  unauthenticated,
  error,
}

/// Provider d'authentification avec ChangeNotifier
class AuthProvider extends ChangeNotifier {
  final FirebaseAuthService _authService = FirebaseAuthService();
  final FirebaseDatabaseService _databaseService = FirebaseDatabaseService();

  AuthState _state = AuthState.initial;
  UserModel? _currentUser;
  String? _errorMessage;
  
  // Stocker temporairement les credentials de l'admin pour la création d'utilisateurs
  String? _adminPassword;
  
  // Flag pour ignorer les changements d'auth pendant la création d'utilisateur
  bool _isCreatingUser = false;

  /// Getters
  AuthState get state => _state;
  UserModel? get currentUser => _currentUser;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _state == AuthState.authenticated;
  bool get isLoading => _state == AuthState.loading;
  bool get isAdmin => _currentUser?.isAdmin ?? false;
  bool get isPremium => _currentUser?.isPremium ?? false;
  bool get isBasic => _currentUser?.isBasic ?? false;

  /// Initialiser le provider
  Future<void> initialize() async {
    _state = AuthState.loading;
    notifyListeners();

    try {
      // Écouter les changements d'état d'authentification
      _authService.authStateChanges.listen((User? user) async {
        // Ignorer les changements pendant la création d'utilisateur
        if (_isCreatingUser) {
          print('🔒 Ignorer changement auth pendant création utilisateur');
          return;
        }
        
        // Ignorer si c'est le même utilisateur
        if (user != null && _currentUser != null && user.uid == _currentUser!.uid) {
          print('🔒 Même utilisateur, ignorer');
          return;
        }
        
        if (user != null) {
          await _loadUserData(user.uid);
        } else {
          _currentUser = null;
          _state = AuthState.unauthenticated;
          notifyListeners();
        }
      });

      // Vérifier si un utilisateur est déjà connecté
      final user = _authService.currentUser;
      if (user != null) {
        await _loadUserData(user.uid);
      } else {
        _state = AuthState.unauthenticated;
        notifyListeners();
      }
    } catch (e) {
      _errorMessage = e.toString();
      _state = AuthState.error;
      notifyListeners();
    }
  }

  /// Charger les données utilisateur depuis Firebase Database
  Future<void> _loadUserData(String uid) async {
    try {
      final userData = await _databaseService.getUserById(uid);
      
      if (userData != null) {
        // Vérifier si le compte est actif
        if (!userData.isActive) {
          await _authService.signOut();
          _errorMessage = 'Votre compte a été désactivé. Contactez l\'administrateur.';
          _state = AuthState.unauthenticated;
          notifyListeners();
          return;
        }

        _currentUser = userData;
        
        // Mettre à jour la dernière connexion
        await _databaseService.updateLastLogin(uid);
        
        _state = AuthState.authenticated;
        _errorMessage = null;
      } else {
        // L'utilisateur existe dans Auth mais pas dans Database
        _errorMessage = 'Profil utilisateur non trouvé.';
        _state = AuthState.unauthenticated;
        await _authService.signOut();
      }
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      _state = AuthState.error;
      notifyListeners();
    }
  }

  /// Connexion avec email et mot de passe
  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    _state = AuthState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final credential = await _authService.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (credential.user != null) {
        await _loadUserData(credential.user!.uid);
        
        // Stocker le mot de passe admin pour la création d'utilisateurs
        if (_currentUser?.isAdmin == true) {
          _adminPassword = password;
        }
        
        return _state == AuthState.authenticated;
      }
      
      _state = AuthState.unauthenticated;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = e.toString();
      _state = AuthState.error;
      notifyListeners();
      return false;
    }
  }

  /// Créer un nouvel utilisateur (admin seulement)
  Future<bool> createUser({
    required String email,
    required String password,
    required String fullName,
    required String companyName,
    String role = UserRole.user,
    String subscriptionType = SubscriptionType.basic,
    String? phone,
  }) async {
    _state = AuthState.loading;
    _errorMessage = null;
    notifyListeners();

    // Activer le flag pour ignorer les changements d'auth
    _isCreatingUser = true;

    try {
      // Vérifier qu'on a le mot de passe admin
      if (_adminPassword == null || _currentUser?.email == null) {
        print('❌ Session admin expirée - adminPassword: ${_adminPassword != null}, email: ${_currentUser?.email}');
        _isCreatingUser = false;
        throw Exception('Session admin expirée. Veuillez vous déconnecter et reconnecter.');
      }
      
      print('🔐 Création utilisateur: $email par admin ${_currentUser?.email}');
      
      // Créer l'utilisateur dans Firebase Auth et reconnecter l'admin
      final newUserUid = await _authService.createUserForAdmin(
        email: email,
        password: password,
        adminEmail: _currentUser!.email,
        adminPassword: _adminPassword!,
      );
      
      print('✅ Utilisateur créé avec UID: $newUserUid');

      // Créer le profil dans Realtime Database
      final newUser = UserModel(
        uid: newUserUid,
        email: email,
        fullName: fullName,
        companyName: companyName,
        role: role,
        subscriptionType: subscriptionType,
        phone: phone,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        createdBy: _currentUser?.uid,
      );

      await _databaseService.createUser(newUser);
      print('✅ Utilisateur créé dans Realtime Database');

      // Notifier le client de la création de son compte (in-app + email)
      if (role == UserRole.user) {
        try {
          print('📧 Envoi email de bienvenue à ${newUser.email}...');
          await NotificationService().onAccountCreated(
            client: newUser,
            temporaryPassword: password,
          );
          print('✅ Email de bienvenue envoyé avec succès');
        } catch (e) {
          print('❌ Erreur envoi email: $e');
          // Ne pas bloquer la création si la notification échoue
        }
      }
      
      // Désactiver le flag
      _isCreatingUser = false;
      
      // L'admin reste connecté
      _state = AuthState.authenticated;
      notifyListeners();
      return true;
    } catch (e) {
      _isCreatingUser = false;
      _errorMessage = e.toString();
      _state = AuthState.error;
      notifyListeners();
      return false;
    }
  }

  /// Déconnexion
  Future<void> signOut() async {
    _state = AuthState.loading;
    notifyListeners();

    try {
      await _authService.signOut();
      _currentUser = null;
      _adminPassword = null; // Nettoyer le mot de passe admin
      _state = AuthState.unauthenticated;
      _errorMessage = null;
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      _state = AuthState.error;
      notifyListeners();
    }
  }

  /// Réinitialisation du mot de passe
  Future<bool> resetPassword({required String email}) async {
    _state = AuthState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authService.sendPasswordResetEmail(email: email);
      _state = AuthState.unauthenticated;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      _state = AuthState.error;
      notifyListeners();
      return false;
    }
  }

  /// Mettre à jour le profil utilisateur
  Future<bool> updateProfile({
    String? fullName,
    String? companyName,
    String? phone,
    String? avatar,
  }) async {
    if (_currentUser == null) return false;

    try {
      final updatedUser = _currentUser!.copyWith(
        fullName: fullName,
        companyName: companyName,
        phone: phone,
        avatar: avatar,
        updatedAt: DateTime.now(),
      );

      await _databaseService.updateUser(updatedUser);
      _currentUser = updatedUser;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// Effacer le message d'erreur
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
