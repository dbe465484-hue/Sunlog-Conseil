import 'dart:convert';
import 'dart:typed_data';
import 'package:firebase_database/firebase_database.dart';
import '../constants/firebase_constants.dart';
import '../models/declaration_model.dart';
import 'notification_service.dart';
import 'firebase_database_service.dart';

/// Service de gestion des déclarations fiscales/sociales
class DeclarationService {
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  /// Créer une nouvelle déclaration
  Future<String> createDeclaration({
    required String userId,
    required String userName,
    required String companyName,
    required DeclarationType type,
    required String period,
    required DateTime dueDate,
    double? amount,
    String? notes,
    String? fileName,
    Uint8List? fileBytes,
  }) async {
    print('📝 [DeclarationService] createDeclaration()');
    print('   ├─ userId: $userId');
    print('   ├─ userName: $userName');
    print('   ├─ type: ${type.label}');
    print('   ├─ period: $period');
    print('   └─ dueDate: $dueDate');
    
    final ref = _database.child(FirebaseConstants.declarationsPath).push();
    print('   ├─ ID généré: ${ref.key}');
    
    String? fileType;
    int? fileSize;
    bool hasFile = false;
    
    if (fileName != null && fileBytes != null) {
      // Limiter la taille (max 15MB)
      if (fileBytes.length > 15 * 1024 * 1024) {
        throw Exception('Le fichier est trop volumineux (max 15MB)');
      }
      fileType = fileName.split('.').last.toLowerCase();
      fileSize = fileBytes.length;
      hasFile = true;
    }
    
    final declaration = DeclarationModel(
      id: ref.key!,
      userId: userId,
      userName: userName,
      companyName: companyName,
      type: type,
      period: period,
      dueDate: dueDate,
      status: DeclarationStatus.pending,
      amount: amount,
      notes: notes,
      createdAt: DateTime.now(),
      fileName: fileName,
      fileType: fileType,
      fileSize: fileSize,
      hasFile: hasFile,
    );

    final data = declaration.toMap();
    print('   ├─ Data à sauvegarder: ${data.keys.toList()}');
    
    // Ajouter les données du fichier en base64 si présent
    if (hasFile && fileBytes != null) {
      data['fileData'] = base64Encode(fileBytes);
    }

    await ref.set(data);
    print('✅ [DeclarationService] Déclaration sauvegardée avec succès: ${ref.key}');

    // Notifier le client de la nouvelle déclaration (in-app + email)
    try {
      print('📨 [DeclarationService] Notification envoi déclaration vers client...');
      print('   ├─ client: $userName ($companyName)');
      print('   ├─ type: ${type.label}');
      print('   └─ period: $period');
      
      final client = await FirebaseDatabaseService().getUserById(userId);
      if (client != null) {
        await NotificationService().onDeclarationCreated(
          client: client,
          declarationType: type.label,
          period: period,
        );
        print('✅ [DeclarationService] Notification déclaration envoyée au client');
      } else {
        print('⚠️ [DeclarationService] Client non trouvé pour la notification');
      }
    } catch (e) {
      print('❌ [DeclarationService] Erreur notification: $e');
      // Ne pas bloquer la création si la notification échoue
    }

    return ref.key!;
  }

  /// Récupérer les données d'un fichier (base64)
  Future<Uint8List?> getFileData(String declarationId) async {
    final snapshot = await _database
        .child(FirebaseConstants.declarationsPath)
        .child(declarationId)
        .child('fileData')
        .get();

    if (!snapshot.exists) return null;
    
    final base64Data = snapshot.value as String;
    return base64Decode(base64Data);
  }

  /// Ajouter ou mettre à jour un fichier sur une déclaration existante
  Future<void> updateDeclarationFile({
    required String declarationId,
    required String fileName,
    required Uint8List fileBytes,
  }) async {
    // Limiter la taille (max 15MB)
    if (fileBytes.length > 15 * 1024 * 1024) {
      throw Exception('Le fichier est trop volumineux (max 15MB)');
    }
    
    final fileType = fileName.split('.').last.toLowerCase();
    final base64Data = base64Encode(fileBytes);
    
    await _database
        .child(FirebaseConstants.declarationsPath)
        .child(declarationId)
        .update({
          'fileName': fileName,
          'fileType': fileType,
          'fileSize': fileBytes.length,
          'hasFile': true,
          'fileData': base64Data,
        });
  }

