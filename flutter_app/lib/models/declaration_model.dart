/// Modèle de déclaration fiscale/sociale pour Sunlog Conseil
class DeclarationModel {
  final String id;
  final String userId;
  final String userName;
  final String companyName;
  final DeclarationType type;
  final String period; // ex: "Janvier 2026", "T1 2026", "2025"
  final DateTime dueDate; // Date limite
  final DeclarationStatus status;
  final double? amount; // Montant à payer (si applicable)
  final String? reference; // Numéro de référence
  final String? notes; // Notes additionnelles
  final String? adminComment;
  final DateTime createdAt;
  final DateTime? submittedAt;
  final DateTime? processedAt;
  final String? processedBy;
  // Champs pour les fichiers attachés
  final String? fileName; // Nom du fichier original
  final String? fileType; // Extension du fichier
  final int? fileSize; // Taille en bytes
  final bool hasFile; // Indique si un fichier est attaché

  DeclarationModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.companyName,
    required this.type,
    required this.period,
    required this.dueDate,
    this.status = DeclarationStatus.pending,
    this.amount,
    this.reference,
    this.notes,
    this.adminComment,
    required this.createdAt,
    this.submittedAt,
    this.processedAt,
    this.processedBy,
    this.fileName,
    this.fileType,
    this.fileSize,
    this.hasFile = false,
  });

  /// Créer depuis Map (Firebase)
  factory DeclarationModel.fromMap(Map<dynamic, dynamic> map, String id) {
    return DeclarationModel(
      id: id,
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? '',
      companyName: map['companyName'] ?? '',
      type: DeclarationType.fromString(map['type'] ?? 'tva'),
      period: map['period'] ?? '',
      dueDate: DateTime.fromMillisecondsSinceEpoch(map['dueDate'] ?? 0),
      status: DeclarationStatus.fromString(map['status'] ?? 'pending'),
      amount: map['amount']?.toDouble(),
      reference: map['reference'],
      notes: map['notes'],
      adminComment: map['adminComment'],
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] ?? 0),
      submittedAt: map['submittedAt'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(map['submittedAt']) 
          : null,
      processedAt: map['processedAt'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(map['processedAt']) 
          : null,
      processedBy: map['processedBy'],
      fileName: map['fileName'],
      fileType: map['fileType'],
      fileSize: map['fileSize'],
      hasFile: map['hasFile'] ?? false,
    );
  }

  /// Convertir en Map
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userName': userName,
      'companyName': companyName,
      'type': type.value,
      'period': period,
      'dueDate': dueDate.millisecondsSinceEpoch,
      'status': status.value,
      'amount': amount,
      'reference': reference,
      'notes': notes,
      'adminComment': adminComment,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'submittedAt': submittedAt?.millisecondsSinceEpoch,
      'processedAt': processedAt?.millisecondsSinceEpoch,
      'processedBy': processedBy,
      'fileName': fileName,
      'fileType': fileType,
      'fileSize': fileSize,
      'hasFile': hasFile,
    };
  }

  /// Copier avec modifications
  DeclarationModel copyWith({
    DeclarationStatus? status,
    double? amount,
    String? reference,
    String? adminComment,
    DateTime? submittedAt,
    DateTime? processedAt,
    String? processedBy,
    String? fileName,
    String? fileType,
    int? fileSize,
    bool? hasFile,
  }) {
    return DeclarationModel(
      id: id,
      userId: userId,
      userName: userName,
      companyName: companyName,
      type: type,
      period: period,
      dueDate: dueDate,
      status: status ?? this.status,
      amount: amount ?? this.amount,
      reference: reference ?? this.reference,
      notes: notes,
      adminComment: adminComment ?? this.adminComment,
      createdAt: createdAt,
      submittedAt: submittedAt ?? this.submittedAt,
      processedAt: processedAt ?? this.processedAt,
      processedBy: processedBy ?? this.processedBy,
      fileName: fileName ?? this.fileName,
      fileType: fileType ?? this.fileType,
      fileSize: fileSize ?? this.fileSize,
      hasFile: hasFile ?? this.hasFile,
    );
  }

  /// Vérifier si la déclaration est en retard
  bool get isOverdue => dueDate.isBefore(DateTime.now()) && 
      status != DeclarationStatus.submitted && 
      status != DeclarationStatus.completed;

  /// Jours restants avant échéance
  int get daysUntilDue => dueDate.difference(DateTime.now()).inDays;

  /// Montant formaté
  String get formattedAmount => amount != null 
      ? '${amount!.toStringAsFixed(2)} €' 
      : '-';

  @override
  String toString() {
    return 'DeclarationModel(id: $id, type: ${type.label}, period: $period, status: ${status.label})';
  }
}

/// Types de déclarations
enum DeclarationType {
  tva('tva', 'TVA', '📊', 'Taxe sur la Valeur Ajoutée'),
  urssaf('urssaf', 'URSSAF', '🏢', 'Cotisations sociales'),
  impotSociete('impot_societe', 'IS', '🏛️', 'Impôt sur les Sociétés'),
  impotRevenu('impot_revenu', 'IR', '💰', 'Impôt sur le Revenu'),
  cfe('cfe', 'CFE', '🏭', 'Cotisation Foncière des Entreprises'),
  cvae('cvae', 'CVAE', '📈', 'Cotisation sur la Valeur Ajoutée'),
  das2('das2', 'DAS2', '📝', 'Déclaration des honoraires'),
  bilan('bilan', 'Bilan', '📚', 'Bilan annuel'),
  liasse('liasse', 'Liasse fiscale', '📋', 'Liasse fiscale'),
  other('other', 'Autre', '📁', 'Autre déclaration');

  final String value;
  final String label;
  final String icon;
  final String description;

  const DeclarationType(this.value, this.label, this.icon, this.description);

  static DeclarationType fromString(String value) {
    return DeclarationType.values.firstWhere(
      (e) => e.value == value,
      orElse: () => DeclarationType.other,
    );
  }
}

/// Statuts de déclaration
enum DeclarationStatus {
  pending('pending', 'En attente', 0xFFFFA500),
  inProgress('in_progress', 'En cours', 0xFF2196F3),
  submitted('submitted', 'Déposée', 0xFF9C27B0),
  completed('completed', 'Terminée', 0xFF4CAF50),
  overdue('overdue', 'En retard', 0xFFF44336);

  final String value;
  final String label;
  final int colorValue;

  const DeclarationStatus(this.value, this.label, this.colorValue);

  static DeclarationStatus fromString(String value) {
    return DeclarationStatus.values.firstWhere(
      (e) => e.value == value,
      orElse: () => DeclarationStatus.pending,
    );
  }
}
