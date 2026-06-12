import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import '../models/notification_model.dart';
import '../models/user_model.dart';
import '../constants/firebase_constants.dart';

// Imports conditionnels pour SMTP (mobile/desktop seulement)
import 'package:mailer/mailer.dart' if (dart.library.html) 'notification_service_stub.dart';
import 'package:mailer/smtp_server.dart' if (dart.library.html) 'notification_service_stub.dart';

/// Service de notifications pour Sunlog Conseil
/// Gère les notifications in-app et par email
class NotificationService {
  // Singleton
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  // Configuration SMTP Gmail
  static const String _smtpUsername = 'rimbelabadia1234@gmail.com';
  static const String _smtpPassword = 'gvbcjcrenidpueqo';
  static const String _fromName = 'Sunlog Conseil';

  // Référence Firebase
  DatabaseReference get _notificationsRef => 
      FirebaseDatabase.instance.ref().child('notifications');

  // ==================== NOTIFICATIONS IN-APP ====================

  /// Créer une notification
  Future<NotificationModel> createNotification({
    required String userId,
    required String title,
    required String message,
    required String type,
    Map<String, dynamic>? data,
  }) async {
    try {
      print('📬 [NotificationService] Création notification in-app...');
      print('   ├─ userId: $userId');
      print('   ├─ title: $title');
      print('   ├─ type: $type');
      print('   └─ message: $message');
      
      final ref = _notificationsRef.child(userId).push();
      final notification = NotificationModel(
        id: ref.key!,
        userId: userId,
        title: title,
        message: message,
        type: type,
        createdAt: DateTime.now(),
        data: data,
      );

      await ref.set(notification.toMap());
      print('✅ [NotificationService] Notification in-app créée avec succès (id: ${notification.id})');
      return notification;
    } catch (e) {
      print('❌ [NotificationService] Erreur création notification: $e');
      throw 'Erreur lors de la création de la notification: $e';
    }
  }

  /// Récupérer les notifications d'un utilisateur
  Future<List<NotificationModel>> getNotifications(String userId, {int limit = 50}) async {
    try {
      final snapshot = await _notificationsRef
          .child(userId)
          .orderByChild('createdAt')
          .limitToLast(limit)
          .get();

      if (snapshot.exists && snapshot.value != null) {
        final data = snapshot.value as Map<dynamic, dynamic>;
        final notifications = data.entries.map((entry) {
          return NotificationModel.fromMap(
            entry.value as Map<dynamic, dynamic>,
            entry.key as String,
          );
        }).toList();

        // Trier par date décroissante
        notifications.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return notifications;
      }
      return [];
    } catch (e) {
      throw 'Erreur lors de la récupération des notifications: $e';
    }
  }

  /// Écouter les notifications en temps réel
  Stream<List<NotificationModel>> streamNotifications(String userId) {
    return _notificationsRef
        .child(userId)
        .orderByChild('createdAt')
        .limitToLast(50)
        .onValue
        .map((event) {
      if (event.snapshot.exists && event.snapshot.value != null) {
        final data = event.snapshot.value as Map<dynamic, dynamic>;
        final notifications = data.entries.map((entry) {
          return NotificationModel.fromMap(
            entry.value as Map<dynamic, dynamic>,
            entry.key as String,
          );
        }).toList();
        notifications.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return notifications;
      }
      return <NotificationModel>[];
    });
  }

  /// Compter les notifications non lues
  Future<int> getUnreadCount(String userId) async {
    try {
      final snapshot = await _notificationsRef
          .child(userId)
          .orderByChild('isRead')
          .equalTo(false)
          .get();

      if (snapshot.exists && snapshot.value != null) {
        final data = snapshot.value as Map<dynamic, dynamic>;
        return data.length;
      }
      return 0;
    } catch (e) {
      return 0;
    }
  }

  /// Stream du nombre de notifications non lues
  Stream<int> streamUnreadCount(String userId) {
    return _notificationsRef
        .child(userId)
        .onValue
        .map((event) {
      if (event.snapshot.exists && event.snapshot.value != null) {
        final data = event.snapshot.value as Map<dynamic, dynamic>;
        int count = 0;
        data.forEach((key, value) {
          if (value['isRead'] == false) {
            count++;
          }
        });
        return count;
      }
      return 0;
    });
  }

  /// Marquer une notification comme lue
  Future<void> markAsRead(String userId, String notificationId) async {
    try {
      await _notificationsRef
          .child(userId)
          .child(notificationId)
          .update({'isRead': true});
    } catch (e) {
      throw 'Erreur lors du marquage de la notification: $e';
    }
  }

