/// Modèle de document pour Sunlog Conseil
class DocumentModel {
  final String id;
  final String userId;
  final String userName;
  final String companyName;
  final String fileName;
  final String originalName;
  final String fileUrl;
  final String fileType; // pdf, jpg, png, etc.
  final int fileSize; // en bytes
  final DocumentCategory category;
  final DocumentStatus status;
  final String? description;
  final String? adminComment;
  final DateTime uploadedAt;
  final DateTime? processedAt;
  final String? processedBy;

  DocumentModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.companyName,
    required this.fileName,
    required this.originalName,
    required this.fileUrl,
    required this.fileType,
    required this.fileSize,
    required this.category,
    this.status = DocumentStatus.pending,
    this.description,
    this.adminComment,
    required this.uploadedAt,
    this.processedAt,
    this.processedBy,
  });

  /// Créer depuis Map (Firebase)
  factory DocumentModel.fromMap(Map<dynamic, dynamic> map, String id) {
    return DocumentModel(
      id: id,
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? '',
      companyName: map['companyName'] ?? '',
      fileName: map['fileName'] ?? '',
      originalName: map['originalName'] ?? '',
      fileUrl: map['fileUrl'] ?? '',
      fileType: map['fileType'] ?? '',
      fileSize: map['fileSize'] ?? 0,
      category: DocumentCategory.fromString(map['category'] ?? 'other'),
      status: DocumentStatus.fromString(map['status'] ?? 'pending'),
      description: map['description'],
      adminComment: map['adminComment'],
      uploadedAt: DateTime.fromMillisecondsSinceEpoch(map['uploadedAt'] ?? 0),
      processedAt: map['processedAt'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(map['processedAt']) 
          : null,
      processedBy: map['processedBy'],
    );
  }

  /// Convertir en Map
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userName': userName,
      'companyName': companyName,
      'fileName': fileName,
      'originalName': originalName,
      'fileUrl': fileUrl,
      'fileType': fileType,
      'fileSize': fileSize,
      'category': category.value,
      'status': status.value,
      'description': description,
      'adminComment': adminComment,
      'uploadedAt': uploadedAt.millisecondsSinceEpoch,
      'processedAt': processedAt?.millisecondsSinceEpoch,
      'processedBy': processedBy,
    };
  }

  /// Copier avec modifications
  DocumentModel copyWith({
    DocumentStatus? status,
    String? adminComment,
    DateTime? processedAt,
    String? processedBy,
  }) {
    return DocumentModel(
      id: id,
      userId: userId,
      userName: userName,
      companyName: companyName,
      fileName: fileName,
      originalName: originalName,
      fileUrl: fileUrl,
      fileType: fileType,
      fileSize: fileSize,
      category: category,
      status: status ?? this.status,
      description: description,
      adminComment: adminComment ?? this.adminComment,
      uploadedAt: uploadedAt,
      processedAt: processedAt ?? this.processedAt,
      processedBy: processedBy ?? this.processedBy,
    );
  }

  /// Taille formatée
  String get formattedSize {
    if (fileSize < 1024) return '$fileSize B';
    if (fileSize < 1024 * 1024) return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// Icône selon le type de fichier
  String get fileIcon {
    switch (fileType.toLowerCase()) {
      case 'pdf':
        return '📄';
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'gif':
        return '🖼️';
      case 'doc':
      case 'docx':
        return '📝';
      case 'xls':
      case 'xlsx':
        return '📊';
      default:
        return '📁';
    }
  }

  @override
  String toString() {
    return 'DocumentModel(id: $id, fileName: $fileName, status: ${status.label})';
  }
}

/// Catégories de documents
enum DocumentCategory {
  invoice('invoice', 'Facture', '🧾'),
  receipt('receipt', 'Justificatif', '🧾'),
  bankStatement('bank_statement', 'Relevé bancaire', '🏦'),
  contract('contract', 'Contrat', '📜'),
  payslip('payslip', 'Bulletin de paie', '💰'),
  taxDocument('tax_document', 'Document fiscal', '📋'),
  socialDocument('social_document', 'Document social', '👥'),
  other('other', 'Autre', '📁');

  final String value;
  final String label;
  final String icon;

  const DocumentCategory(this.value, this.label, this.icon);

  static DocumentCategory fromString(String value) {
    return DocumentCategory.values.firstWhere(
      (e) => e.value == value,
      orElse: () => DocumentCategory.other,
    );
  }
}

/// Statuts de document
enum DocumentStatus {
  pending('pending', 'En attente', 0xFFFFA500),
  processing('processing', 'En traitement', 0xFF2196F3),
  validated('validated', 'Validé', 0xFF4CAF50),
  rejected('rejected', 'Rejeté', 0xFFF44336),
  archived('archived', 'Archivé', 0xFF9E9E9E);

  final String value;
  final String label;
  final int colorValue;

  const DocumentStatus(this.value, this.label, this.colorValue);

  static DocumentStatus fromString(String value) {
    return DocumentStatus.values.firstWhere(
      (e) => e.value == value,
      orElse: () => DocumentStatus.pending,
    );
  }
}
