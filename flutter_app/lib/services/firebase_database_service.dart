import 'package:firebase_database/firebase_database.dart';
import '../models/user_model.dart';
import '../constants/firebase_constants.dart';

/// Service Firebase Realtime Database
class FirebaseDatabaseService {
  // Singleton pattern
  static final FirebaseDatabaseService _instance = FirebaseDatabaseService._internal();
  factory FirebaseDatabaseService() => _instance;
  FirebaseDatabaseService._internal();

  // Référence à la base de données avec l'URL correcte
  late final DatabaseReference _database;
  bool _initialized = false;

  /// Initialiser la référence de la base de données
  DatabaseReference get database {
    if (!_initialized) {
      _database = FirebaseDatabase.instance.ref();
      // Configurer l'URL si nécessaire
      FirebaseDatabase.instance.databaseURL = FirebaseConstants.databaseUrl;
      _initialized = true;
    }
    return _database;
  }

  // ==================== USERS ====================

  /// Référence aux utilisateurs
  DatabaseReference get _usersRef => database.child(FirebaseConstants.usersPath);

  /// Récupérer un utilisateur par UID
  Future<UserModel?> getUserById(String uid) async {
    try {
      final snapshot = await _usersRef.child(uid).get();
      if (snapshot.exists && snapshot.value != null) {
        return UserModel.fromMap(
          snapshot.value as Map<dynamic, dynamic>,
          uid,
        );
      }
      return null;
    } catch (e) {
      throw 'Erreur lors de la récupération de l\'utilisateur: $e';
    }
  }

  /// Créer un nouvel utilisateur
  Future<void> createUser(UserModel user) async {
    try {
      await _usersRef.child(user.uid).set(user.toMap());
    } catch (e) {
      throw 'Erreur lors de la création de l\'utilisateur: $e';
    }
  }

  /// Mettre à jour un utilisateur
  Future<void> updateUser(UserModel user) async {
    try {
      await _usersRef.child(user.uid).update(user.toMap());
    } catch (e) {
      throw 'Erreur lors de la mise à jour de l\'utilisateur: $e';
    }
  }

  /// Supprimer un utilisateur
  Future<void> deleteUser(String uid) async {
    try {
      await _usersRef.child(uid).remove();
    } catch (e) {
      throw 'Erreur lors de la suppression de l\'utilisateur: $e';
    }
  }

  /// Récupérer tous les utilisateurs (admin seulement)
  Future<List<UserModel>> getAllUsers() async {
    try {
      final snapshot = await _usersRef.get();
      if (snapshot.exists && snapshot.value != null) {
        final data = snapshot.value as Map<dynamic, dynamic>;
        return data.entries.map((entry) {
          return UserModel.fromMap(
            entry.value as Map<dynamic, dynamic>,
            entry.key as String,
          );
        }).toList();
      }
      return [];
    } catch (e) {
      throw 'Erreur lors de la récupération des utilisateurs: $e';
    }
  }

  /// Récupérer uniquement les clients (role = 'user')
  Future<List<UserModel>> getAllClients() async {
    try {
      final snapshot = await _usersRef
          .orderByChild('role')
          .equalTo(UserRole.user)
          .get();
      if (snapshot.exists && snapshot.value != null) {
        final data = snapshot.value as Map<dynamic, dynamic>;
        return data.entries.map((entry) {
          return UserModel.fromMap(
            entry.value as Map<dynamic, dynamic>,
            entry.key as String,
          );
        }).toList();
      }
      return [];
    } catch (e) {
      throw 'Erreur lors de la récupération des clients: $e';
    }
  }

  /// Mettre à jour la date de dernière connexion
  Future<void> updateLastLogin(String uid) async {
    try {
      await _usersRef.child(uid).update({
        'lastLogin': DateTime.now().millisecondsSinceEpoch,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (e) {
      throw 'Erreur lors de la mise à jour de la dernière connexion: $e';
    }
  }

  /// Activer/Désactiver un utilisateur
  Future<void> toggleUserActive(String uid, bool isActive) async {
    try {
      await _usersRef.child(uid).update({
        'isActive': isActive,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (e) {
      throw 'Erreur lors de la modification du statut: $e';
    }
  }

  /// Stream d'un utilisateur (temps réel)
  Stream<UserModel?> getUserStream(String uid) {
    return _usersRef.child(uid).onValue.map((event) {
      if (event.snapshot.exists && event.snapshot.value != null) {
        return UserModel.fromMap(
          event.snapshot.value as Map<dynamic, dynamic>,
          uid,
        );
      }
      return null;
    });
  }

  /// Stream de tous les utilisateurs (temps réel - admin)
  Stream<List<UserModel>> getAllUsersStream() {
    return _usersRef.onValue.map((event) {
      if (event.snapshot.exists && event.snapshot.value != null) {
        final data = event.snapshot.value as Map<dynamic, dynamic>;
        return data.entries.map((entry) {
          return UserModel.fromMap(
            entry.value as Map<dynamic, dynamic>,
            entry.key as String,
          );
        }).toList();
      }
      return [];
    });
  }

  /// Récupérer tous les admins
  Future<List<UserModel>> getAllAdmins() async {
    try {
      final snapshot = await _usersRef
          .orderByChild('role')
          .equalTo(UserRole.admin)
          .get();
      if (snapshot.exists && snapshot.value != null) {
        final data = snapshot.value as Map<dynamic, dynamic>;
        return data.entries.map((entry) {
          return UserModel.fromMap(
            entry.value as Map<dynamic, dynamic>,
            entry.key as String,
          );
        }).toList();
      }
      return [];
    } catch (e) {
      throw 'Erreur lors de la récupération des admins: $e';
    }
  }
}