  /// Marquer toutes les notifications comme lues
  Future<void> markAllAsRead(String userId) async {
    try {
      final snapshot = await _notificationsRef.child(userId).get();
      if (snapshot.exists && snapshot.value != null) {
        final data = snapshot.value as Map<dynamic, dynamic>;
        final updates = <String, dynamic>{};
        data.forEach((key, value) {
          if (value['isRead'] == false) {
            updates['$key/isRead'] = true;
          }
        });
        if (updates.isNotEmpty) {
          await _notificationsRef.child(userId).update(updates);
        }
      }
    } catch (e) {
      throw 'Erreur lors du marquage des notifications: $e';
    }
  }

  /// Supprimer une notification
  Future<void> deleteNotification(String userId, String notificationId) async {
    try {
      await _notificationsRef.child(userId).child(notificationId).remove();
    } catch (e) {
      throw 'Erreur lors de la suppression de la notification: $e';
    }
  }

  /// Supprimer toutes les notifications d'un utilisateur
  Future<void> deleteAllNotifications(String userId) async {
    try {
      await _notificationsRef.child(userId).remove();
    } catch (e) {
      throw 'Erreur lors de la suppression des notifications: $e';
    }
  }

  // ==================== NOTIFICATIONS EMAIL (CLIENTS UNIQUEMENT) ====================

  // Configuration du script PHP d'envoi d'email
  // Pour le développement local avec XAMPP: 'http://localhost/sunlog-api/send_mail.php'
  // Pour la production: 'https://sunlog-conseil.fr/api/send_mail.php'
  // Note: Sur Android Emulator, utilisez 'http://10.0.2.2/sunlog-api/send_mail.php' au lieu de localhost
  static const String _emailApiUrl = 'http://localhost/sunlog-api/send_mail.php';  // TODO: Changer pour production
  static const String _emailApiKey = 'C0nse!l2025!';

  /// Envoyer un email via le script PHP (compatible Web et Mobile)
  Future<bool> sendEmail({
    required String to,
    required String subject,
    required String text,
    String? html,
  }) async {
    try {
      print('📧 Tentative envoi email à $to...');
      
      // Toujours utiliser le script PHP via HTTP (fonctionne sur toutes les plateformes)
      return await _sendEmailViaPhpApi(
        to: to,
        subject: subject,
        text: text,
        html: html,
      );
    } catch (e) {
      print('❌ Erreur envoi email: $e');
      return false;
    }
  }

  /// Envoyer via le script PHP (compatible Web, Mobile, Desktop)
  Future<bool> _sendEmailViaPhpApi({
    required String to,
    required String subject,
    required String text,
    String? html,
  }) async {
    try {
      print('📧 [PHP API] Envoi via $_emailApiUrl...');
      
      final response = await http.post(
        Uri.parse(_emailApiUrl),
        body: {
          'api_key': _emailApiKey,
          'to': to,
          'subject': subject,
          'text': text,
          if (html != null) 'html': html,
        },
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        print('✅ [PHP API] Email envoyé avec succès');
        return true;
      } else {
        print('❌ [PHP API] Erreur HTTP ${response.statusCode}: ${response.body}');
        return false;
      }
    } catch (e) {
      print('❌ [PHP API] Exception: $e');
      // Si l'API PHP échoue, essayer SMTP directement sur mobile/desktop
      if (!kIsWeb) {
        print('📧 [Fallback] Tentative SMTP direct...');
        return await _sendEmailViaSMTP(to: to, subject: subject, text: text, html: html);
      }
      return false;
    }
  }

  /// Envoyer via SMTP (fallback pour Mobile/Desktop uniquement)
  Future<bool> _sendEmailViaSMTP({
    required String to,
    required String subject,
    required String text,
    String? html,
  }) async {
    try {
      print('📧 [SMTP] Envoi via Gmail SMTP...');
      
      // Configuration du serveur SMTP Gmail
      final smtpServer = gmail(_smtpUsername, _smtpPassword);

      // Créer le message
      final message = Message()
        ..from = Address(_smtpUsername, _fromName)
        ..recipients.add(to)
        ..subject = subject
        ..text = text
        ..html = html;

      // Envoyer l'email
      final sendReport = await send(message, smtpServer);
      print('✅ [SMTP] Email envoyé avec succès: ${sendReport.toString()}');
      return true;
    } on MailerException catch (e) {
      print('❌ [SMTP] Erreur: ${e.message}');
      for (var p in e.problems) {
        print('Problème: ${p.code}: ${p.msg}');
      }
      return false;
    } catch (e) {
      print('❌ [SMTP] Exception: $e');
      return false;
    }
  }

