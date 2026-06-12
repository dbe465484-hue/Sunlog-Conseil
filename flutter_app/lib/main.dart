import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';

// Constants
import 'constants/app_colors.dart';
import 'constants/app_routes.dart';
import 'constants/firebase_constants.dart';

// Providers
import 'providers/auth_provider.dart';
import 'providers/theme_provider.dart';

// Screens - Auth
import 'screens/auth/login_screen.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/initial_setup_screen.dart';

// Screens - Client
import 'screens/client/dashboard_screen.dart';

// Screens - Admin
import 'screens/admin/dashboard_screen.dart';
import 'screens/admin/user_management_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialiser Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  // Configurer l'URL de la Realtime Database
  FirebaseDatabase.instance.databaseURL = FirebaseConstants.databaseUrl;
  
  runApp(const SunlogApp());
}

class SunlogApp extends StatelessWidget {
  const SunlogApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthProvider()..initialize(),
        ),
        ChangeNotifierProvider(
          create: (_) => ThemeProvider(),
        ),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, child) {
          return MaterialApp(
            title: 'Sunlog Conseil',
            debugShowCheckedModeBanner: false,
            
            // Thèmes
            theme: ThemeProvider.lightTheme,
            darkTheme: ThemeProvider.darkTheme,
            themeMode: themeProvider.themeMode,
            
            // Routes
            initialRoute: AppRoutes.login,
            routes: {
              AppRoutes.login: (context) => const LoginScreen(),
              AppRoutes.forgotPassword: (context) => const ForgotPasswordScreen(),
              AppRoutes.clientDashboard: (context) => const ClientDashboardScreen(),
              AppRoutes.adminDashboard: (context) => const AdminDashboardScreen(),
              AppRoutes.adminUsers: (context) => const UserManagementScreen(),
              '/setup': (context) => const InitialSetupScreen(),
            },
            
            // Écran initial basé sur l'état d'authentification
            home: const AuthWrapper(),
          );
        },
      ),
    );
  }
}

/// Wrapper d'authentification pour rediriger selon l'état
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, child) {
        // État de chargement initial
        if (authProvider.state == AuthState.initial || 
            authProvider.state == AuthState.loading) {
          return Scaffold(
            backgroundColor: AppColors.background,
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Logo
                  Image.asset(
                    'assets/Sunlog Conseil icon.png',
                    width: 100,
                    height: 100,
                    errorBuilder: (context, error, stackTrace) {
                      return const Icon(
                        Icons.business,
                        size: 80,
                        color: AppColors.primary,
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  const CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Chargement...',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        // Utilisateur authentifié
        if (authProvider.isAuthenticated && authProvider.currentUser != null) {
          // Rediriger selon le rôle
          if (authProvider.isAdmin) {
            return const AdminDashboardScreen();
          } else {
            return const ClientDashboardScreen();
          }
        }

        // Non authentifié - afficher login
        return const LoginScreen();
      },
    );
  }
}