  /// Supprimer le fichier d'une déclaration
  Future<void> removeDeclarationFile(String declarationId) async {
    await _database
        .child(FirebaseConstants.declarationsPath)
        .child(declarationId)
        .update({
          'fileName': null,
          'fileType': null,
          'fileSize': null,
          'hasFile': false,
          'fileData': null,
        });
  }

  /// Récupérer les déclarations d'un utilisateur
  Future<List<DeclarationModel>> getUserDeclarations(String userId) async {
    print('📋 [DeclarationService] getUserDeclarations() - userId: $userId');
    
    final snapshot = await _database
        .child(FirebaseConstants.declarationsPath)
        .orderByChild('userId')
        .equalTo(userId)
        .get();

    print('   ├─ snapshot.exists: ${snapshot.exists}');
    
    if (!snapshot.exists) {
      print('   └─ Aucune déclaration trouvée');
      return [];
    }

    final List<DeclarationModel> declarations = [];
    final data = snapshot.value as Map<dynamic, dynamic>;
    
    print('   ├─ Nombre de déclarations trouvées: ${data.length}');
    
    data.forEach((key, value) {
      print('   ├─ Déclaration: $key');
      declarations.add(DeclarationModel.fromMap(value, key));
    });

    // Tri par date d'échéance
    declarations.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    print('   └─ Total retourné: ${declarations.length}');
    return declarations;
  }

  /// Récupérer toutes les déclarations (Admin)
  Future<List<DeclarationModel>> getAllDeclarations() async {
    print('📋 [DeclarationService] getAllDeclarations()');
    
    final snapshot = await _database
        .child(FirebaseConstants.declarationsPath)
        .get();

    print('   ├─ snapshot.exists: ${snapshot.exists}');
    print('   ├─ snapshot.value type: ${snapshot.value?.runtimeType}');
    
    if (!snapshot.exists) {
      print('   └─ Aucune déclaration trouvée');
      return [];
    }

    final List<DeclarationModel> declarations = [];
    final data = snapshot.value as Map<dynamic, dynamic>;
    
    print('   ├─ Nombre de déclarations: ${data.length}');
    
    data.forEach((key, value) {
      try {
        print('   ├─ Parsing déclaration: $key');
        declarations.add(DeclarationModel.fromMap(value, key));
      } catch (e) {
        print('   ├─ ❌ Erreur parsing $key: $e');
      }
    });

    // Tri par date d'échéance
    declarations.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    print('   └─ Total retourné: ${declarations.length}');
    return declarations;
  }

  /// Récupérer les déclarations par statut
  Future<List<DeclarationModel>> getDeclarationsByStatus(DeclarationStatus status) async {
    final snapshot = await _database
        .child(FirebaseConstants.declarationsPath)
        .orderByChild('status')
        .equalTo(status.value)
        .get();

    if (!snapshot.exists) return [];

    final List<DeclarationModel> declarations = [];
    final data = snapshot.value as Map<dynamic, dynamic>;
    
    data.forEach((key, value) {
      declarations.add(DeclarationModel.fromMap(value, key));
    });

    declarations.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return declarations;
  }

  /// Récupérer les déclarations en retard
  Future<List<DeclarationModel>> getOverdueDeclarations() async {
    final allDeclarations = await getAllDeclarations();
    return allDeclarations.where((d) => d.isOverdue).toList();
  }

  /// Récupérer les déclarations à venir (7 prochains jours)
  Future<List<DeclarationModel>> getUpcomingDeclarations() async {
    final allDeclarations = await getAllDeclarations();
    final now = DateTime.now();
    final weekFromNow = now.add(const Duration(days: 7));
    
    return allDeclarations.where((d) => 
      d.dueDate.isAfter(now) && 
      d.dueDate.isBefore(weekFromNow) &&
      d.status != DeclarationStatus.completed &&
      d.status != DeclarationStatus.submitted
    ).toList();
  }

