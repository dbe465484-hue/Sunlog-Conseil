/// Modèle de document envoyé par l'admin au client
class SentDocumentModel {
  final String id;
  final String userId;        // Client destinataire
  final String userName;
  final String companyName;
  final String title;         // Titre du document
  final String description;   // Description
  final String fileName;      // Nom du fichier original
  final String fileType;      // Extension (pdf, doc, xlsx...)
  final int fileSize;         // Taille en bytes
  final String? fileData;     // Données en base64 (optionnel)
  final SentDocumentCategory category;
  final DateTime sentAt;
  final String sentBy;        // Admin qui a envoyé
  final bool isRead;          // Lu par le client
  final DateTime? readAt;

  SentDocumentModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.companyName,
    required this.title,
    required this.description,
    required this.fileName,
    required this.fileType,
    required this.fileSize,
    this.fileData,
    required this.category,
    required this.sentAt,
    required this.sentBy,
    this.isRead = false,
    this.readAt,
  });

  /// Créer depuis Map (Firebase)
  factory SentDocumentModel.fromMap(Map<dynamic, dynamic> map, String id) {
    return SentDocumentModel(
      id: id,
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? '',
      companyName: map['companyName'] ?? '',
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      fileName: map['fileName'] ?? '',
      fileType: map['fileType'] ?? '',
      fileSize: map['fileSize'] ?? 0,
      fileData: map['fileData'],
      category: SentDocumentCategory.fromString(map['category'] ?? 'other'),
      sentAt: DateTime.fromMillisecondsSinceEpoch(map['sentAt'] ?? 0),
      sentBy: map['sentBy'] ?? '',
      isRead: map['isRead'] ?? false,
      readAt: map['readAt'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(map['readAt']) 
          : null,
    );
  }

  /// Convertir en Map
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userName': userName,
      'companyName': companyName,
      'title': title,
      'description': description,
      'fileName': fileName,
      'fileType': fileType,
      'fileSize': fileSize,
      'fileData': fileData,
      'category': category.value,
      'sentAt': sentAt.millisecondsSinceEpoch,
      'sentBy': sentBy,
      'isRead': isRead,
      'readAt': readAt?.millisecondsSinceEpoch,
    };
  }

  /// Copier avec modifications
  SentDocumentModel copyWith({
    bool? isRead,
    DateTime? readAt,
  }) {
    return SentDocumentModel(
      id: id,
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
      sentAt: sentAt,
      sentBy: sentBy,
      isRead: isRead ?? this.isRead,
      readAt: readAt ?? this.readAt,
    );
  }

  /// Icône du fichier selon le type
  String get fileIcon {
    switch (fileType.toLowerCase()) {
      case 'pdf':
        return '📄';
      case 'doc':
      case 'docx':
        return '📝';
      case 'xls':
      case 'xlsx':
        return '📊';
      case 'jpg':
      case 'jpeg':
      case 'png':
        return '🖼️';
      default:
        return '📎';
    }
  }

  /// Taille formatée
  String get formattedSize {
    if (fileSize < 1024) return '$fileSize B';
    if (fileSize < 1024 * 1024) return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

/// Catégories de documents envoyés
enum SentDocumentCategory {
  bilan('bilan', 'Bilan', '📊'),
  declaration('declaration', 'Déclaration', '📋'),
  facture('facture', 'Facture', '🧾'),
  attestation('attestation', 'Attestation', '📜'),
  contrat('contrat', 'Contrat', '📃'),
  rapport('rapport', 'Rapport', '📈'),
  courrier('courrier', 'Courrier', '✉️'),
  other('other', 'Autre', '📁');

  final String value;
  final String label;
  final String icon;

  const SentDocumentCategory(this.value, this.label, this.icon);

  static SentDocumentCategory fromString(String value) {
    return SentDocumentCategory.values.firstWhere(
      (e) => e.value == value,
      orElse: () => SentDocumentCategory.other,
    );
  }
}
