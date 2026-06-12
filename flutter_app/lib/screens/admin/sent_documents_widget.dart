import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';
import 'package:universal_html/html.dart' as html;
import '../../constants/app_colors.dart';
import '../../models/sent_document_model.dart';
import '../../models/user_model.dart';
import '../../services/sent_document_service.dart';
import '../../services/firebase_database_service.dart';
import '../../utils/file_download_helper.dart';

/// Widget pour gérer les documents envoyés par l'admin aux clients
class AdminSentDocumentsWidget extends StatefulWidget {
  final Function(VoidCallback) onSendCallbackReady;
  final VoidCallback? onDocumentSent;
  
  const AdminSentDocumentsWidget({
    super.key,
    required this.onSendCallbackReady,
    this.onDocumentSent,
  });

  @override
  AdminSentDocumentsWidgetState createState() => AdminSentDocumentsWidgetState();
}

class AdminSentDocumentsWidgetState extends State<AdminSentDocumentsWidget> {
  final SentDocumentService _sentDocumentService = SentDocumentService();
  final FirebaseDatabaseService _databaseService = FirebaseDatabaseService();
  final TextEditingController _searchController = TextEditingController();

  List<SentDocumentModel> _sentDocuments = [];
  List<UserModel> _allClients = [];
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadData();
    // Enregistrer le callback pour ouvrir le dialog depuis le parent
    widget.onSendCallbackReady(() => _showSendDocumentDialogInternal());
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final documents = await _sentDocumentService.getAllSentDocuments();
      final users = await _databaseService.getAllUsers();
      final clients = users.where((u) => !u.isAdmin).toList();
      setState(() {
        _sentDocuments = documents;
        _allClients = clients;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  List<SentDocumentModel> get _filteredDocuments {
    if (_searchQuery.isEmpty) return _sentDocuments;
    final query = _searchQuery.toLowerCase();
    return _sentDocuments.where((d) {
      return d.title.toLowerCase().contains(query) ||
             d.userName.toLowerCase().contains(query) ||
             d.companyName.toLowerCase().contains(query) ||
             d.category.label.toLowerCase().contains(query) ||
             d.fileName.toLowerCase().contains(query);
    }).toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // En-tête avec stats
        _buildStats(),
        
        // Barre de recherche
        _buildSearchBar(),
        
        // Liste
        Expanded(
          child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _filteredDocuments.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                  onRefresh: _loadData,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _filteredDocuments.length,
                    itemBuilder: (context, index) => _buildDocumentCard(_filteredDocuments[index]),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildStats() {
    final theme = Theme.of(context);
    final total = _sentDocuments.length;
    final unread = _sentDocuments.where((d) => !d.isRead).length;
    final read = total - unread;

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(13),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem('Total envoyés', total, AppColors.primary),
          _buildStatItem('Non lus', unread, Colors.orange),
          _buildStatItem('Lus', read, AppColors.success),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, int count, Color color) {
    return Column(
      children: [
        Text(
          '$count',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color),
        ),
        Text(label, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      ],
    );
  }

  Widget _buildSearchBar() {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: TextField(
        controller: _searchController,
        onChanged: (value) => setState(() => _searchQuery = value),
        decoration: InputDecoration(
          hintText: 'Rechercher par titre, client, catégorie...',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
              )
            : null,
          filled: true,
          fillColor: theme.cardColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.divider),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.divider),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.primary, width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.send_outlined, size: 80, color: AppColors.textSecondary.withAlpha(100)),
          const SizedBox(height: 16),
          const Text(
            'Aucun document envoyé',
            style: TextStyle(fontSize: 18, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),
          const Text(
            'Appuyez sur + pour envoyer un document',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildDocumentCard(SentDocumentModel doc) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () => _showDocumentDetails(doc),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // Icône fichier
              Container(
                width: 45,
                height: 45,
                decoration: BoxDecoration(
                  color: AppColors.primary.withAlpha(25),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(child: Text(doc.fileIcon, style: const TextStyle(fontSize: 22))),
              ),
              const SizedBox(width: 12),
              
              // Infos
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doc.title,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(Icons.person_outline, size: 12, color: AppColors.textSecondary),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${doc.userName} - ${doc.companyName}',
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.info.withAlpha(25),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '${doc.category.icon} ${doc.category.label}',
                            style: const TextStyle(fontSize: 10),
                          ),
                        ),
                        const SizedBox(width: 8),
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
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              
              // Actions rapides
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, size: 20),
                onSelected: (value) {
                  switch (value) {
                    case 'download':
                      _downloadDocument(doc);
                      break;
                    case 'edit':
                      _showEditDocumentDialog(doc);
                      break;
                    case 'delete':
                      _confirmDeleteDocument(doc);
                      break;
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'download',
                    child: Row(
                      children: [
                        Icon(Icons.download, size: 18, color: AppColors.primary),
                        SizedBox(width: 8),
                        Text('Télécharger'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit, size: 18, color: AppColors.info),
                        SizedBox(width: 8),
                        Text('Modifier'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete, size: 18, color: AppColors.error),
                        SizedBox(width: 8),
                        Text('Supprimer', style: TextStyle(color: AppColors.error)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDocumentDetails(SentDocumentModel doc) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Text(doc.fileIcon, style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 8),
            Expanded(child: Text(doc.title, style: const TextStyle(fontSize: 16), overflow: TextOverflow.ellipsis)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildInfoRow(Icons.business, 'Client', doc.companyName),
              _buildInfoRow(Icons.person, 'Contact', doc.userName),
              _buildInfoRow(Icons.category, 'Catégorie', '${doc.category.icon} ${doc.category.label}'),
              _buildInfoRow(Icons.insert_drive_file, 'Fichier', doc.fileName),
              _buildInfoRow(Icons.data_usage, 'Taille', doc.formattedSize),
              _buildInfoRow(Icons.calendar_today, 'Envoyé le', _formatDate(doc.sentAt)),
              _buildInfoRow(Icons.person_outline, 'Par', doc.sentBy),
              _buildInfoRow(
                doc.isRead ? Icons.visibility : Icons.visibility_off,
                'Statut',
                doc.isRead ? 'Lu le ${_formatDate(doc.readAt!)}' : 'Non lu',
              ),
              const Divider(height: 24),
              const Text('Description:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(doc.description, style: TextStyle(color: AppColors.textSecondary)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _confirmDeleteDocument(doc);
            },
            child: const Text('Supprimer', style: TextStyle(color: AppColors.error)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _showEditDocumentDialog(doc);
            },
            child: const Text('Modifier'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _downloadDocument(doc);
            },
            icon: const Icon(Icons.download, size: 18),
            label: const Text('Télécharger'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Text('$label: ', style: const TextStyle(fontWeight: FontWeight.w500)),
          Expanded(child: Text(value, style: TextStyle(color: AppColors.textSecondary))),
        ],
      ),
    );
  }

  void _confirmDeleteDocument(SentDocumentModel doc) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmer la suppression'),
        content: Text('Voulez-vous vraiment supprimer "${doc.title}" ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteDocument(doc);
            },
            child: const Text('Supprimer', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteDocument(SentDocumentModel doc) async {
    try {
      await _sentDocumentService.deleteSentDocument(doc.id);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Document supprimé'), backgroundColor: AppColors.success),
      );
      _loadData();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
      );
    }
  }

  /// Télécharger un document envoyé
  Future<void> _downloadDocument(SentDocumentModel doc) async {
    try {
      // Afficher un indicateur de chargement
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Téléchargement en cours...'),
                ],
              ),
            ),
          ),
        ),
      );

      // Récupérer les données du fichier
      final fileData = await _sentDocumentService.getFileData(doc.id);
      
      if (!mounted) return;
      Navigator.pop(context); // Fermer le dialog de chargement
      
      if (fileData == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Fichier non disponible'), backgroundColor: AppColors.error),
        );
        return;
      }