  /// Mettre à jour le statut d'une déclaration
  Future<void> updateDeclarationStatus({
    required String declarationId,
    required DeclarationStatus status,
    String? adminComment,
    String? processedBy,
    double? amount,
    String? reference,
  }) async {
    final updates = <String, dynamic>{
      'status': status.value,
    };

    if (adminComment != null) {
      updates['adminComment'] = adminComment;
    }

    if (status == DeclarationStatus.submitted) {
      updates['submittedAt'] = DateTime.now().millisecondsSinceEpoch;
    }

    if (status == DeclarationStatus.completed) {
      updates['processedAt'] = DateTime.now().millisecondsSinceEpoch;
      if (processedBy != null) {
        updates['processedBy'] = processedBy;
      }
    }

    if (amount != null) {
      updates['amount'] = amount;
    }

    if (reference != null) {
      updates['reference'] = reference;
    }

    await _database
        .child(FirebaseConstants.declarationsPath)
        .child(declarationId)
        .update(updates);

    // Notifier le client si la déclaration est validée (completed)
    if (status == DeclarationStatus.completed) {
      try {
        // Récupérer les infos de la déclaration
        final snapshot = await _database
            .child(FirebaseConstants.declarationsPath)
            .child(declarationId)
            .get();
        
        if (snapshot.exists && snapshot.value != null) {
          final data = snapshot.value as Map<dynamic, dynamic>;
          final userId = data['userId'] as String?;
          final typeStr = data['type'] as String?;
          final period = data['period'] as String?;
          
          if (userId != null && typeStr != null && period != null) {
            final client = await FirebaseDatabaseService().getUserById(userId);
            final declarationType = DeclarationType.fromString(typeStr);
            
            if (client != null) {
              await NotificationService().onDeclarationValidated(
                client: client,
                declarationType: declarationType.label,
                period: period,
              );
            }
          }
        }
      } catch (_) {
        // Ne pas bloquer la mise à jour si la notification échoue
      }
    }
  }

  /// Mettre à jour une déclaration
  Future<void> updateDeclaration({
    required String declarationId,
    DeclarationType? type,
    String? period,
    DateTime? dueDate,
    double? amount,
    String? notes,
  }) async {
    final updates = <String, dynamic>{};

    if (type != null) updates['type'] = type.value;
    if (period != null) updates['period'] = period;
    if (dueDate != null) updates['dueDate'] = dueDate.millisecondsSinceEpoch;
    if (amount != null) updates['amount'] = amount;
    if (notes != null) updates['notes'] = notes;

    if (updates.isNotEmpty) {
      await _database
          .child(FirebaseConstants.declarationsPath)
          .child(declarationId)
          .update(updates);
    }
  }

  /// Supprimer une déclaration
  Future<void> deleteDeclaration(String declarationId) async {
    await _database
        .child(FirebaseConstants.declarationsPath)
        .child(declarationId)
        .remove();
  }

  /// Récupérer une déclaration par ID
  Future<DeclarationModel?> getDeclarationById(String declarationId) async {
    final snapshot = await _database
        .child(FirebaseConstants.declarationsPath)
        .child(declarationId)
        .get();

    if (!snapshot.exists) return null;

    return DeclarationModel.fromMap(
      snapshot.value as Map<dynamic, dynamic>,
      declarationId,
    );
  }

  /// Créer des déclarations de test pour un utilisateur
  Future<void> createSampleDeclarations(String userId, String userName, String companyName) async {
    // TVA mensuelle
    await createDeclaration(
      userId: userId,
      userName: userName,
      companyName: companyName,
      type: DeclarationType.tva,
      period: 'Janvier 2026',
      dueDate: DateTime(2026, 2, 15),
      amount: 1250.00,
      notes: 'TVA sur CA de janvier',
    );

    // URSSAF trimestrielle
    await createDeclaration(
      userId: userId,
      userName: userName,
      companyName: companyName,
      type: DeclarationType.urssaf,
      period: 'T4 2025',
      dueDate: DateTime(2026, 1, 31),
      amount: 3500.00,
    );

    // IS acompte
    await createDeclaration(
      userId: userId,
      userName: userName,
      companyName: companyName,
      type: DeclarationType.impotSociete,
      period: '2025 - Acompte 1',
      dueDate: DateTime(2026, 3, 15),
    );
  }
}
