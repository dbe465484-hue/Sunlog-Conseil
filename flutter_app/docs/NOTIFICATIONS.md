# Système de Notifications - Sunlog Conseil

## Architecture

Le système de notifications comprend :
- **Notifications in-app** : Stockées dans Firebase Realtime Database, disponibles pour clients ET admins
- **Notifications email** : Envoyées uniquement aux clients via un endpoint PHP

## Structure Firebase

```
notifications/
  {userId}/
    {notificationId}/
      userId: string
      title: string
      message: string
      type: string (document_received, document_sent, etc.)
      isRead: boolean
      emailSent: boolean
      createdAt: timestamp
      data: object (optionnel)
```

## Types de notifications

| Type | Description | Destinataire | Email |
|------|-------------|--------------|-------|
| `document_received` | Un client a déposé un document | Admin | Non |
| `document_sent` | Un document a été envoyé au client | Client | Oui |
| `document_processed` | Un document a été traité | Client | Oui |
| `declaration_created` | Nouvelle déclaration créée | Client | Oui |
| `declaration_validated` | Déclaration validée | Client | Oui |
| `account_created` | Compte créé | Client | Oui |
| `subscription_changed` | Abonnement modifié | Client | Oui |

## Déploiement du serveur PHP

### 1. Prérequis
- Serveur web avec PHP 7.4+
- Composer installé
- Accès SMTP (Gmail configuré)

### 2. Installation

```bash
# Copier les fichiers sur le serveur
scp -r php/* user@sunlog-conseil.fr:/var/www/html/api/

# Sur le serveur, installer les dépendances
cd /var/www/html/api
composer install
```

### 3. Configuration

L'application utilise le serveur existant `sunlog-portage.fr` :

```dart
// Dans notification_service.dart
static const String _emailEndpoint = 'https://sunlog-portage.fr/send_mail.php';
static const String _apiKey = 'P0rt@ge2025!';
```

Configuration SMTP sur le serveur :
- Host: smtp.gmail.com
- Port: 587
- Username: rimbelabadia1234@gmail.com
- Password: gvbcjcrenidpueqo (mot de passe d'application Gmail)

### 4. Test de l'endpoint

```bash
curl -X POST https://sunlog-conseil.fr/api/send_mail.php \
  -d "api_key=C0nse!l2025!" \
  -d "to=test@example.com" \
  -d "subject=Test notification" \
  -d "text=Ceci est un test"
```

## Utilisation dans Flutter

### Envoyer une notification client (avec email)

```dart
final notificationService = NotificationService();

// Récupérer le client
final client = await databaseService.getUserById(clientId);

// Notifier avec email
await notificationService.notifyClient(
  client: client!,
  title: 'Nouveau document',
  message: 'Un document a été ajouté à votre espace.',
  type: NotificationType.documentSent,
);
```

### Envoyer une notification admin (sans email)

```dart
await notificationService.notifyAdmin(
  adminId: 'admin_uid',
  title: 'Document reçu',
  message: 'Client X a déposé un document.',
  type: NotificationType.documentReceived,
);
```

### Notifier tous les admins

```dart
// Récupérer les UIDs des admins
final admins = await databaseService.getAllAdmins();
final adminIds = admins.map((a) => a.uid).toList();

await notificationService.notifyAllAdmins(
  adminIds: adminIds,
  title: 'Nouvelle action',
  message: 'Description de l\'action.',
  type: NotificationType.general,
);
```

## Préférences utilisateur

Les utilisateurs peuvent désactiver les notifications email dans leurs préférences :

```dart
preferences: UserPreferences(
  notificationsEnabled: true,  // Notifications in-app
  emailNotifications: false,   // Notifications email désactivées
)
```

## Fichiers créés

- `lib/models/notification_model.dart` - Modèle de notification
- `lib/services/notification_service.dart` - Service de notifications
- `lib/screens/notifications/notifications_screen.dart` - Écran des notifications
- `php/send_mail.php` - Endpoint PHP pour l'envoi d'emails
- `php/composer.json` - Dépendances PHP

## Fichiers modifiés (Intégration automatique)

Les services suivants envoient automatiquement des notifications :

### `lib/services/document_service.dart`
- **uploadDocument()** : Notifie tous les admins quand un client dépose un document
- **updateDocumentStatus()** : Notifie le client quand son document est validé ou rejeté

### `lib/services/sent_document_service.dart`
- **createSentDocument()** : Notifie le client (in-app + email) quand l'admin lui envoie un document

### `lib/services/declaration_service.dart`
- **createDeclaration()** : Notifie le client (in-app + email) quand une déclaration est créée
- **updateDeclarationStatus()** : Notifie le client quand sa déclaration est validée (completed)

### `lib/providers/auth_provider.dart`
- **createUser()** : Notifie le nouveau client (in-app + email) avec son mot de passe temporaire

### `lib/services/firebase_database_service.dart`
- Ajout de **getAllAdmins()** : Récupère tous les utilisateurs avec role = 'admin'
