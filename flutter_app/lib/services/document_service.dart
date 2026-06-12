import 'dart:convert';
import 'dart:typed_data';
import 'package:firebase_database/firebase_database.dart';
import '../models/document_model.dart';
import '../constants/firebase_constants.dart';
import 'notification_service.dart';
import 'firebase_database_service.dart';

/// Service de gestion des documents avec Firebase Realtime Database
/// Les petits fichiers sont stockés en base64 directement dans la DB
class DocumentService {
  static final DocumentService _instance = DocumentService._internal();
  factory DocumentService() => _instance;
  DocumentService._internal();

  late final DatabaseReference _dbRef;
  bool _initialized = false;

  /// Initialiser le service
  void _ensureInitialized() {
    if (!_initialized) {
      final db = FirebaseDatabase.instance;
      db.databaseURL = FirebaseConstants.databaseUrl;
      _dbRef = db.ref().child(FirebaseConstants.documentsPath);
      _initialized = true;
    }
  }

  /// Upload un document (stocké en base64 dans Realtime Database)
  Future<DocumentModel> uploadDocument({
    required String userId,
    required String userName,
    required String companyName,
    required String originalFileName,
    required Uint8List fileBytes,
    required DocumentCategory category,
    String? description,
  }) async {
    _ensureInitialized();

    try {
      // Limiter la taille (max 15MB pour base64 dans Realtime DB)
      if (fileBytes.length > 15 * 1024 * 1024) {
        throw Exception('Le fichier est trop volumineux (max 15MB)');
      }

      // Convertir en base64
      final base64Data = base64Encode(fileBytes);
      
      // Générer un nom de fichier unique
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final extension = originalFileName.split('.').last.toLowerCase();
      final fileName = '${userId}_$timestamp.$extension';

      // Créer l'entrée dans la base de données
      final docRef = _dbRef.push();
      final document = DocumentModel(
        id: docRef.key!,
        userId: userId,
        userName: userName,
        companyName: companyName,
        fileName: fileName,
        originalName: originalFileName,
        fileUrl: '', // Pas d'URL externe, fichier en base64
        fileType: extension,
        fileSize: fileBytes.length,
        category: category,
        status: DocumentStatus.pending,
        description: description,
        uploadedAt: DateTime.now(),
      );

      // Sauvegarder le document avec les données base64
      final docData = document.toMap();
      docData['fileData'] = base64Data; // Ajouter les données du fichier
      
      await docRef.set(docData);

      // Notifier tous les admins du nouveau document
      try {
        print('📨 [DocumentService] Notification envoi document client vers admins...');
        print('   ├─ client: $companyName');
        print('   └─ document: $originalFileName');
        
        final admins = await FirebaseDatabaseService().getAllAdmins();
        if (admins.isNotEmpty) {
          print('   ├─ ${admins.length} admin(s) à notifier');
          await NotificationService().onDocumentReceived(
            adminIds: admins.map((a) => a.uid).toList(),
            clientName: companyName,
            documentName: originalFileName,
          );
          print('✅ [DocumentService] Notifications envoyées aux admins');
        } else {
          print('⚠️ [DocumentService] Aucun admin trouvé pour la notification');
        }
      } catch (e) {
        print('❌ [DocumentService] Erreur notification: $e');
        // Ne pas bloquer l'upload si la notification échoue
      }

      return document;
    } catch (e) {
      throw Exception('Erreur lors de l\'upload: $e');
    }
  }

  /// Récupérer les données d'un fichier (base64)
  Future<Uint8List?> getFileData(String documentId) async {
    _ensureInitialized();

    try {
      final snapshot = await _dbRef.child(documentId).child('fileData').get();
      if (!snapshot.exists) return null;
      
      final base64Data = snapshot.value as String;
      return base64Decode(base64Data);
    } catch (e) {
      return null;
    }
  }

  /// Récupérer les documents d'un utilisateur
  Future<List<DocumentModel>> getUserDocuments(String userId) async {
    _ensureInitialized();

    try {
      final snapshot = await _dbRef
          .orderByChild('userId')
          .equalTo(userId)
          .get();

      if (!snapshot.exists) return [];

      final List<DocumentModel> documents = [];
      final data = snapshot.value as Map<dynamic, dynamic>;
      
      data.forEach((key, value) {
        documents.add(DocumentModel.fromMap(value as Map<dynamic, dynamic>, key));
      });

      // Trier par date (plus récent en premier)
      documents.sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));