  /// Template email HTML
  String _buildEmailHtml({
    required String title,
    required String message,
    String? actionUrl,
    String? actionText,
  }) {
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
</head>
<body style="margin: 0; padding: 0; font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background-color: #f5f5f5;">
  <div style="max-width: 600px; margin: 0 auto; padding: 20px;">
    <div style="background: linear-gradient(135deg, #0447C7 0%, #0336A8 100%); padding: 30px; text-align: center; border-radius: 12px 12px 0 0;">
      <h1 style="color: white; margin: 0; font-size: 24px;">Sunlog Conseil</h1>
      <p style="color: rgba(255,255,255,0.8); margin: 5px 0 0 0; font-size: 14px;">Votre espace comptable</p>
    </div>
    
    <div style="background: white; padding: 30px; border-radius: 0 0 12px 12px; box-shadow: 0 2px 10px rgba(0,0,0,0.1);">
      <h2 style="color: #333; margin: 0 0 15px 0; font-size: 20px;">$title</h2>
      <p style="color: #666; line-height: 1.6; margin: 0 0 20px 0;">$message</p>
      
      ${actionUrl != null && actionText != null ? '''
      <div style="text-align: center; margin: 25px 0;">
        <a href="$actionUrl" style="display: inline-block; background: #0447C7; color: white; padding: 12px 30px; text-decoration: none; border-radius: 6px; font-weight: 600;">$actionText</a>
      </div>
      ''' : ''}
      
      <hr style="border: none; border-top: 1px solid #eee; margin: 25px 0;">
      
      <p style="color: #999; font-size: 12px; margin: 0;">
        Cet email a été envoyé automatiquement par Sunlog Conseil.<br>
        Si vous avez des questions, contactez-nous à contact@sunlog-conseil.fr
      </p>
    </div>
    
    <div style="text-align: center; padding: 20px; color: #999; font-size: 11px;">
      © ${DateTime.now().year} Sunlog Conseil. Tous droits réservés.
    </div>
  </div>
</body>
</html>
''';
  }

  // ==================== MÉTHODES MÉTIER ====================

  /// Notifier un client (app + email)
  Future<void> notifyClient({
    required UserModel client,
    required String title,
    required String message,
    required String type,
    Map<String, dynamic>? data,
    bool sendEmail = true,
  }) async {
    // Notification in-app
    final notification = await createNotification(
      userId: client.uid,
      title: title,
      message: message,
      type: type,
      data: data,
    );

    // Email (uniquement pour les clients)
    if (sendEmail && client.preferences.emailNotifications) {
      final emailSent = await this.sendEmail(
        to: client.email,
        subject: '[$title] - Sunlog Conseil',
        text: message,
        html: _buildEmailHtml(
          title: title,
          message: message,
        ),
      );

      // Mettre à jour le statut d'envoi email
      if (emailSent) {
        await _notificationsRef
            .child(client.uid)
            .child(notification.id)
            .update({'emailSent': true});
      }
    }
  }

  /// Notifier un admin (app uniquement, pas d'email)
  Future<void> notifyAdmin({
    required String adminId,
    required String title,
    required String message,
    required String type,
    Map<String, dynamic>? data,
  }) async {
    await createNotification(
      userId: adminId,
      title: title,
      message: message,
      type: type,
      data: data,
    );
    // Pas d'email pour les admins
  }

  /// Notifier tous les admins
  Future<void> notifyAllAdmins({
    required List<String> adminIds,
    required String title,
    required String message,
    required String type,
    Map<String, dynamic>? data,
  }) async {
    for (final adminId in adminIds) {
      await notifyAdmin(
        adminId: adminId,
        title: title,
        message: message,
        type: type,
        data: data,
      );
    }
  }

  // ==================== NOTIFICATIONS PRÉDÉFINIES ====================

  /// Document reçu d'un client -> notifier admin
  Future<void> onDocumentReceived({
    required List<String> adminIds,
    required String clientName,
    required String documentName,
  }) async {
    print('📨 [NotificationService] onDocumentReceived()');
    print('   ├─ clientName: $clientName');
    print('   ├─ documentName: $documentName');
    print('   └─ admins à notifier: ${adminIds.length}');
    
    await notifyAllAdmins(
      adminIds: adminIds,
      title: 'Nouveau document reçu',
      message: '$clientName a déposé le document "$documentName".',
      type: NotificationType.documentReceived,
      data: {'clientName': clientName, 'documentName': documentName},
    );
    
    print('✅ [NotificationService] onDocumentReceived() terminé');
  }

  /// Document envoyé au client -> notifier client
  Future<void> onDocumentSent({
    required UserModel client,
    required String documentName,
  }) async {
    print('📨 [NotificationService] onDocumentSent()');
    print('   ├─ client: ${client.fullName} (${client.email})');
    print('   └─ documentName: $documentName');
    
    final title = 'Nouveau document disponible';
    final message = 'Un nouveau document "$documentName" a été ajouté à votre espace.';
    
    // Notification in-app
    await createNotification(
      userId: client.uid,
      title: title,
      message: message,
      type: NotificationType.documentSent,
      data: {'documentName': documentName},
    );

    // Email personnalisé
    if (client.preferences.emailNotifications) {
      print('📧 [NotificationService] Envoi email activé pour ce client...');
      await sendEmail(
        to: client.email,
        subject: '📄 Nouveau document - Sunlog Conseil',
        text: message,
        html: _buildDocumentSentEmail(
          clientName: client.fullName,
          documentName: documentName,
        ),
      );
    } else {
      print('ℹ️ [NotificationService] Email désactivé pour ce client');
    }
    
    print('✅ [NotificationService] onDocumentSent() terminé');
  }

  /// Document traité -> notifier client
  Future<void> onDocumentProcessed({
    required UserModel client,
    required String documentName,
    required String status,
  }) async {
    print('📨 [NotificationService] onDocumentProcessed()');
    print('   ├─ client: ${client.fullName} (${client.email})');
    print('   ├─ documentName: $documentName');
    print('   └─ status: $status');
    
    final isApproved = status == 'Validé';
    final title = isApproved ? 'Document validé ✓' : 'Document rejeté';
    final message = 'Votre document "$documentName" a été traité. Statut: $status';
    
    // Notification in-app
    await createNotification(
      userId: client.uid,
      title: title,
      message: message,
      type: NotificationType.documentProcessed,
      data: {'documentName': documentName, 'status': status},
    );

    // Email personnalisé
    if (client.preferences.emailNotifications) {
      print('📧 [NotificationService] Envoi email statut document...');
      await sendEmail(
        to: client.email,
        subject: isApproved 
            ? '✅ Document validé - Sunlog Conseil'
            : '❌ Document rejeté - Sunlog Conseil',
        text: message,
        html: _buildDocumentProcessedEmail(
          clientName: client.fullName,
          documentName: documentName,
          status: status,
          isApproved: isApproved,
        ),
      );
    } else {
      print('ℹ️ [NotificationService] Email désactivé pour ce client');
    }
    
    print('✅ [NotificationService] onDocumentProcessed() terminé');
  }

  /// Déclaration créée -> notifier client
  Future<void> onDeclarationCreated({
    required UserModel client,
    required String declarationType,
    required String period,
  }) async {
    print('📨 [NotificationService] onDeclarationCreated()');
    print('   ├─ client: ${client.fullName} (${client.email})');
    print('   ├─ declarationType: $declarationType');
    print('   └─ period: $period');
    
    final title = 'Nouvelle déclaration';
    final message = 'Une déclaration $declarationType pour la période $period a été créée.';
    
    // Notification in-app
    await createNotification(
      userId: client.uid,
      title: title,
      message: message,
      type: NotificationType.declarationCreated,
      data: {'type': declarationType, 'period': period},
    );

    // Email personnalisé
    if (client.preferences.emailNotifications) {
      print('📧 [NotificationService] Envoi email déclaration...');
      await sendEmail(
        to: client.email,
        subject: '📋 Nouvelle déclaration - Sunlog Conseil',
        text: message,
        html: _buildDeclarationCreatedEmail(
          clientName: client.fullName,
          declarationType: declarationType,
          period: period,
        ),
      );
    } else {
      print('ℹ️ [NotificationService] Email désactivé pour ce client');
    }
    
    print('✅ [NotificationService] onDeclarationCreated() terminé');
  }

  /// Déclaration validée -> notifier client
  Future<void> onDeclarationValidated({
    required UserModel client,
    required String declarationType,
    required String period,
  }) async {
    print('📨 [NotificationService] onDeclarationValidated()');
    print('   ├─ client: ${client.fullName} (${client.email})');
    print('   ├─ declarationType: $declarationType');
    print('   └─ period: $period');
    
    final title = 'Déclaration validée';
    final message = 'Votre déclaration $declarationType - $period a été validée avec succès.';
    
    // Notification in-app
    await createNotification(
      userId: client.uid,
      title: title,
      message: message,
      type: NotificationType.declarationValidated,
      data: {'type': declarationType, 'period': period},
    );

    // Email personnalisé
    if (client.preferences.emailNotifications) {
      print('📧 [NotificationService] Envoi email validation déclaration...');
      await sendEmail(
        to: client.email,
        subject: '✅ Déclaration validée - Sunlog Conseil',
        text: message,
        html: _buildDeclarationValidatedEmail(
          clientName: client.fullName,
          declarationType: declarationType,
          period: period,
        ),
      );
    } else {
      print('ℹ️ [NotificationService] Email désactivé pour ce client');
    }
    
    print('✅ [NotificationService] onDeclarationValidated() terminé');
  }

  /// Compte créé -> notifier client
  Future<void> onAccountCreated({
    required UserModel client,
    required String temporaryPassword,
  }) async {
    print('📨 [NotificationService] onAccountCreated()');
    print('   ├─ client: ${client.fullName} (${client.email})');
    print('   ├─ companyName: ${client.companyName}');
    print('   └─ email: ${client.email}');
    
    final title = 'Bienvenue sur Sunlog Conseil';
    final message = 'Votre compte a été créé avec succès.';
    
    // Notification in-app
    await createNotification(
      userId: client.uid,
      title: title,
      message: message,
      type: NotificationType.accountCreated,
    );

    // Email de bienvenue personnalisé (toujours envoyé, contient les credentials)
    print('📧 [NotificationService] Envoi email de bienvenue avec credentials...');
    final emailSent = await sendEmail(
      to: client.email,
      subject: '🎉 Bienvenue sur Sunlog Conseil - Vos identifiants',
      text: 'Bonjour ${client.fullName},\n\nVotre compte Sunlog Conseil a été créé.\n\nEmail: ${client.email}\nMot de passe: $temporaryPassword\n\nConnectez-vous et changez votre mot de passe.',
      html: _buildWelcomeEmail(
        clientName: client.fullName,
        email: client.email,
        temporaryPassword: temporaryPassword,
        companyName: client.companyName,
      ),
    );
    
    if (emailSent) {
      print('✅ [NotificationService] Email de bienvenue envoyé avec succès');
    } else {
      print('❌ [NotificationService] Échec envoi email de bienvenue');
    }
    
    print('✅ [NotificationService] onAccountCreated() terminé');
  }

  /// Abonnement changé -> notifier client
  Future<void> onSubscriptionChanged({
    required UserModel client,
    required String newSubscription,
  }) async {
    final isPremium = newSubscription == SubscriptionType.premium;
    final title = isPremium ? 'Passage en Premium 🌟' : 'Changement d\'abonnement';
    final message = isPremium 
        ? 'Félicitations ! Votre compte est maintenant Premium.'
        : 'Votre abonnement a été modifié en $newSubscription.';
    
    // Notification in-app
    await createNotification(
      userId: client.uid,
      title: title,
      message: message,
      type: NotificationType.subscriptionChanged,
      data: {'subscription': newSubscription},
    );

    // Email personnalisé
    if (client.preferences.emailNotifications) {
      await sendEmail(
        to: client.email,
        subject: isPremium 
            ? '🌟 Bienvenue en Premium - Sunlog Conseil'
            : '📝 Modification abonnement - Sunlog Conseil',
        text: message,
        html: _buildSubscriptionChangedEmail(
          clientName: client.fullName,
          newSubscription: newSubscription,
          isPremium: isPremium,
        ),
      );
    }
  }

  // ==================== TEMPLATES EMAIL PERSONNALISÉS ====================

  /// Email de bienvenue
  String _buildWelcomeEmail({
    required String clientName,
    required String email,
    required String temporaryPassword,
    required String companyName,
  }) {
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
</head>
<body style="margin: 0; padding: 0; font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background-color: #f5f5f5;">
  <div style="max-width: 600px; margin: 0 auto; padding: 20px;">
    <div style="background: linear-gradient(135deg, #0447C7 0%, #0336A8 100%); padding: 40px 30px; text-align: center; border-radius: 12px 12px 0 0;">
      <h1 style="color: white; margin: 0; font-size: 28px;">🎉 Bienvenue !</h1>
      <p style="color: rgba(255,255,255,0.9); margin: 10px 0 0 0; font-size: 16px;">Votre espace Sunlog Conseil est prêt</p>
    </div>
    
    <div style="background: white; padding: 35px; border-radius: 0 0 12px 12px; box-shadow: 0 2px 10px rgba(0,0,0,0.1);">
      <h2 style="color: #333; margin: 0 0 20px 0; font-size: 22px;">Bonjour $clientName,</h2>
      
      <p style="color: #555; line-height: 1.7; margin: 0 0 20px 0; font-size: 15px;">
        Votre compte <strong>$companyName</strong> a été créé avec succès sur la plateforme Sunlog Conseil.
      </p>
      
      <div style="background: #f8f9fa; border-left: 4px solid #0447C7; padding: 20px; margin: 25px 0; border-radius: 0 8px 8px 0;">
        <h3 style="color: #0447C7; margin: 0 0 15px 0; font-size: 16px;">📧 Vos identifiants de connexion</h3>
        <p style="margin: 5px 0; color: #333;"><strong>Email :</strong> $email</p>
        <p style="margin: 5px 0; color: #333;"><strong>Mot de passe :</strong> <code style="background: #e9ecef; padding: 3px 8px; border-radius: 4px; font-family: monospace;">$temporaryPassword</code></p>
      </div>
      
      <div style="background: #fff3cd; border: 1px solid #ffc107; padding: 15px; border-radius: 8px; margin: 20px 0;">
        <p style="margin: 0; color: #856404; font-size: 14px;">
          ⚠️ <strong>Important :</strong> Pour des raisons de sécurité, nous vous recommandons de modifier votre mot de passe lors de votre première connexion.
        </p>
      </div>
      
      <p style="color: #555; line-height: 1.7; margin: 20px 0; font-size: 15px;">
        Depuis votre espace, vous pourrez :
      </p>
      <ul style="color: #555; line-height: 2; padding-left: 20px;">
        <li>📄 Déposer et consulter vos documents comptables</li>
        <li>📊 Suivre vos déclarations fiscales et sociales</li>
        <li>📥 Télécharger les documents envoyés par votre comptable</li>
        <li>🔔 Recevoir des notifications en temps réel</li>
      </ul>
      
      <hr style="border: none; border-top: 1px solid #eee; margin: 30px 0;">
      
      <p style="color: #999; font-size: 13px; margin: 0; text-align: center;">
        Une question ? Contactez-nous à <a href="mailto:contact@sunlog-conseil.fr" style="color: #0447C7;">contact@sunlog-conseil.fr</a>
      </p>
    </div>
    
    <div style="text-align: center; padding: 20px; color: #999; font-size: 11px;">
      © ${DateTime.now().year} Sunlog Conseil. Tous droits réservés.
    </div>
  </div>
</body>
</html>
''';
  }

