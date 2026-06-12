import 'package:http/http.dart' as http;

/// Service d'envoi d'emails via send_mail.php
/// Utilise Gmail SMTP via un script PHP hébergé
class EmailService {
  // Singleton
  static final EmailService _instance = EmailService._internal();
  factory EmailService() => _instance;
  EmailService._internal();

  // URL du script PHP d'envoi d'email
  // Pour le développement local avec XAMPP: 'http://localhost/sunlog-api/send_mail.php'
  // Pour la production: 'https://sunlog-conseil.fr/api/send_mail.php'
  // Note: Sur Android Emulator, utilisez 'http://10.0.2.2/sunlog-api/send_mail.php'
  static const String _sendMailUrl = 'http://localhost/sunlog-api/send_mail.php';  // TODO: Changer pour production
  static const String _apiKey = 'C0nse!l2025!';

  /// Envoie un email via le script PHP
  Future<bool> sendEmail({
    required String to,
    required String subject,
    required String text,
    String? html,
  }) async {
    try {
      print('📧 [EmailService] Envoi email à: $to');
      print('   ├─ Sujet: $subject');
      print('   └─ URL API: $_sendMailUrl');

      final response = await http.post(
        Uri.parse(_sendMailUrl),
        body: {
          'api_key': _apiKey,
          'to': to,
          'subject': subject,
          'text': text,
          if (html != null) 'html': html,
        },
      ).timeout(const Duration(seconds: 15));

      print('   ├─ Status code: ${response.statusCode}');
      print('   └─ Réponse: ${response.body}');

      if (response.statusCode == 200) {
        print('✅ [EmailService] Email envoyé avec succès');
        return true;
      } else {
        print('❌ [EmailService] Erreur: ${response.statusCode} - ${response.body}');
        return false;
      }
    } catch (e) {
      print('❌ [EmailService] Exception: $e');
      return false;
    }
  }

  /// Envoie un email de document validé au consultant
  Future<void> sendDocumentValidatedEmail({
    required String consultantEmail,
    required String consultantName,
    required String documentName,
    required String documentType,
    String? validatedBy,
  }) async {
    final subject = '✅ Document validé - $documentName';
    
    final text = '''
Bonjour $consultantName,

Votre document "$documentName" (type: $documentType) a été validé avec succès.

${validatedBy != null ? 'Validé par: $validatedBy\n' : ''}
Vous pouvez maintenant consulter le statut de votre document dans votre espace personnel.

Cordialement,
L'équipe Sunlog Conseil
''';

    final html = _buildEmailTemplate(
      title: 'Document validé',
      greeting: 'Bonjour $consultantName,',
      mainContent: '''
        <p style="font-size: 16px; line-height: 1.6; color: #333;">
          Votre document <strong>$documentName</strong> (type: <em>$documentType</em>) 
          a été <span style="color: #10b981; font-weight: bold;">validé avec succès</span>.
        </p>
        ${validatedBy != null ? '<p style="font-size: 14px; color: #666;">Validé par: $validatedBy</p>' : ''}
        <div style="background-color: #f0fdf4; border-left: 4px solid #10b981; padding: 15px; margin: 20px 0;">
          <p style="margin: 0; color: #059669;">
            ✓ Votre document est maintenant disponible dans votre espace personnel.
          </p>
        </div>
      ''',
    );

    await sendEmail(
      to: consultantEmail,
      subject: subject,
      text: text,
      html: html,
    );
  }

  /// Envoie un email de document refusé au consultant
  Future<void> sendDocumentRejectedEmail({
    required String consultantEmail,
    required String consultantName,
    required String documentName,
    required String documentType,
    required String rejectionReason,
    String? rejectedBy,
  }) async {
    final subject = '❌ Document refusé - $documentName';
    
    final text = '''
Bonjour $consultantName,

Votre document "$documentName" (type: $documentType) a été refusé.

Raison du refus:
$rejectionReason

${rejectedBy != null ? 'Traité par: $rejectedBy\n' : ''}
Veuillez corriger votre document et le soumettre à nouveau.

Cordialement,
L'équipe Sunlog Conseil
''';

    final html = _buildEmailTemplate(
      title: 'Document refusé',
      greeting: 'Bonjour $consultantName,',
      mainContent: '''
        <p style="font-size: 16px; line-height: 1.6; color: #333;">
          Votre document <strong>$documentName</strong> (type: <em>$documentType</em>) 
          a été <span style="color: #ef4444; font-weight: bold;">refusé</span>.
        </p>
        <div style="background-color: #fef2f2; border-left: 4px solid #ef4444; padding: 15px; margin: 20px 0;">
          <p style="margin: 0 0 10px 0; font-weight: bold; color: #991b1b;">Raison du refus:</p>
          <p style="margin: 0; color: #7f1d1d;">$rejectionReason</p>
        </div>
        ${rejectedBy != null ? '<p style="font-size: 14px; color: #666;">Traité par: $rejectedBy</p>' : ''}
        <p style="font-size: 14px; color: #666; margin-top: 20px;">
          Veuillez corriger votre document selon les indications ci-dessus et le soumettre à nouveau.
        </p>
      ''',
    );

    await sendEmail(
      to: consultantEmail,
      subject: subject,
      text: text,
      html: html,
    );
  }