      // Décoder les données base64
      final bytes = base64Decode(fileData);
      final mimeType = FileDownloadHelper.getMimeType(doc.fileType);

      if (kIsWeb) {
        // Téléchargement pour le web
        final blob = html.Blob([bytes], mimeType);
        final url = html.Url.createObjectUrlFromBlob(blob);
        final anchor = html.AnchorElement(href: url)
          ..setAttribute('download', doc.fileName)
          ..style.display = 'none';
        anchor.click();
        html.Url.revokeObjectUrl(url);
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Document "${doc.fileName}" téléchargé'),
              backgroundColor: AppColors.success,
            ),
          );
        }
      } else {
        // Sauvegarder le fichier localement (Android/iOS)
        final directory = await getApplicationDocumentsDirectory();
        final filePath = '${directory.path}/${doc.fileName}';
        final file = File(filePath);
        await file.writeAsBytes(bytes);

        // Ouvrir le fichier
        final result = await OpenFile.open(filePath);
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Document "${doc.fileName}" téléchargé'),
              backgroundColor: AppColors.success,
              action: result.type != ResultType.done ? SnackBarAction(
                label: 'OK',
                textColor: Colors.white,
                onPressed: () {},
              ) : null,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // Fermer le dialog si erreur
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur téléchargement: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  void showSendDocumentDialog(BuildContext context) {
    _showSendDocumentDialogInternal();
  }

  void _showSendDocumentDialogInternal({SentDocumentModel? document}) {
    final isEditing = document != null;
    final titleController = TextEditingController(text: document?.title ?? '');
    final descriptionController = TextEditingController(text: document?.description ?? '');
    String? selectedUserId = document?.userId;
    SentDocumentCategory selectedCategory = document?.category ?? SentDocumentCategory.other;
    String? fileName = document?.fileName;
    String? fileData = document?.fileData;
    String? fileType = document?.fileType;
    int? fileSize = document?.fileSize;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text(isEditing ? 'Modifier le document' : 'Envoyer un document'),
            content: SingleChildScrollView(
              child: SizedBox(
                width: MediaQuery.of(context).size.width * 0.8,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Sélection client (pas modifiable si édition)
                    if (!isEditing) ...[
                      const Text('Client destinataire *', style: TextStyle(fontWeight: FontWeight.w500)),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: selectedUserId,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        ),
                        hint: const Text('Sélectionner un client'),
                        items: _allClients.map((client) => DropdownMenuItem(
                          value: client.uid,
                          child: Text('${client.fullName} - ${client.companyName}', overflow: TextOverflow.ellipsis),
                        )).toList(),
                        onChanged: (value) => setDialogState(() => selectedUserId = value),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Titre
                    const Text('Titre *', style: TextStyle(fontWeight: FontWeight.w500)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: titleController,
                      decoration: InputDecoration(
                        hintText: 'Ex: Bilan comptable 2024',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Catégorie
                    const Text('Catégorie *', style: TextStyle(fontWeight: FontWeight.w500)),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<SentDocumentCategory>(
                      value: selectedCategory,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      items: SentDocumentCategory.values.map((cat) => DropdownMenuItem(
                        value: cat,
                        child: Text('${cat.icon} ${cat.label}'),
                      )).toList(),
                      onChanged: (value) => setDialogState(() => selectedCategory = value!),
                    ),
                    const SizedBox(height: 16),

                    // Description
                    const Text('Description', style: TextStyle(fontWeight: FontWeight.w500)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: descriptionController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: 'Description du document...',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Fichier (obligatoire si création)
                    if (!isEditing) ...[
                      const Text('Fichier *', style: TextStyle(fontWeight: FontWeight.w500)),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: () async {
                          final result = await FilePicker.platform.pickFiles(
                            type: FileType.custom,
                            allowedExtensions: ['pdf', 'doc', 'docx', 'xls', 'xlsx', 'jpg', 'jpeg', 'png'],
                          );
                          if (result != null && result.files.isNotEmpty) {
                            final file = result.files.first;
                            String? data;
                            
                            if (kIsWeb) {
                              data = base64Encode(file.bytes!);
                            } else {
                              final bytes = await File(file.path!).readAsBytes();
                              data = base64Encode(bytes);
                            }
                            
                            setDialogState(() {
                              fileName = file.name;
                              fileData = data;
                              fileType = file.extension ?? '';
                              fileSize = file.size;
                            });
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.divider),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                fileName != null ? Icons.insert_drive_file : Icons.upload_file,
                                color: fileName != null ? AppColors.success : AppColors.textSecondary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  fileName ?? 'Sélectionner un fichier',
                                  style: TextStyle(
                                    color: fileName != null ? AppColors.textPrimary : AppColors.textSecondary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ] else ...[
                      // En mode édition, afficher le fichier actuel
                      const Text('Fichier', style: TextStyle(fontWeight: FontWeight.w500)),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Text(document.fileIcon, style: const TextStyle(fontSize: 20)),
                            const SizedBox(width: 8),
                            Expanded(child: Text(fileName ?? '', overflow: TextOverflow.ellipsis)),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Annuler'),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (titleController.text.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Veuillez saisir un titre')),
                    );
                    return;
                  }
                  
                  if (!isEditing) {
                    if (selectedUserId == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Veuillez sélectionner un client')),
                      );
                      return;
                    }
                    if (fileName == null || fileData == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Veuillez sélectionner un fichier')),
                      );
                      return;
                    }
                  }

                  Navigator.pop(context);

                  try {
                    if (isEditing) {
                      // Mise à jour avec paramètres nommés
                      await _sentDocumentService.updateSentDocument(
                        documentId: document.id,
                        title: titleController.text.trim(),
                        description: descriptionController.text.trim(),
                        category: selectedCategory,
                      );
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Document mis à jour'), backgroundColor: AppColors.success),
                        );
                      }
                    } else {
                      // Création avec paramètres nommés
                      final selectedClient = _allClients.firstWhere((c) => c.uid == selectedUserId);
                      await _sentDocumentService.createSentDocument(
                        userId: selectedUserId!,
                        userName: selectedClient.fullName,
                        companyName: selectedClient.companyName,
                        title: titleController.text.trim(),
                        description: descriptionController.text.trim(),
                        fileName: fileName!,
                        fileType: fileType ?? '',
                        fileSize: fileSize ?? 0,
                        fileData: fileData!,
                        category: selectedCategory,
                        sentBy: 'Admin',
                      );
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Document envoyé au client'), backgroundColor: AppColors.success),
                        );
                      }
                    }
                    await _loadData();
                    // Appeler le callback pour notifier le parent
                    widget.onDocumentSent?.call();
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
                      );
                    }
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                child: Text(
                  isEditing ? 'Modifier' : 'Envoyer',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showEditDocumentDialog(SentDocumentModel doc) {
    _showSendDocumentDialogInternal(document: doc);
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}