  /// Email document envoyé
  String _buildDocumentSentEmail({
    required String clientName,
    required String documentName,
  }) {
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
</head>
<body style="margin: 0; padding: 0; font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background-color: #f5f5f5;">
  <div style="max-width: 600px; margin: 0 auto; padding: 20px;">
    <div style="background: linear-gradient(135deg, #0447C7 0%, #0336A8 100%); padding: 30px; text-align: center; border-radius: 12px 12px 0 0;">
      <h1 style="color: white; margin: 0; font-size: 24px;">📄 Nouveau Document</h1>
      <p style="color: rgba(255,255,255,0.8); margin: 5px 0 0 0; font-size: 14px;">Sunlog Conseil</p>
    </div>
    
    <div style="background: white; padding: 30px; border-radius: 0 0 12px 12px; box-shadow: 0 2px 10px rgba(0,0,0,0.1);">
      <h2 style="color: #333; margin: 0 0 20px 0; font-size: 20px;">Bonjour $clientName,</h2>
      
      <p style="color: #555; line-height: 1.7; margin: 0 0 20px 0;">
        Un nouveau document a été ajouté à votre espace client :
      </p>
      
      <div style="background: #e8f4fd; border: 1px solid #0447C7; padding: 20px; border-radius: 8px; margin: 20px 0; text-align: center;">
        <p style="margin: 0; color: #0447C7; font-size: 18px; font-weight: 600;">📎 $documentName</p>
      </div>
      
      <p style="color: #555; line-height: 1.7; margin: 20px 0;">
        Connectez-vous à votre espace pour le consulter et le télécharger.
      </p>
      
      <hr style="border: none; border-top: 1px solid #eee; margin: 25px 0;">
      
      <p style="color: #999; font-size: 12px; margin: 0; text-align: center;">
        Cet email a été envoyé automatiquement par Sunlog Conseil.
      </p>
    </div>
    
    <div style="text-align: center; padding: 20px; color: #999; font-size: 11px;">
      © ${DateTime.now().year} Sunlog Conseil. Tous droits réservés.
    </div>
  </div>
</body>
</html>
''';
  }

  /// Email document traité
  String _buildDocumentProcessedEmail({
    required String clientName,
    required String documentName,
    required String status,
    required bool isApproved,
  }) {
    final statusColor = isApproved ? '#28a745' : '#dc3545';
    final statusIcon = isApproved ? '✅' : '❌';
    final statusBg = isApproved ? '#d4edda' : '#f8d7da';
    
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
</head>
<body style="margin: 0; padding: 0; font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background-color: #f5f5f5;">
  <div style="max-width: 600px; margin: 0 auto; padding: 20px;">
    <div style="background: linear-gradient(135deg, $statusColor 0%, ${isApproved ? '#218838' : '#c82333'} 100%); padding: 30px; text-align: center; border-radius: 12px 12px 0 0;">
      <h1 style="color: white; margin: 0; font-size: 24px;">$statusIcon Document $status</h1>
      <p style="color: rgba(255,255,255,0.8); margin: 5px 0 0 0; font-size: 14px;">Sunlog Conseil</p>
    </div>
    
    <div style="background: white; padding: 30px; border-radius: 0 0 12px 12px; box-shadow: 0 2px 10px rgba(0,0,0,0.1);">
      <h2 style="color: #333; margin: 0 0 20px 0; font-size: 20px;">Bonjour $clientName,</h2>
      
      <p style="color: #555; line-height: 1.7; margin: 0 0 20px 0;">
        Votre document a été traité par notre équipe :
      </p>
      
      <div style="background: $statusBg; border: 1px solid $statusColor; padding: 20px; border-radius: 8px; margin: 20px 0;">
        <p style="margin: 0 0 10px 0; color: #333; font-weight: 600;">📄 $documentName</p>
        <p style="margin: 0; color: $statusColor; font-size: 16px; font-weight: 600;">Statut : $status</p>
      </div>
      
      ${!isApproved ? '''
      <p style="color: #555; line-height: 1.7; margin: 20px 0;">
        Si vous avez des questions concernant le rejet de ce document, n'hésitez pas à nous contacter.
      </p>
      ''' : '''
      <p style="color: #555; line-height: 1.7; margin: 20px 0;">
        Votre document a été validé et traité avec succès.
      </p>
      '''}
      
      <hr style="border: none; border-top: 1px solid #eee; margin: 25px 0;">
      
      <p style="color: #999; font-size: 12px; margin: 0; text-align: center;">
        Cet email a été envoyé automatiquement par Sunlog Conseil.
      </p>
    </div>
    
    <div style="text-align: center; padding: 20px; color: #999; font-size: 11px;">
      © ${DateTime.now().year} Sunlog Conseil. Tous droits réservés.
    </div>
  </div>
</body>
</html>
''';
  }