  /// Envoie une notification de nouveau document à l'admin
  Future<void> sendNewDocumentNotificationToAdmin({
    required String adminEmail,
    required String adminName,
    required String clientName,
    required String clientEmail,
    required String documentName,
    required String documentType,
  }) async {
    final subject = '📄 Nouveau document à valider - $clientName';
    
    final text = '''
Bonjour $adminName,

Un nouveau document a été téléversé et attend votre validation.

Client: $clientName ($clientEmail)
Document: $documentName
Type: $documentType

Veuillez vous connecter à votre espace admin pour traiter ce document.

Cordialement,
Système Sunlog Conseil
''';

    final html = _buildEmailTemplate(
      title: 'Nouveau document à valider',
      greeting: 'Bonjour $adminName,',
      mainContent: '''
        <p style="font-size: 16px; line-height: 1.6; color: #333;">
          Un nouveau document a été téléversé et <strong>attend votre validation</strong>.
        </p>
        <div style="background-color: #eff6ff; border-left: 4px solid #3b82f6; padding: 15px; margin: 20px 0;">
          <p style="margin: 0 0 8px 0;"><strong>Client:</strong> $clientName</p>
          <p style="margin: 0 0 8px 0;"><strong>Email:</strong> $clientEmail</p>
          <p style="margin: 0 0 8px 0;"><strong>Document:</strong> $documentName</p>
          <p style="margin: 0;"><strong>Type:</strong> $documentType</p>
        </div>
        <p style="font-size: 14px; color: #666; margin-top: 20px;">
          Veuillez vous connecter à votre espace admin pour traiter ce document.
        </p>
      ''',
    );

    await sendEmail(
      to: adminEmail,
      subject: subject,
      text: text,
      html: html,
    );
  }

  /// Envoie une notification de document partagé au client
  Future<void> sendDocumentSharedEmail({
    required String clientEmail,
    required String clientName,
    required String documentName,
    required String documentType,
    required String sharedBy,
    String? description,
  }) async {
    final subject = '📬 Nouveau document reçu - $documentName';
    
    final text = '''
Bonjour $clientName,

Un nouveau document a été partagé avec vous.

Document: $documentName
Type: $documentType
Partagé par: $sharedBy
${description != null ? 'Description: $description\n' : ''}
Connectez-vous à votre espace pour consulter ce document.

Cordialement,
L'équipe Sunlog Conseil
''';

    final html = _buildEmailTemplate(
      title: 'Nouveau document reçu',
      greeting: 'Bonjour $clientName,',
      mainContent: '''
        <p style="font-size: 16px; line-height: 1.6; color: #333;">
          Un nouveau document a été <strong>partagé avec vous</strong>.
        </p>
        <div style="background-color: #f0f9ff; border-left: 4px solid #0ea5e9; padding: 15px; margin: 20px 0;">
          <p style="margin: 0 0 8px 0;"><strong>Document:</strong> $documentName</p>
          <p style="margin: 0 0 8px 0;"><strong>Type:</strong> $documentType</p>
          <p style="margin: 0 0 8px 0;"><strong>Partagé par:</strong> $sharedBy</p>
          ${description != null ? '<p style="margin: 0;"><strong>Description:</strong> $description</p>' : ''}
        </div>
        <p style="font-size: 14px; color: #666; margin-top: 20px;">
          Connectez-vous à votre espace pour consulter et télécharger ce document.
        </p>
      ''',
    );

    await sendEmail(
      to: clientEmail,
      subject: subject,
      text: text,
      html: html,
    );
  }

