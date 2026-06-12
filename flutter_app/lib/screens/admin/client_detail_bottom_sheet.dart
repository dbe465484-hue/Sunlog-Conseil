import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:universal_html/html.dart' as html;
import '../../constants/app_colors.dart';
import '../../models/user_model.dart';
import '../../models/document_model.dart';
import '../../models/declaration_model.dart';
import '../../models/sent_document_model.dart';
import '../../services/document_service.dart';
import '../../services/declaration_service.dart';
import '../../services/sent_document_service.dart';

/// Bottom Sheet de détail client avec les 3 sections
class ClientDetailBottomSheet extends StatefulWidget {
  final UserModel client;
  final VoidCallback onSendDocument;
  final VoidCallback onAddDeclaration;

  const ClientDetailBottomSheet({
    super.key,
    required this.client,
    required this.onSendDocument,
    required this.onAddDeclaration,
  });

  @override
  State<ClientDetailBottomSheet> createState() => _ClientDetailBottomSheetState();
}

class _ClientDetailBottomSheetState extends State<ClientDetailBottomSheet> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final DocumentService _documentService = DocumentService();
  final DeclarationService _declarationService = DeclarationService();
  final SentDocumentService _sentDocumentService = SentDocumentService();

  List<DocumentModel> _documentsRecus = [];
  List<SentDocumentModel> _documentsEnvoyes = [];
  List<DeclarationModel> _declarations = [];
  
  bool _isLoadingDocsRecus = true;
  bool _isLoadingDocsEnvoyes = true;
  bool _isLoadingDeclarations = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    await Future.wait([
      _loadDocumentsRecus(),
      _loadDocumentsEnvoyes(),
      _loadDeclarations(),
    ]);
  }

  Future<void> _loadDocumentsRecus() async {
    setState(() => _isLoadingDocsRecus = true);
    try {
      final docs = await _documentService.getUserDocuments(widget.client.uid);
      setState(() {
        _documentsRecus = docs;
        _isLoadingDocsRecus = false;
      });
    } catch (e) {
      setState(() => _isLoadingDocsRecus = false);
    }
  }

  Future<void> _loadDocumentsEnvoyes() async {
    setState(() => _isLoadingDocsEnvoyes = true);
    try {
      final docs = await _sentDocumentService.getUserSentDocuments(widget.client.uid);
      setState(() {
        _documentsEnvoyes = docs;
        _isLoadingDocsEnvoyes = false;
      });
    } catch (e) {
      setState(() => _isLoadingDocsEnvoyes = false);
    }
  }

  Future<void> _loadDeclarations() async {
    setState(() => _isLoadingDeclarations = true);
    try {
      final declarations = await _declarationService.getUserDeclarations(widget.client.uid);
      setState(() {
        _declarations = declarations;
        _isLoadingDeclarations = false;
      });
    } catch (e) {
      setState(() => _isLoadingDeclarations = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenHeight = MediaQuery.of(context).size.height;

    return Container(
      height: screenHeight * 0.85,
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // Handle
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          
          // En-tête client
          _buildClientHeader(),
          
          // TabBar
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: TabBar(
              controller: _tabController,
              labelColor: Colors.white,
              unselectedLabelColor: AppColors.primary,
              indicator: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              tabs: [
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.download, size: 16),
                      const SizedBox(width: 4),
                      Text('Reçus (${_documentsRecus.length})', style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.upload, size: 16),
                      const SizedBox(width: 4),
                      Text('Envoyés (${_documentsEnvoyes.length})', style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.assignment, size: 16),
                      const SizedBox(width: 4),
                      Text('Décl. (${_declarations.length})', style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 8),
          
          // TabBarView
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildDocumentsRecusTab(),
                _buildDocumentsEnvoyesTab(),
                _buildDeclarationsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClientHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          // Avatar
          CircleAvatar(
            radius: 30,
            backgroundColor: AppColors.primary.withOpacity(0.1),
            child: Text(
              widget.client.fullName.isNotEmpty ? widget.client.fullName[0].toUpperCase() : '?',
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 16),
          // Infos
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.client.fullName,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                Text(
                  widget.client.companyName,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
                ),
                Text(
                  widget.client.email,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          // Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: widget.client.isPremium ? AppColors.premium.withOpacity(0.1) : Colors.grey.withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              widget.client.isPremium ? '⭐ Premium' : 'Basic',
              style: TextStyle(
                color: widget.client.isPremium ? AppColors.premium : AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Tab Documents Reçus (envoyés par le client)
  Widget _buildDocumentsRecusTab() {
    if (_isLoadingDocsRecus) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_documentsRecus.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox_outlined, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text('Aucun document reçu', style: TextStyle(color: AppColors.textSecondary)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _documentsRecus.length,
      itemBuilder: (context, index) {
        final doc = _documentsRecus[index];
        return _buildDocumentRecuCard(doc);
      },
    );
  }

  Widget _buildDocumentRecuCard(DocumentModel doc) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: _getStatusColor(doc.status).withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(Icons.description, color: _getStatusColor(doc.status)),
        ),
        title: Text(doc.originalName, style: const TextStyle(fontWeight: FontWeight.w500)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(doc.category.label, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 4),
            _buildStatusBadge(doc.status),
          ],
        ),
        trailing: IconButton(
          icon: const Icon(Icons.download),
          onPressed: () => _downloadDocument(doc),
        ),
        isThreeLine: true,
      ),
    );
  }

  Color _getStatusColor(DocumentStatus status) {
    switch (status) {
      case DocumentStatus.pending:
        return Colors.orange;
      case DocumentStatus.processing:
        return Colors.blue;
      case DocumentStatus.validated:
        return AppColors.success;
      case DocumentStatus.rejected:
        return AppColors.error;
      case DocumentStatus.archived:
        return AppColors.textSecondary;
    }
  }

  Widget _buildStatusBadge(DocumentStatus status) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: _getStatusColor(status).withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status.label,
        style: TextStyle(fontSize: 10, color: _getStatusColor(status), fontWeight: FontWeight.w600),
      ),
    );
  }

  Future<void> _downloadDocument(DocumentModel doc) async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Téléchargement...'), duration: Duration(seconds: 1)),
      );
      
      // Ouvrir l'URL du document
      if (doc.fileUrl.isNotEmpty) {
        if (kIsWeb) {
          html.window.open(doc.fileUrl, '_blank');
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Ouverture de ${doc.originalName}...')),
          );
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
      );
    }
  }

  /// Tab Documents Envoyés (envoyés par l'admin au client)
  Widget _buildDocumentsEnvoyesTab() {
    return Stack(
      children: [
        if (_isLoadingDocsEnvoyes)
          const Center(child: CircularProgressIndicator())
        else if (_documentsEnvoyes.isEmpty)
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.outbox_outlined, size: 64, color: Colors.grey.shade300),
                const SizedBox(height: 16),
                Text('Aucun document envoyé', style: TextStyle(color: AppColors.textSecondary)),
              ],
            ),
          )
        else
          ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
            itemCount: _documentsEnvoyes.length,
            itemBuilder: (context, index) {
              final doc = _documentsEnvoyes[index];
              return _buildDocumentEnvoyeCard(doc);
            },
          ),
        
        // Bouton Envoyer
        Positioned(
          bottom: 16,
          left: 16,
          right: 16,
          child: ElevatedButton.icon(
            onPressed: widget.onSendDocument,
            icon: const Icon(Icons.send),
            label: const Text('Envoyer un document'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDocumentEnvoyeCard(SentDocumentModel doc) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: doc.isRead ? AppColors.success.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            Icons.description,
            color: doc.isRead ? AppColors.success : Colors.orange,
          ),
        ),
        title: Text(doc.fileName, style: const TextStyle(fontWeight: FontWeight.w500)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(doc.category.label, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  doc.isRead ? Icons.visibility : Icons.visibility_off,
                  size: 12,
                  color: doc.isRead ? AppColors.success : Colors.orange,
                ),
                const SizedBox(width: 4),
                Text(
                  doc.isRead ? 'Lu' : 'Non lu',
                  style: TextStyle(
                    fontSize: 10,
                    color: doc.isRead ? AppColors.success : Colors.orange,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
        trailing: Text(
          _formatDate(doc.sentAt),
          style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
        isThreeLine: true,
      ),
    );
  }

  /// Tab Déclarations
  Widget _buildDeclarationsTab() {
    return Stack(
      children: [
        if (_isLoadingDeclarations)
          const Center(child: CircularProgressIndicator())
        else if (_declarations.isEmpty)
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.assignment_outlined, size: 64, color: Colors.grey.shade300),
                const SizedBox(height: 16),
                Text('Aucune déclaration', style: TextStyle(color: AppColors.textSecondary)),
              ],
            ),
          )
        else
          ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
            itemCount: _declarations.length,
            itemBuilder: (context, index) {
              final decl = _declarations[index];
              return _buildDeclarationCard(decl);
            },
          ),
        
        // Bouton Ajouter
        Positioned(
          bottom: 16,
          left: 16,
          right: 16,
          child: ElevatedButton.icon(
            onPressed: widget.onAddDeclaration,
            icon: const Icon(Icons.add),
            label: const Text('Ajouter une déclaration'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDeclarationCard(DeclarationModel decl) {
    final statusColor = _getDeclarationStatusColor(decl.status);
    
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: statusColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(Icons.assignment, color: statusColor),
        ),
        title: Text(decl.type.label, style: const TextStyle(fontWeight: FontWeight.w500)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(decl.period, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 4),
            Row(
              children: [
                _buildDeclarationStatusBadge(decl.status),
                if (decl.isOverdue) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.error.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'En retard',
                      style: TextStyle(fontSize: 10, color: AppColors.error, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${decl.dueDate.day}/${decl.dueDate.month}/${decl.dueDate.year}',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
            if (decl.amount != null)
              Text(
                '${decl.amount!.toStringAsFixed(2)} €',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
          ],
        ),
        isThreeLine: true,
      ),
    );
  }

  Color _getDeclarationStatusColor(DeclarationStatus status) {
    switch (status) {
      case DeclarationStatus.pending:
        return Colors.orange;
      case DeclarationStatus.inProgress:
        return Colors.blue;
      case DeclarationStatus.completed:
        return AppColors.success;
      case DeclarationStatus.submitted:
        return AppColors.success;
      case DeclarationStatus.overdue:
        return AppColors.error;
    }
  }

  Widget _buildDeclarationStatusBadge(DeclarationStatus status) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: _getDeclarationStatusColor(status).withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          fontSize: 10,
          color: _getDeclarationStatusColor(status),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}