  /// Email déclaration créée
  String _buildDeclarationCreatedEmail({
    required String clientName,
    required String declarationType,
    required String period,
  }) {
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
</head>
<body style="margin: 0; padding: 0; font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background-color: #f5f5f5;">
  <div style="max-width: 600px; margin: 0 auto; padding: 20px;">
    <div style="background: linear-gradient(135deg, #0447C7 0%, #0336A8 100%); padding: 30px; text-align: center; border-radius: 12px 12px 0 0;">
      <h1 style="color: white; margin: 0; font-size: 24px;">📋 Nouvelle Déclaration</h1>
      <p style="color: rgba(255,255,255,0.8); margin: 5px 0 0 0; font-size: 14px;">Sunlog Conseil</p>
    </div>
    
    <div style="background: white; padding: 30px; border-radius: 0 0 12px 12px; box-shadow: 0 2px 10px rgba(0,0,0,0.1);">
      <h2 style="color: #333; margin: 0 0 20px 0; font-size: 20px;">Bonjour $clientName,</h2>
      
      <p style="color: #555; line-height: 1.7; margin: 0 0 20px 0;">
        Une nouvelle déclaration a été créée pour votre entreprise :
      </p>
      
      <div style="background: #f8f9fa; border-left: 4px solid #0447C7; padding: 20px; margin: 20px 0; border-radius: 0 8px 8px 0;">
        <p style="margin: 0 0 10px 0; color: #333;"><strong>Type :</strong> $declarationType</p>
        <p style="margin: 0; color: #333;"><strong>Période :</strong> $period</p>
      </div>
      
      <p style="color: #555; line-height: 1.7; margin: 20px 0;">
        Connectez-vous à votre espace pour consulter les détails et suivre l'avancement.
      </p>
      
      <hr style="border: none; border-top: 1px solid #eee; margin: 25px 0;">
      
      <p style="color: #999; font-size: 12px; margin: 0; text-align: center;">
        Cet email a été envoyé automatiquement par Sunlog Conseil.
      </p>
    </div>
    
    <div style="text-align: center; padding: 20px; color: #999; font-size: 11px;">
      © ${DateTime.now().year} Sunlog Conseil. Tous droits réservés.
    </div>
  </div>
</body>
</html>
''';
  }

  /// Email déclaration validée
  String _buildDeclarationValidatedEmail({
    required String clientName,
    required String declarationType,
    required String period,
  }) {
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
</head>
<body style="margin: 0; padding: 0; font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background-color: #f5f5f5;">
  <div style="max-width: 600px; margin: 0 auto; padding: 20px;">
    <div style="background: linear-gradient(135deg, #28a745 0%, #218838 100%); padding: 30px; text-align: center; border-radius: 12px 12px 0 0;">
      <h1 style="color: white; margin: 0; font-size: 24px;">✅ Déclaration Validée</h1>
      <p style="color: rgba(255,255,255,0.8); margin: 5px 0 0 0; font-size: 14px;">Sunlog Conseil</p>
    </div>
    
    <div style="background: white; padding: 30px; border-radius: 0 0 12px 12px; box-shadow: 0 2px 10px rgba(0,0,0,0.1);">
      <h2 style="color: #333; margin: 0 0 20px 0; font-size: 20px;">Bonjour $clientName,</h2>
      
      <p style="color: #555; line-height: 1.7; margin: 0 0 20px 0;">
        Bonne nouvelle ! Votre déclaration a été validée avec succès :
      </p>
      
      <div style="background: #d4edda; border: 1px solid #28a745; padding: 20px; border-radius: 8px; margin: 20px 0; text-align: center;">
        <p style="margin: 0 0 10px 0; color: #155724; font-size: 18px; font-weight: 600;">$declarationType</p>
        <p style="margin: 0; color: #155724;">Période : $period</p>
        <p style="margin: 15px 0 0 0; color: #28a745; font-size: 24px;">✓</p>
      </div>
      
      <p style="color: #555; line-height: 1.7; margin: 20px 0;">
        Votre déclaration a été traitée et transmise aux organismes concernés.
      </p>
      
      <hr style="border: none; border-top: 1px solid #eee; margin: 25px 0;">
      
      <p style="color: #999; font-size: 12px; margin: 0; text-align: center;">
        Cet email a été envoyé automatiquement par Sunlog Conseil.
      </p>
    </div>
    
    <div style="text-align: center; padding: 20px; color: #999; font-size: 11px;">
      © ${DateTime.now().year} Sunlog Conseil. Tous droits réservés.
    </div>
  </div>
</body>
</html>
''';
  }