  /// Envoie une notification de création de compte
  Future<void> sendAccountCreatedEmail({
    required String userEmail,
    required String userName,
    required String userRole,
    required String temporaryPassword,
  }) async {
    final subject = '🎉 Bienvenue sur Sunlog Conseil';
    
    final text = '''
Bonjour $userName,

Votre compte Sunlog Conseil a été créé avec succès !

Rôle: $userRole
Email: $userEmail
Mot de passe temporaire: $temporaryPassword

Veuillez vous connecter et changer votre mot de passe lors de votre première connexion.

Cordialement,
L'équipe Sunlog Conseil
''';

    final html = _buildEmailTemplate(
      title: 'Bienvenue sur Sunlog Conseil',
      greeting: 'Bonjour $userName,',
      mainContent: '''
        <p style="font-size: 16px; line-height: 1.6; color: #333;">
          Votre compte Sunlog Conseil a été <strong>créé avec succès</strong> !
        </p>
        <div style="background-color: #f0fdf4; border-left: 4px solid #10b981; padding: 15px; margin: 20px 0;">
          <p style="margin: 0 0 8px 0;"><strong>Rôle:</strong> $userRole</p>
          <p style="margin: 0 0 8px 0;"><strong>Email:</strong> $userEmail</p>
          <p style="margin: 0;"><strong>Mot de passe temporaire:</strong> <code style="background-color: #e5e7eb; padding: 2px 6px; border-radius: 3px;">$temporaryPassword</code></p>
        </div>
        <div style="background-color: #fef3c7; border-left: 4px solid #f59e0b; padding: 15px; margin: 20px 0;">
          <p style="margin: 0; color: #92400e;">
            ⚠️ Veuillez changer votre mot de passe lors de votre première connexion.
          </p>
        </div>
      ''',
    );

    await sendEmail(
      to: userEmail,
      subject: subject,
      text: text,
      html: html,
    );
  }

  /// Construit un template HTML professionnel pour les emails
  String _buildEmailTemplate({
    required String title,
    required String greeting,
    required String mainContent,
    bool showAppButton = true,
  }) {
    // URL de l'application (à changer en production)
    const appUrl = 'https://sunlog-conseil.fr/app';
    
    final appButtonHtml = showAppButton ? '''
              <!-- Bouton accès application -->
              <div style="text-align: center; margin: 30px 0;">
                <a href="$appUrl" 
                   style="display: inline-block; 
                          background: linear-gradient(135deg, #057e43 0%, #046435 100%); 
                          color: white; 
                          text-decoration: none; 
                          padding: 14px 32px; 
                          border-radius: 8px; 
                          font-size: 16px; 
                          font-weight: 600;
                          box-shadow: 0 4px 12px rgba(5, 126, 67, 0.3);">
                  📱 Accéder à l'application
                </a>
              </div>
    ''' : '';

    return '''
<!DOCTYPE html>
<html lang="fr">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>$title</title>
</head>
<body style="margin: 0; padding: 0; font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background-color: #f3f4f6;">
  <table width="100%" cellpadding="0" cellspacing="0" style="background-color: #f3f4f6; padding: 20px 0;">
    <tr>
      <td align="center">
        <table width="600" cellpadding="0" cellspacing="0" style="background-color: white; border-radius: 8px; overflow: hidden; box-shadow: 0 2px 8px rgba(0,0,0,0.1);">
          
          <!-- Header -->
          <tr>
            <td style="background: linear-gradient(135deg, #057e43 0%, #046435 100%); padding: 30px 40px; text-align: center;">
              <h1 style="margin: 0; color: white; font-size: 24px; font-weight: 600;">
                Sunlog Conseil
              </h1>
            </td>
          </tr>
          
          <!-- Body -->
          <tr>
            <td style="padding: 40px;">
              <p style="margin: 0 0 20px 0; font-size: 18px; color: #333;">$greeting</p>
              
              $mainContent
              
              $appButtonHtml
              
              <p style="margin: 30px 0 0 0; font-size: 14px; color: #666;">
                Cordialement,<br>
                <strong>L'équipe Sunlog Conseil</strong>
              </p>
            </td>
          </tr>
          
          <!-- Footer -->
          <tr>
            <td style="background-color: #f9fafb; padding: 20px 40px; text-align: center; border-top: 1px solid #e5e7eb;">
              <p style="margin: 0 0 10px 0; font-size: 12px; color: #6b7280;">
                © ${DateTime.now().year} Sunlog Conseil. Tous droits réservés.
              </p>
              <p style="margin: 0; font-size: 12px; color: #9ca3af;">
                Si vous avez des questions, contactez-nous à 
                <a href="mailto:contact@sunlog-conseil.fr" style="color: #057e43; text-decoration: none;">contact@sunlog-conseil.fr</a>
              </p>
            </td>
          </tr>
          
        </table>
      </td>
    </tr>
  </table>
</body>
</html>
''';
  }
}
