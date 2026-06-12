import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_routes.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';

/// Écran Paramètres pour l'administrateur
class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  bool _notificationsEnabled = true;
  bool _emailNotifications = true;
  bool _autoBackup = true;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  void _loadPreferences() {
    final user = Provider.of<AuthProvider>(context, listen: false).currentUser;
    if (user != null) {
      setState(() {
        _notificationsEnabled = user.preferences.notificationsEnabled;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, child) {
        final user = authProvider.currentUser;
        
        return Scaffold(
          appBar: AppBar(
            backgroundColor: AppColors.secondary,
            elevation: 0,
            title: const Text('Paramètres', style: TextStyle(color: Colors.white)),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Profil Admin
                _buildSection(
                  title: 'Mon Profil',
                  icon: Icons.person,
                  children: [
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.secondary.withAlpha(50),
                        child: Text(
                          user?.fullName.isNotEmpty == true 
                              ? user!.fullName[0].toUpperCase() 
                              : 'A',
                          style: const TextStyle(
                            color: AppColors.secondary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Text(
                        user?.fullName ?? 'Administrateur',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(user?.email ?? ''),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _showEditProfileDialog(user),
                    ),
                  ],
                ),
                
                const SizedBox(height: 16),
                
                // Section Notifications
                _buildSection(
                  title: 'Notifications',
                  icon: Icons.notifications,
                  children: [
                    _buildSwitchTile(
                      title: 'Notifications push',
                      subtitle: 'Recevoir des alertes en temps réel',
                      value: _notificationsEnabled,
                      onChanged: (value) {
                        setState(() => _notificationsEnabled = value);
                      },
                    ),
                    const Divider(height: 1),
                    _buildSwitchTile(
                      title: 'Notifications par email',
                      subtitle: 'Recevoir un récapitulatif par email',
                      value: _emailNotifications,
                      onChanged: (value) {
                        setState(() => _emailNotifications = value);
                      },
                    ),
                  ],
                ),
                
                const SizedBox(height: 16),
                
                // Section Sécurité
                _buildSection(
                  title: 'Sécurité',
                  icon: Icons.security,
                  children: [
                    _buildActionTile(
                      title: 'Modifier le mot de passe',
                      subtitle: 'Changer votre mot de passe administrateur',
                      icon: Icons.lock,
                      onTap: () => _showChangePasswordDialog(),
                    ),
                    const Divider(height: 1),
                    _buildActionTile(
                      title: 'Sessions actives',
                      subtitle: 'Gérer les appareils connectés',
                      icon: Icons.devices,
                      onTap: () => _showSessionsDialog(),
                    ),
                  ],
                ),
                
                const SizedBox(height: 16),
                
                // Section Sauvegarde
                _buildSection(
                  title: 'Données',
                  icon: Icons.storage,
                  children: [
                    _buildSwitchTile(
                      title: 'Sauvegarde automatique',
                      subtitle: 'Sauvegarder les données quotidiennement',
                      value: _autoBackup,
                      onChanged: (value) {
                        setState(() => _autoBackup = value);
                      },
                    ),
                    const Divider(height: 1),
                    _buildActionTile(
                      title: 'Exporter les données',
                      subtitle: 'Télécharger une copie des données',
                      icon: Icons.download,
                      onTap: () => _showExportDialog(),
                    ),
                  ],
                ),
                
                const SizedBox(height: 16),
                
                // Section Application
                _buildSection(
                  title: 'Application',
                  icon: Icons.settings,
                  children: [
                    Consumer<ThemeProvider>(
                      builder: (context, themeProvider, child) {
                        String themeText = 'Clair';
                        if (themeProvider.themeMode == ThemeMode.dark) {
                          themeText = 'Sombre';
                        } else if (themeProvider.themeMode == ThemeMode.system) {
                          themeText = 'Système';
                        }
                        return _buildActionTile(
                          title: 'Apparence',
                          subtitle: 'Thème: $themeText',
                          icon: themeProvider.isDarkMode ? Icons.dark_mode : Icons.light_mode,
                          onTap: () => _showThemeDialog(),
                        );
                      },
                    ),
                    const Divider(height: 1),
                    _buildActionTile(
                      title: 'Langue',
                      subtitle: 'Français',
                      icon: Icons.language,
                      showArrow: false,
                    ),
                  ],
                ),
                
                const SizedBox(height: 16),
                
                // Section À propos
                _buildSection(
                  title: 'À propos',
                  icon: Icons.info,
                  children: [
                    _buildActionTile(
                      title: 'Version',
                      subtitle: '1.0.0 (Admin)',
                      icon: Icons.apps,
                      showArrow: false,
                    ),
                    const Divider(height: 1),
                    _buildActionTile(
                      title: 'Licence',
                      subtitle: 'Sunlog Conseil © 2026',
                      icon: Icons.copyright,
                      showArrow: false,
                    ),
                    const Divider(height: 1),
                    _buildActionTile(
                      title: 'Documentation',
                      subtitle: 'Guide d\'administration',
                      icon: Icons.menu_book,
                      onTap: () => _showDocumentationDialog(),
                    ),
                  ],
                ),
                
                const SizedBox(height: 24),
                
                // Bouton déconnexion
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _showLogoutDialog(authProvider),
                    icon: const Icon(Icons.logout, color: AppColors.error),
                    label: const Text(
                      'Déconnexion',
                      style: TextStyle(color: AppColors.error),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: const BorderSide(color: AppColors.error),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                
                const SizedBox(height: 32),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSection({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(13),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withAlpha(25),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: AppColors.primary, size: 20),
                ),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          ...children,
        ],
      ),
    );
  }

  Widget _buildSwitchTile({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(
          fontSize: 12,
          color: AppColors.textSecondary,
        ),
      ),
      value: value,
      onChanged: onChanged,
      activeColor: AppColors.secondary,
    );
  }

  Widget _buildActionTile({
    required String title,
    required String subtitle,
    required IconData icon,
    VoidCallback? onTap,
    bool showArrow = true,
  }) {
    return ListTile(
      leading: Icon(icon, color: AppColors.textSecondary),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(
          fontSize: 12,
          color: AppColors.textSecondary,
        ),
      ),
      trailing: showArrow && onTap != null
          ? const Icon(Icons.chevron_right, color: AppColors.textSecondary)
          : null,
      onTap: onTap,
    );
  }

  void _showEditProfileDialog(dynamic user) {
    final nameController = TextEditingController(text: user?.fullName ?? '');
    final phoneController = TextEditingController(text: user?.phone ?? '');
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Modifier le profil'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'Nom complet',
                  prefixIcon: const Icon(Icons.person),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: phoneController,
                decoration: InputDecoration(
                  labelText: 'Téléphone',
                  prefixIcon: const Icon(Icons.phone),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              final authProvider = Provider.of<AuthProvider>(context, listen: false);
              await authProvider.updateProfile(
                fullName: nameController.text.trim(),
                phone: phoneController.text.trim().isEmpty ? null : phoneController.text.trim(),
              );
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Profil mis à jour'),
                    backgroundColor: AppColors.success,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.secondary),
            child: const Text('Enregistrer', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showChangePasswordDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Modifier le mot de passe'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Mot de passe actuel',
                  prefixIcon: const Icon(Icons.lock_outline),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Nouveau mot de passe',
                  prefixIcon: const Icon(Icons.lock),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Confirmer',
                  prefixIcon: const Icon(Icons.lock),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Fonctionnalité à venir'),
                  backgroundColor: AppColors.info,
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.secondary),
            child: const Text('Modifier', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showSessionsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Sessions actives'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.phone_android, color: AppColors.secondary),
              title: Text('Cet appareil'),
              subtitle: Text('Connecté maintenant'),
              trailing: Icon(Icons.check_circle, color: AppColors.success),
              contentPadding: EdgeInsets.zero,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  void _showExportDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Exporter les données'),
        content: const Text(
          'Cette fonctionnalité permet d\'exporter toutes les données de l\'application '
          'au format JSON ou CSV.\n\nCette fonctionnalité sera disponible prochainement.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  void _showThemeDialog() {
    final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.secondary.withAlpha(25),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.palette, color: AppColors.secondary),
            ),
            const SizedBox(width: 12),
            const Text('Apparence'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile<ThemeMode>(
              title: const Text('Thème clair'),
              secondary: const Icon(Icons.light_mode),
              value: ThemeMode.light,
              groupValue: themeProvider.themeMode,
              onChanged: (value) {
                themeProvider.setThemeMode(ThemeMode.light);
                Navigator.pop(context);
              },
            ),
            RadioListTile<ThemeMode>(
              title: const Text('Thème sombre'),
              secondary: const Icon(Icons.dark_mode),
              value: ThemeMode.dark,
              groupValue: themeProvider.themeMode,
              onChanged: (value) {
                themeProvider.setThemeMode(ThemeMode.dark);
                Navigator.pop(context);
              },
            ),
            RadioListTile<ThemeMode>(
              title: const Text('Système'),
              secondary: const Icon(Icons.settings_suggest),
              value: ThemeMode.system,
              groupValue: themeProvider.themeMode,
              onChanged: (value) {
                themeProvider.setThemeMode(ThemeMode.system);
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showDocumentationDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Documentation'),
        content: const SingleChildScrollView(
          child: Text(
            'Guide d\'administration Sunlog Conseil\n\n'
            '📋 Gestion des utilisateurs\n'
            '• Créer, modifier et supprimer des comptes clients\n'
            '• Gérer les abonnements (Basic/Premium)\n\n'
            '📁 Gestion des documents\n'
            '• Envoyer des documents aux clients\n'
            '• Gérer les documents reçus\n\n'
            '📊 Déclarations\n'
            '• Créer des déclarations fiscales et sociales\n'
            '• Suivre les échéances\n\n'
            'Support : admin@sunlogconseil.fr',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  void _showLogoutDialog(AuthProvider authProvider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Déconnexion'),
        content: const Text('Êtes-vous sûr de vouloir vous déconnecter ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await authProvider.signOut();
              if (mounted) {
                Navigator.pushReplacementNamed(context, AppRoutes.login);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Déconnexion'),
          ),
        ],
      ),
    );
  }
}