  /// Email changement d'abonnement
  String _buildSubscriptionChangedEmail({
    required String clientName,
    required String newSubscription,
    required bool isPremium,
  }) {
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
</head>
<body style="margin: 0; padding: 0; font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background-color: #f5f5f5;">
  <div style="max-width: 600px; margin: 0 auto; padding: 20px;">
    <div style="background: linear-gradient(135deg, ${isPremium ? '#FFD700' : '#0447C7'} 0%, ${isPremium ? '#FFA500' : '#0336A8'} 100%); padding: 30px; text-align: center; border-radius: 12px 12px 0 0;">
      <h1 style="color: ${isPremium ? '#333' : 'white'}; margin: 0; font-size: 24px;">${isPremium ? '🌟 Bienvenue en Premium !' : '📝 Changement d\'abonnement'}</h1>
      <p style="color: ${isPremium ? 'rgba(0,0,0,0.7)' : 'rgba(255,255,255,0.8)'}; margin: 5px 0 0 0; font-size: 14px;">Sunlog Conseil</p>
    </div>
    
    <div style="background: white; padding: 30px; border-radius: 0 0 12px 12px; box-shadow: 0 2px 10px rgba(0,0,0,0.1);">
      <h2 style="color: #333; margin: 0 0 20px 0; font-size: 20px;">Bonjour $clientName,</h2>
      
      ${isPremium ? '''
      <p style="color: #555; line-height: 1.7; margin: 0 0 20px 0;">
        Félicitations ! 🎉 Votre compte a été mis à niveau vers <strong>Premium</strong>.
      </p>
      
      <div style="background: linear-gradient(135deg, #fff9e6 0%, #fff3cd 100%); border: 2px solid #FFD700; padding: 20px; border-radius: 8px; margin: 20px 0;">
        <h3 style="color: #856404; margin: 0 0 15px 0; text-align: center;">🌟 Avantages Premium</h3>
        <ul style="color: #555; line-height: 2; padding-left: 20px; margin: 0;">
          <li>Stockage illimité de documents</li>
          <li>Support prioritaire</li>
          <li>Accès à toutes les fonctionnalités</li>
          <li>Notifications avancées</li>
        </ul>
      </div>
      ''' : '''
      <p style="color: #555; line-height: 1.7; margin: 0 0 20px 0;">
        Votre abonnement a été modifié :
      </p>
      
      <div style="background: #f8f9fa; border-left: 4px solid #0447C7; padding: 20px; margin: 20px 0; border-radius: 0 8px 8px 0;">
        <p style="margin: 0; color: #333; font-size: 16px;"><strong>Nouvel abonnement :</strong> $newSubscription</p>
      </div>
      '''}
      
      <hr style="border: none; border-top: 1px solid #eee; margin: 25px 0;">
      
      <p style="color: #999; font-size: 12px; margin: 0; text-align: center;">
        Cet email a été envoyé automatiquement par Sunlog Conseil.
      </p>
    </div>
    
    <div style="text-align: center; padding: 20px; color: #999; font-size: 11px;">
      © ${DateTime.now().year} Sunlog Conseil. Tous droits réservés.
    </div>
  </div>
</body>
</html>
''';
  }
}
