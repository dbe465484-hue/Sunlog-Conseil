import 'package:firebase_database/firebase_database.dart';
import '../constants/firebase_constants.dart';
import '../models/sent_document_model.dart';
import 'notification_service.dart';
import 'firebase_database_service.dart';

/// Service de gestion des documents envoyés par l'admin aux clients
class SentDocumentService {
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  /// Créer un nouveau document envoyé
  Future<String> createSentDocument({
    required String userId,
    required String userName,
    required String companyName,
    required String title,
    required String description,
    required String fileName,
    required String fileType,
    required int fileSize,
    required String fileData,
    required SentDocumentCategory category,
    required String sentBy,
  }) async {
    final ref = _database.child(FirebaseConstants.sentDocumentsPath).push();
    
    final document = SentDocumentModel(
      id: ref.key!,
      userId: userId,
      userName: userName,
      companyName: companyName,
      title: title,
      description: description,
      fileName: fileName,
      fileType: fileType,
      fileSize: fileSize,
      fileData: fileData,
      category: category,
      sentAt: DateTime.now(),
      sentBy: sentBy,
      isRead: false,
    );

    await ref.set(document.toMap());

    // Notifier le client du nouveau document (in-app + email)
    try {
      print('📨 [SentDocumentService] Notification envoi document admin vers client...');
      print('   ├─ client: $userName ($companyName)');
      print('   └─ document: $title');
      
      final client = await FirebaseDatabaseService().getUserById(userId);
      if (client != null) {
        await NotificationService().onDocumentSent(
          client: client,
          documentName: title,
        );
        print('✅ [SentDocumentService] Notification envoyée au client');
      } else {
        print('⚠️ [SentDocumentService] Client non trouvé pour la notification');
      }
    } catch (e) {
      print('❌ [SentDocumentService] Erreur notification: $e');
      // Ne pas bloquer l'envoi si la notification échoue
    }

    return ref.key!;
  }

  /// Récupérer les documents envoyés à un utilisateur
  Future<List<SentDocumentModel>> getUserSentDocuments(String userId) async {
    final snapshot = await _database
        .child(FirebaseConstants.sentDocumentsPath)
        .orderByChild('userId')
        .equalTo(userId)
        .get();

    if (!snapshot.exists) return [];

    final List<SentDocumentModel> documents = [];
    final data = snapshot.value as Map<dynamic, dynamic>;
    
    data.forEach((key, value) {
      documents.add(SentDocumentModel.fromMap(value, key));
    });

    // Tri par date d'envoi (plus récent en premier)
    documents.sort((a, b) => b.sentAt.compareTo(a.sentAt));
    return documents;
  }

  /// Récupérer tous les documents envoyés (Admin)
  Future<List<SentDocumentModel>> getAllSentDocuments() async {
    final snapshot = await _database
        .child(FirebaseConstants.sentDocumentsPath)
        .get();

    if (!snapshot.exists) return [];

    final List<SentDocumentModel> documents = [];
    final data = snapshot.value as Map<dynamic, dynamic>;
    
    data.forEach((key, value) {
      documents.add(SentDocumentModel.fromMap(value, key));
    });

    // Tri par date d'envoi (plus récent en premier)
    documents.sort((a, b) => b.sentAt.compareTo(a.sentAt));
    return documents;
  }

  /// Marquer un document comme lu
  Future<void> markAsRead(String documentId) async {
    await _database
        .child(FirebaseConstants.sentDocumentsPath)
        .child(documentId)
        .update({
          'isRead': true,
          'readAt': DateTime.now().millisecondsSinceEpoch,
        });
  }

  /// Mettre à jour un document
  Future<void> updateSentDocument({
    required String documentId,
    String? title,
    String? description,
    SentDocumentCategory? category,
  }) async {
    final updates = <String, dynamic>{};

    if (title != null) updates['title'] = title;
    if (description != null) updates['description'] = description;
    if (category != null) updates['category'] = category.value;

    if (updates.isNotEmpty) {
      await _database
          .child(FirebaseConstants.sentDocumentsPath)
          .child(documentId)
          .update(updates);
    }
  }

  /// Supprimer un document envoyé
  Future<void> deleteSentDocument(String documentId) async {
    await _database
        .child(FirebaseConstants.sentDocumentsPath)
        .child(documentId)
        .remove();
  }

  /// Récupérer les données du fichier
  Future<String?> getFileData(String documentId) async {
    final snapshot = await _database
        .child(FirebaseConstants.sentDocumentsPath)
        .child(documentId)
        .child('fileData')
        .get();

    if (!snapshot.exists) return null;
    return snapshot.value as String?;
  }

  /// Compter les documents non lus pour un utilisateur
  Future<int> getUnreadCount(String userId) async {
    final documents = await getUserSentDocuments(userId);
    return documents.where((d) => !d.isRead).length;
  }
}
