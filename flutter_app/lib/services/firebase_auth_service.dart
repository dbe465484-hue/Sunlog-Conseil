import 'package:firebase_auth/firebase_auth.dart';

/// Service d'authentification Firebase
class FirebaseAuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Utilisateur courant
  User? get currentUser => _auth.currentUser;

  /// Stream de l'état d'authentification
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Connexion avec email et mot de passe
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return credential;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  /// Créer un utilisateur avec email et mot de passe
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return credential;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }
  
  /// Créer un utilisateur sans changer la session courante (pour admin)
  /// Retourne l'UID du nouvel utilisateur
  Future<String> createUserForAdmin({
    required String email,
    required String password,
    required String adminEmail,
    required String adminPassword,
  }) async {
    String? newUserUid;
    
    try {
      print('🔐 Création utilisateur Firebase Auth: $email');
      
      // Créer le nouvel utilisateur (cela va changer la session)
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      
      print('✅ Utilisateur créé dans Firebase Auth: ${credential.user?.uid}');
      newUserUid = credential.user!.uid;
      
    } catch (e) {
      print('❌ Erreur création utilisateur: $e');
      // Même si la création échoue, on doit reconnecter l'admin
    }
    
    // TOUJOURS reconnecter l'admin, même si la création a échoué
    try {
      print('🔐 Reconnexion admin: $adminEmail');
      await _auth.signInWithEmailAndPassword(
        email: adminEmail,
        password: adminPassword,
      );
      print('✅ Admin reconnecté');
    } catch (e) {
      print('❌ Erreur reconnexion admin: $e');
      // Si la reconnexion échoue aussi, on a un vrai problème réseau
    }
    
    // Si l'utilisateur n'a pas été créé, on lance l'erreur
    if (newUserUid == null) {
      throw Exception('Erreur réseau: impossible de créer l\'utilisateur. Vérifiez votre connexion internet.');
    }
    
    return newUserUid;
  }

  /// Déconnexion
  Future<void> signOut() async {
    await _auth.signOut();
  }

  /// Envoyer email de réinitialisation du mot de passe
  Future<void> sendPasswordResetEmail({required String email}) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  /// Changer le mot de passe
  Future<void> updatePassword({required String newPassword}) async {
    try {
      await currentUser?.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  /// Supprimer le compte utilisateur (admin seulement via Firebase Admin SDK)
  Future<void> deleteUser(String uid) async {
    // Note: La suppression d'un utilisateur par un admin nécessite Firebase Admin SDK
    // ou Cloud Functions. Cette méthode est pour l'utilisateur qui supprime son propre compte.
    try {
      await currentUser?.delete();
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  /// Gérer les exceptions Firebase Auth
  String _handleAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'Aucun utilisateur trouvé avec cet email.';
      case 'wrong-password':
        return 'Mot de passe incorrect.';
      case 'invalid-email':
        return 'Adresse email invalide.';
      case 'user-disabled':
        return 'Ce compte a été désactivé.';
      case 'email-already-in-use':
        return 'Un compte existe déjà avec cet email.';
      case 'operation-not-allowed':
        return 'Opération non autorisée.';
      case 'weak-password':
        return 'Le mot de passe est trop faible.';
      case 'too-many-requests':
        return 'Trop de tentatives. Veuillez réessayer plus tard.';
      case 'invalid-credential':
        return 'Email ou mot de passe incorrect.';
      default:
        return e.message ?? 'Une erreur est survenue. Veuillez réessayer.';
    }
  }
}