      return documents;
    } catch (e) {
      throw Exception('Erreur lors de la récupération: $e');
    }
  }

  /// Récupérer tous les documents (Admin)
  Future<List<DocumentModel>> getAllDocuments() async {
    _ensureInitialized();

    try {
      final snapshot = await _dbRef.get();

      if (!snapshot.exists) return [];

      final List<DocumentModel> documents = [];
      final data = snapshot.value as Map<dynamic, dynamic>;
      
      data.forEach((key, value) {
        documents.add(DocumentModel.fromMap(value as Map<dynamic, dynamic>, key));
      });

      // Trier par date (plus récent en premier)
      documents.sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));

      return documents;
    } catch (e) {
      throw Exception('Erreur lors de la récupération: $e');
    }
  }

  /// Récupérer les documents par statut (Admin)
  Future<List<DocumentModel>> getDocumentsByStatus(DocumentStatus status) async {
    _ensureInitialized();

    try {
      final snapshot = await _dbRef
          .orderByChild('status')
          .equalTo(status.value)
          .get();

      if (!snapshot.exists) return [];

      final List<DocumentModel> documents = [];
      final data = snapshot.value as Map<dynamic, dynamic>;
      
      data.forEach((key, value) {
        documents.add(DocumentModel.fromMap(value as Map<dynamic, dynamic>, key));
      });

      documents.sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));

      return documents;
    } catch (e) {
      throw Exception('Erreur lors de la récupération: $e');
    }
  }

  /// Mettre à jour le statut d'un document (Admin)
  Future<void> updateDocumentStatus({
    required String documentId,
    required DocumentStatus status,
    String? adminComment,
    String? processedBy,
  }) async {
    _ensureInitialized();

    try {
      final updates = <String, dynamic>{
        'status': status.value,
        'processedAt': DateTime.now().millisecondsSinceEpoch,
      };

      if (adminComment != null) {
        updates['adminComment'] = adminComment;
      }
      if (processedBy != null) {
        updates['processedBy'] = processedBy;
      }

      await _dbRef.child(documentId).update(updates);

      // Notifier le client quand le document est traité (validé ou rejeté)
      if (status == DocumentStatus.validated || status == DocumentStatus.rejected) {
        try {
          print('📨 [DocumentService] Notification validation/rejet document...');
          print('   ├─ documentId: $documentId');
          print('   └─ status: ${status.value}');
          
          // Récupérer les infos du document
          final snapshot = await _dbRef.child(documentId).get();
          
          if (snapshot.exists && snapshot.value != null) {
            final data = snapshot.value as Map<dynamic, dynamic>;
            final userId = data['userId'] as String?;
            final originalName = data['originalName'] as String?;
            
            if (userId != null && originalName != null) {
              print('   ├─ userId: $userId');
              print('   └─ documentName: $originalName');
              
              final client = await FirebaseDatabaseService().getUserById(userId);
              
              if (client != null) {
                await NotificationService().onDocumentProcessed(
                  client: client,
                  documentName: originalName,
                  status: status == DocumentStatus.validated ? 'Validé' : 'Rejeté',
                );
                print('✅ [DocumentService] Notification traitement envoyée au client');
              } else {
                print('⚠️ [DocumentService] Client non trouvé pour la notification');
              }
            }
          }
        } catch (e) {
          print('❌ [DocumentService] Erreur notification traitement: $e');
          // Ne pas bloquer la mise à jour si la notification échoue
        }
      }
    } catch (e) {
      throw Exception('Erreur lors de la mise à jour: $e');
    }
  }

  /// Supprimer un document
  Future<void> deleteDocument(String documentId) async {
    _ensureInitialized();

    try {
      await _dbRef.child(documentId).remove();
    } catch (e) {
      throw Exception('Erreur lors de la suppression: $e');
    }
  }

  /// Mettre à jour un document (catégorie, description)
  Future<void> updateDocument({
    required String documentId,
    DocumentCategory? category,
    String? description,
  }) async {
    _ensureInitialized();

    try {
      final updates = <String, dynamic>{};
      
      if (category != null) {
        updates['category'] = category.value;
      }
      if (description != null) {
        updates['description'] = description;
      }

      if (updates.isNotEmpty) {
        await _dbRef.child(documentId).update(updates);
      }
    } catch (e) {
      throw Exception('Erreur lors de la mise à jour: $e');
    }
  }

  /// Compter les documents par statut pour un utilisateur
  Future<Map<DocumentStatus, int>> getUserDocumentCounts(String userId) async {
    final documents = await getUserDocuments(userId);
    final counts = <DocumentStatus, int>{};
    
    for (final status in DocumentStatus.values) {
      counts[status] = documents.where((d) => d.status == status).length;
    }
    
    return counts;
  }

  /// Compter tous les documents par statut (Admin)
  Future<Map<DocumentStatus, int>> getAllDocumentCounts() async {
    final documents = await getAllDocuments();
    final counts = <DocumentStatus, int>{};
    
    for (final status in DocumentStatus.values) {
      counts[status] = documents.where((d) => d.status == status).length;
    }
    
    return counts;
  }

  /// Récupérer un document par ID
  Future<DocumentModel?> getDocumentById(String documentId) async {
    _ensureInitialized();

    try {
      final snapshot = await _dbRef.child(documentId).get();
      if (!snapshot.exists) return null;
      
      return DocumentModel.fromMap(
        snapshot.value as Map<dynamic, dynamic>, 
        documentId,
      );
    } catch (e) {
      return null;
    }
  }
}
