import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';
import 'package:provider/provider.dart';
import 'package:universal_html/html.dart' as html;
import '../../constants/app_colors.dart';
import '../../models/declaration_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/declaration_service.dart';
import '../../utils/file_download_helper.dart';

/// Contenu de l'écran déclarations (sans Scaffold) - Peut être intégré dans le dashboard
class ClientDeclarationsScreenContent extends StatefulWidget {
  const ClientDeclarationsScreenContent({super.key});

  @override
  State<ClientDeclarationsScreenContent> createState() => _ClientDeclarationsScreenContentState();
}

class _ClientDeclarationsScreenContentState extends State<ClientDeclarationsScreenContent> {
  final DeclarationService _declarationService = DeclarationService();
  final TextEditingController _searchController = TextEditingController();
  
  List<DeclarationModel> _declarations = [];
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadDeclarations();
  }

  Future<void> _loadDeclarations() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.currentUser;
    
    print('🔄 [ClientDeclarationsScreen] _loadDeclarations() appelé');
    print('   ├─ user: ${user?.uid}');
    
    if (user == null) {
      print('   └─ ❌ User est null!');
      return;
    }

    setState(() => _isLoading = true);
    try {
      final declarations = await _declarationService.getUserDeclarations(user.uid);
      print('   ├─ ${declarations.length} déclarations reçues');
      setState(() {
        _declarations = declarations;
        _isLoading = false;
      });
      print('   └─ ✅ Chargement terminé');
    } catch (e) {
      print('   └─ ❌ Erreur: $e');
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<DeclarationModel> get _filteredDeclarations {
    if (_searchQuery.isEmpty) return _declarations;
    
    final query = _searchQuery.toLowerCase();
    return _declarations.where((d) =>
      d.type.label.toLowerCase().contains(query) ||
      d.period.toLowerCase().contains(query) ||
      d.status.label.toLowerCase().contains(query) ||
      (d.notes?.toLowerCase().contains(query) ?? false)
    ).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildStats(),
        _buildSearchBar(),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _filteredDeclarations.isEmpty
                  ? _buildEmptyState()
                  : RefreshIndicator(
                      onRefresh: _loadDeclarations,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _filteredDeclarations.length,
                        itemBuilder: (context, index) {
                          return _buildDeclarationCard(_filteredDeclarations[index]);
                        },
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _buildStats() {
    final theme = Theme.of(context);
    final pending = _declarations.where((d) => d.status == DeclarationStatus.pending).length;
    final inProgress = _declarations.where((d) => d.status == DeclarationStatus.inProgress).length;
    final completed = _declarations.where((d) => d.status == DeclarationStatus.completed).length;
    final overdue = _declarations.where((d) => d.isOverdue).length;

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
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatItem('En attente', pending, Colors.orange),
              _buildStatItem('En cours', inProgress, Colors.blue),
              _buildStatItem('Terminées', completed, AppColors.success),
              _buildStatItem('En retard', overdue, AppColors.error),
            ],
          ),
          if (_declarations.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            _buildNextDueInfo(),
          ],
        ],
      ),
    );
  }

  Widget _buildNextDueInfo() {
    final upcoming = _declarations
        .where((d) => d.status != DeclarationStatus.completed && 
                     d.status != DeclarationStatus.submitted)
        .toList();
    
    if (upcoming.isEmpty) {
      return const Text(
        '✅ Toutes vos déclarations sont à jour',
        style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w500),
      );
    }

    upcoming.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final next = upcoming.first;
    final days = next.daysUntilDue;
    
    Color color;
    String message;
    if (days < 0) {
      color = AppColors.error;
      message = '⚠️ ${next.type.label} ${next.period} en retard de ${-days} jour(s)';
    } else if (days == 0) {
      color = AppColors.error;
      message = '⚠️ ${next.type.label} ${next.period} à déposer aujourd\'hui !';
    } else if (days <= 7) {
      color = Colors.orange;
      message = '📅 ${next.type.label} ${next.period} dans $days jour(s)';
    } else {
      color = AppColors.textSecondary;
      message = '📅 Prochaine échéance: ${next.type.label} ${next.period}';
    }

    return Text(
      message,
      style: TextStyle(color: color, fontWeight: FontWeight.w500),
      textAlign: TextAlign.center,
    );
  }

  Widget _buildStatItem(String label, int count, Color color) {
    return Column(
      children: [
        Text(
          '$count',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Rechercher par type, période, statut...',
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
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.primary),
          ),
          filled: true,
          fillColor: Theme.of(context).cardColor,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
        onChanged: (value) {
          setState(() => _searchQuery = value);
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.description_outlined,
            size: 80,
            color: AppColors.textSecondary.withAlpha(100),
          ),
          const SizedBox(height: 16),
          Text(
            'Aucune déclaration',
            style: TextStyle(
              fontSize: 18,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Vos déclarations fiscales apparaîtront ici',
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildDeclarationCard(DeclarationModel declaration) {
    final theme = Theme.of(context);
    final isOverdue = declaration.isOverdue;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: isOverdue
            ? Border.all(color: AppColors.error, width: 2)
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(13),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: isOverdue 
                ? AppColors.error.withAlpha(25) 
                : AppColors.primary.withAlpha(25),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: Text(
              declaration.type.icon,
              style: const TextStyle(fontSize: 24),
            ),
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                '${declaration.type.label} - ${declaration.period}',
                style: const TextStyle(fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            _buildStatusBadge(declaration.status, isOverdue),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.calendar_today,
                  size: 14,
                  color: isOverdue ? AppColors.error : AppColors.textSecondary,
                ),
                const SizedBox(width: 4),
                Text(
                  'Échéance: ${_formatDate(declaration.dueDate)}',
                  style: TextStyle(
                    fontSize: 12, 
                    color: isOverdue ? AppColors.error : AppColors.textSecondary,
                    fontWeight: isOverdue ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                if (declaration.amount != null) ...[
                  const SizedBox(width: 12),
                  Text(
                    declaration.formattedAmount,
                    style: TextStyle(
                      fontSize: 12, 
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
            if (declaration.notes != null) ...[
              const SizedBox(height: 4),
              Text(
                declaration.notes!,
                style: TextStyle(
                  fontSize: 12, 
                  color: AppColors.textSecondary,
                  fontStyle: FontStyle.italic,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            if (declaration.adminComment != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.info.withAlpha(20),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.message, size: 14, color: AppColors.info),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        declaration.adminComment!,
                        style: const TextStyle(fontSize: 12, color: AppColors.info),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        trailing: declaration.hasFile
            ? IconButton(
                icon: const Icon(
                  Icons.download,
                  color: AppColors.primary,
                ),
                onPressed: () => _downloadDeclaration(declaration),
                tooltip: 'Télécharger le fichier',
              )
            : null,
        onTap: () => _showDeclarationDetails(declaration),
      ),
    );
  }

  Widget _buildStatusBadge(DeclarationStatus status, bool isOverdue) {
    final displayStatus = isOverdue ? DeclarationStatus.overdue : status;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Color(displayStatus.colorValue).withAlpha(25),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        displayStatus.label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: Color(displayStatus.colorValue),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  void _showDeclarationDetails(DeclarationModel declaration) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Text(declaration.type.icon, style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    declaration.type.label,
                    style: const TextStyle(fontSize: 16),
                  ),
                  Text(
                    declaration.period,
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('Type', declaration.type.description),
              _buildDetailRow('Période', declaration.period),
              _buildDetailRow('Échéance', _formatDate(declaration.dueDate)),
              _buildDetailRow('Statut', declaration.isOverdue ? 'En retard' : declaration.status.label),
              if (declaration.amount != null)
                _buildDetailRow('Montant', declaration.formattedAmount),
              if (declaration.reference != null)
                _buildDetailRow('Référence', declaration.reference!),
              if (declaration.notes != null)
                _buildDetailRow('Notes', declaration.notes!),
              if (declaration.adminComment != null)
                _buildDetailRow('Commentaire comptable', declaration.adminComment!),
              if (declaration.submittedAt != null)
                _buildDetailRow('Déposée le', _formatDate(declaration.submittedAt!)),
              if (declaration.processedAt != null)
                _buildDetailRow('Traitée le', _formatDate(declaration.processedAt!)),
              
              // Afficher les infos du fichier attaché
              if (declaration.hasFile && declaration.fileName != null) ...[
                const Divider(height: 24),
                Row(
                  children: [
                    Icon(Icons.attach_file, size: 20, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            declaration.fileName!,
                            style: const TextStyle(fontWeight: FontWeight.w500),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (declaration.fileSize != null)
                            Text(
                              '${(declaration.fileSize! / 1024).toStringAsFixed(1)} KB',
                              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        actions: [
          if (declaration.status == DeclarationStatus.completed || 
              declaration.status == DeclarationStatus.submitted)
            TextButton.icon(
              onPressed: () {
                Navigator.pop(context);
                _downloadDeclaration(declaration);
              },
              icon: Icon(declaration.hasFile ? Icons.download : Icons.description, size: 18),
              label: Text(declaration.hasFile ? 'Télécharger fichier' : 'Récapitulatif'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _downloadDeclaration(DeclarationModel declaration) async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Text(declaration.hasFile ? 'Téléchargement du fichier...' : 'Génération du récapitulatif...'),
            ],
          ),
          duration: const Duration(seconds: 30),
        ),
      );

      // Si la déclaration a un fichier attaché, le télécharger
      if (declaration.hasFile && declaration.fileName != null) {
        final data = await _declarationService.getFileData(declaration.id);
        
        if (data == null) {
          throw Exception('Fichier introuvable');
        }
        
        final fileName = declaration.fileName!;
        
        if (kIsWeb) {
          // Pour le web - télécharger avec html.Blob
          final mimeType = FileDownloadHelper.getMimeType(fileName);
          final blob = html.Blob([data], mimeType);
          final url = html.Url.createObjectUrlFromBlob(blob);
          
          final anchor = html.AnchorElement(href: url)
            ..setAttribute('download', fileName)
            ..style.display = 'none';
          html.document.body?.append(anchor);
          anchor.click();
          anchor.remove();
          html.Url.revokeObjectUrl(url);
          
          if (mounted) {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Fichier "$fileName" téléchargé'),
                backgroundColor: AppColors.success,
              ),
            );
          }
        } else {
          // Pour mobile
          final directory = await getApplicationDocumentsDirectory();
          final file = File('${directory.path}/$fileName');
          await file.writeAsBytes(data);
          
          if (mounted) {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Fichier sauvegardé: $fileName'),
                backgroundColor: AppColors.success,
                action: SnackBarAction(
                  label: 'Ouvrir',
                  textColor: Colors.white,
                  onPressed: () {
                    OpenFile.open(file.path);
                  },
                ),
              ),
            );
          }
        }
      } else {
        // Pas de fichier attaché, générer le récapitulatif
        final content = _generateDeclarationContent(declaration);
        final fileName = 'declaration_${declaration.type.label.replaceAll(' ', '_')}_${declaration.period.replaceAll(' ', '_')}.txt';
        
        // Convertir en bytes
        final bytes = content.codeUnits;

        if (kIsWeb) {
          // Pour le web - télécharger avec html.Blob
          final blob = html.Blob([bytes], 'text/plain');
          final url = html.Url.createObjectUrlFromBlob(blob);
          
          final anchor = html.AnchorElement(href: url)
            ..setAttribute('download', fileName)
            ..style.display = 'none';
          html.document.body?.append(anchor);
          anchor.click();
          anchor.remove();
          html.Url.revokeObjectUrl(url);
          
          if (mounted) {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Récapitulatif "$fileName" téléchargé'),
                backgroundColor: AppColors.success,
              ),
            );
          }
        } else {
          // Pour mobile
          final directory = await getApplicationDocumentsDirectory();
          final file = File('${directory.path}/$fileName');
          await file.writeAsString(content);
          
          if (mounted) {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Récapitulatif sauvegardé: $fileName'),
                backgroundColor: AppColors.success,
                action: SnackBarAction(
                  label: 'Ouvrir',
                  textColor: Colors.white,
                  onPressed: () {
                    OpenFile.open(file.path);
                  },
                ),
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  String _generateDeclarationContent(DeclarationModel declaration) {
    final buffer = StringBuffer();
    buffer.writeln('═══════════════════════════════════════════════════════════');
    buffer.writeln('                    RÉCAPITULATIF DÉCLARATION');
    buffer.writeln('                       Sunlog Conseil');
    buffer.writeln('═══════════════════════════════════════════════════════════');
    buffer.writeln();
    buffer.writeln('INFORMATIONS GÉNÉRALES');
    buffer.writeln('───────────────────────────────────────────────────────────');
    buffer.writeln('Type de déclaration : ${declaration.type.icon} ${declaration.type.label}');
    buffer.writeln('Période             : ${declaration.period}');
    buffer.writeln('Date limite         : ${declaration.dueDate.day}/${declaration.dueDate.month}/${declaration.dueDate.year}');
    buffer.writeln('Statut              : ${declaration.status.label}');
    buffer.writeln();
    buffer.writeln('ENTREPRISE');
    buffer.writeln('───────────────────────────────────────────────────────────');
    buffer.writeln('Nom entreprise      : ${declaration.companyName}');
    buffer.writeln('Responsable         : ${declaration.userName}');
    buffer.writeln();
    
    if (declaration.amount != null || declaration.reference != null) {
      buffer.writeln('DÉTAILS FINANCIERS');
      buffer.writeln('───────────────────────────────────────────────────────────');
      if (declaration.amount != null) {
        buffer.writeln('Montant             : ${declaration.amount!.toStringAsFixed(2)} €');
      }
      if (declaration.reference != null) {
        buffer.writeln('Référence           : ${declaration.reference}');
      }
      buffer.writeln();
    }
    
    if (declaration.notes != null && declaration.notes!.isNotEmpty) {
      buffer.writeln('NOTES');
      buffer.writeln('───────────────────────────────────────────────────────────');
      buffer.writeln(declaration.notes);
      buffer.writeln();
    }
    
    if (declaration.adminComment != null && declaration.adminComment!.isNotEmpty) {
      buffer.writeln('COMMENTAIRE ADMINISTRATEUR');
      buffer.writeln('───────────────────────────────────────────────────────────');
      buffer.writeln(declaration.adminComment);
      buffer.writeln();
    }
    
    buffer.writeln('HISTORIQUE');
    buffer.writeln('───────────────────────────────────────────────────────────');
    buffer.writeln('Créé le             : ${declaration.createdAt.day}/${declaration.createdAt.month}/${declaration.createdAt.year}');
    if (declaration.submittedAt != null) {
      buffer.writeln('Soumis le           : ${declaration.submittedAt!.day}/${declaration.submittedAt!.month}/${declaration.submittedAt!.year}');
    }
    if (declaration.processedAt != null) {
      buffer.writeln('Traité le           : ${declaration.processedAt!.day}/${declaration.processedAt!.month}/${declaration.processedAt!.year}');
      if (declaration.processedBy != null) {
        buffer.writeln('Traité par          : ${declaration.processedBy}');
      }
    }
    buffer.writeln();
    buffer.writeln('═══════════════════════════════════════════════════════════');
    buffer.writeln('Document généré le ${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year} à ${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}');
    buffer.writeln('© Sunlog Conseil - Cabinet Comptable');
    buffer.writeln('═══════════════════════════════════════════════════════════');
    
    return buffer.toString();
  }
}
