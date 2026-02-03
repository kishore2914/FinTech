import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/foundation.dart';
import 'dart:io' as io;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';

import 'src/app_state.dart';
import 'src/routes.dart';
import 'src/utils/image_error_handler.dart';
import 'src/utils/app_colors.dart';
import 'src/providers/cart_provider.dart';
import 'src/locale_provider.dart';
import 'src/theme_provider.dart';
import 'src/l10n/app_localizations.dart';
import 'src/services/push_notification_service.dart';
import 'src/services/notification_popup_service.dart';
import 'src/screens/auth/forgot_reset_screens.dart';
import 'dart:async';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb && (io.Platform.isWindows || io.Platform.isLinux || io.Platform.isMacOS)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  // Initialize Supabase
  // IMPORTANT: Replace these with your actual Supabase project credentials
  // Get them from: Supabase Dashboard → Settings → API
  // If you see "Failed host lookup" errors, update these values with your project URL and anon key
  const supabaseUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: 'https://jkwsfjnlmcwusiycvglt.supabase.co');
  const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imprd3Nmam5sbWN3dXNpeWN2Z2x0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTY2MzcyMjYsImV4cCI6MjA3MjIxMzIyNn0.OLAzr9q0z-tvHl1jgPo5MYC6UFaPg2CtNE1iiui8X0M');
  
  if (supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty) {
    try {
      await Supabase.initialize(
        url: supabaseUrl,
        anonKey: supabaseAnonKey,
      );
      debugPrint('✅ Supabase initialized successfully');
      debugPrint('📍 Supabase URL: $supabaseUrl');
      
      // Listen for auth state changes (handles deep links for password reset)
      Supabase.instance.client.auth.onAuthStateChange.listen((data) {
        final AuthChangeEvent event = data.event;
        final Session? session = data.session;
        
        debugPrint('🔐 Auth state changed: $event');
        
        if (event == AuthChangeEvent.passwordRecovery && session != null) {
          debugPrint('✅ Password recovery session detected');
          debugPrint('📧 Access token: ${session.accessToken.substring(0, 20)}...');
          // The deep link handler will navigate to reset password screen
        }
      });
    } catch (e) {
      debugPrint('❌ Failed to initialize Supabase: $e');
      debugPrint('⚠️ App will continue but Supabase features may not work');
      // Don't throw - allow app to start even if Supabase fails
      // The app will show appropriate error messages when trying to use Supabase features
    }
  } else {
    debugPrint('⚠️ Supabase URL or API key is empty. Supabase features will not work.');
  }
  
  // Initialize image error handler to prevent mock URL errors
  ImageErrorHandler.initialize();
  
  // Initialize Firebase (optional - only if Firebase is configured)
  try {
    // Note: Firebase initialization requires google-services.json (Android) and GoogleService-Info.plist (iOS)
    // Uncomment the following lines after setting up Firebase:
    // await Firebase.initializeApp();
    // await PushNotificationService.initialize();
    debugPrint('ℹ️ Firebase push notifications: Configure Firebase to enable push notifications');
  } catch (e) {
    debugPrint('⚠️ Firebase not configured: $e');
    debugPrint('ℹ️ Push notifications will work with local notifications only');
  }
  
  runApp(const JewelFinanceApp());
}

class JewelFinanceApp extends StatefulWidget {
  const JewelFinanceApp({super.key});

  @override
  State<JewelFinanceApp> createState() => _JewelFinanceAppState();
}

class _JewelFinanceAppState extends State<JewelFinanceApp> {
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<AuthState>? _authStateSubscription;

  @override
  void initState() {
    super.initState();
    _setupDeepLinkHandler();
  }

  void _setupDeepLinkHandler() {
    // Check initial session state for password recovery
    _checkInitialRecoverySession();
    
    // Listen for auth state changes to handle password reset deep links
    // This listener will fire when the app opens via deep link
    _authStateSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      final AuthChangeEvent event = data.event;
      final Session? session = data.session;
      
      debugPrint('🔐 Auth state changed: $event');
      
      if (event == AuthChangeEvent.passwordRecovery) {
        _handlePasswordRecovery(session);
      } else if (event == AuthChangeEvent.signedIn) {
        // Only check for recovery session if it's explicitly a password recovery event
        // Don't check on normal sign-in - this causes false positives
        // Recovery sessions should only be detected via AuthChangeEvent.passwordRecovery
        debugPrint('🔍 Signed in event - skipping recovery check (only check on passwordRecovery event)');
      }
    });
  }

  void _checkInitialRecoverySession() {
    // Only check for recovery session if app was opened via deep link
    // Don't check on normal app startup - this causes false positives
    try {
      // Check if there's a pending deep link or if app was opened from a link
      // This should only be checked when there's explicit evidence of password reset flow
      // For now, skip this check on normal app startup
      debugPrint('🔍 Skipping initial recovery session check - only check on explicit password recovery events');
    } catch (e) {
      debugPrint('⚠️ Error checking initial session: $e');
    }
  }

  void _checkAndNavigateToResetPassword(Session? session) {
    if (session == null) return;
    
    // Only check for recovery session if there's explicit evidence
    // Don't check based on metadata alone - this causes false positives
    try {
      final user = session.user;
      
      // Only treat as recovery if there's an explicit recovery flag
      // Don't check for minimal profile or missing name - these can be normal users
      final hasRecoveryFlag = user.userMetadata?['recovery'] == true ||
                              user.appMetadata?['recovery'] == true;
      
      if (hasRecoveryFlag && navigatorKey.currentContext != null) {
        final context = navigatorKey.currentContext!;
        final currentRoute = ModalRoute.of(context)?.settings.name;
        // Only navigate if we're not already on the reset password screen
        if (currentRoute != Routes.resetPassword) {
          debugPrint('✅ Detected recovery session (explicit flag), navigating to reset password');
          _handlePasswordRecovery(session);
        }
      } else {
        debugPrint('🔍 No explicit recovery flag found - not routing to reset password');
      }
    } catch (e) {
      debugPrint('⚠️ Error checking recovery session: $e');
    }
  }

  void _handlePasswordRecovery(Session? session) {
    if (session != null) {
      debugPrint('✅ Password recovery session detected');
      debugPrint('📧 Access token received');
      
      // Navigate to reset password screen with the access token
      // Use a small delay to ensure navigator is ready
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (navigatorKey.currentContext != null) {
          Navigator.of(navigatorKey.currentContext!).pushNamedAndRemoveUntil(
            Routes.resetPassword,
            (route) => route.settings.name == Routes.splash,
            arguments: {
              'access_token': session.accessToken,
              'type': 'recovery',
            },
          );
        }
      });
    } else {
      // Session is null - token might be expired
      debugPrint('⚠️ Password recovery event but no session - token may be expired');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (navigatorKey.currentContext != null) {
          // Navigate to forgot password screen with error message
          Navigator.of(navigatorKey.currentContext!).pushNamedAndRemoveUntil(
            Routes.forgotPassword,
            (route) => route.settings.name == Routes.splash,
          );
          
          // Show error message after navigation
          Future.delayed(const Duration(milliseconds: 500), () {
            if (navigatorKey.currentContext != null) {
              ScaffoldMessenger.of(navigatorKey.currentContext!).showSnackBar(
                const SnackBar(
                  content: Text(
                    '⚠️ This password reset link has expired. Please request a new one.',
                  ),
                  backgroundColor: Colors.orange,
                  duration: Duration(seconds: 5),
                ),
              );
            }
          });
        }
      });
    }
  }

  Route<dynamic> _handleUnknownRouteAsPasswordReset(RouteSettings settings) {
    // Last resort: Check Supabase session for password recovery
    // Only check if route name suggests password reset
    try {
      final routeName = settings.name ?? '';
      if (routeName.contains('reset') || routeName.contains('password')) {
        final client = Supabase.instance.client;
        final session = client.auth.currentSession;
        
        if (session != null) {
          debugPrint('🔍 Unknown route with password reset keywords - checking for recovery session...');
          final user = session.user;
          // Only check for explicit recovery flag - don't use heuristics
          final hasRecoveryFlag = user.userMetadata?['recovery'] == true || 
                                 user.appMetadata?['recovery'] == true;
          
          if (hasRecoveryFlag) {
            debugPrint('✅ Recovery session found in unknown route handler (explicit flag)');
            return MaterialPageRoute(
              builder: (_) => ResetPasswordScreen(
                accessToken: session.accessToken,
                type: 'recovery',
              ),
              settings: settings,
            );
          }
        }
      }
    } catch (e) {
      debugPrint('⚠️ Error in unknown route handler: $e');
    }
    
    // Fallback to error page
    return MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(
          title: const Text('Error'),
          backgroundColor: AppColors.primary,
          foregroundColor: const Color(0xFFFFFFFF),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error_outline, size: 64, color: Colors.red.shade400),
                const SizedBox(height: 16),
                const Text('Route not found', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('The requested page could not be found.', style: TextStyle(fontSize: 14, color: Colors.grey.shade600)),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(_).pushNamedAndRemoveUntil(Routes.splash, (route) => false);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: const Color(0xFFFFFFFF),
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                  ),
                  child: const Text('Go to Home'),
                ),
              ],
            ),
          ),
        ),
      ),
      settings: settings,
    );
  }

  @override
  void dispose() {
    _authStateSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Initialize notification popup service with navigator key
    NotificationPopupService.initialize(navigatorKey);
    
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppState()),
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => LocaleProvider()..load()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()..load()),
      ],
      child: Consumer<LocaleProvider>(
        builder: (context, localeProvider, _) {
          return Consumer<ThemeProvider>(
            builder: (context, themeProvider, _) => MaterialApp(
          navigatorKey: navigatorKey,
          title: 'SAANVIQ',
          debugShowCheckedModeBanner: false,
          initialRoute: Routes.splash,
          locale: localeProvider.locale,
          supportedLocales: const [
            Locale('en'), Locale('hi'), Locale('bn'), Locale('te'), Locale('ta'),
            Locale('gu'), Locale('kn'), Locale('ml'), Locale('mr'), Locale('pa'),
          ],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            AppLocalizations.delegate,
          ],
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFFD4AF37), // Gold accent
              brightness: Brightness.light,
            ).copyWith(
              background: const Color(0xFFFFFFFF),
              surface: const Color(0xFFF5F5F5),
              onBackground: const Color(0xFF121212),
              onSurface: const Color(0xFF121212),
              primary: const Color(0xFFD4AF37),
              onPrimary: const Color(0xFFFFFFFF),
            ),
            scaffoldBackgroundColor: const Color(0xFFFFFFFF),
            fontFamily: 'Manrope',
            textTheme: const TextTheme(
              headlineSmall: TextStyle(
                fontWeight: FontWeight.w700,
                color: Color(0xFF121212),
              ),
              titleMedium: TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF121212),
              ),
              bodyMedium: TextStyle(
                height: 1.4,
                color: Color(0xFF424242),
              ),
            ).apply(
              fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
            ),
            inputDecorationTheme: InputDecorationTheme(
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              filled: true,
              fillColor: const Color(0xFFF5F5F5),
              labelStyle: const TextStyle(color: Color(0xFF424242)),
              hintStyle: const TextStyle(color: Color(0xFF757575)),
            ),
            cardTheme: CardThemeData(
              color: const Color(0xFFFFFFFF),
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            appBarTheme: const AppBarTheme(
              centerTitle: false,
              backgroundColor: Color(0xFFFFFFFF),
              foregroundColor: Color(0xFF121212),
              elevation: 0,
            ),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFFD4AF37), // Gold accent
              brightness: Brightness.dark,
            ).copyWith(
              background: const Color(0xFF121212),
              surface: const Color(0xFF1F1F1F), // Dark Cards
              onBackground: const Color(0xFFFFFFFF),
              onSurface: const Color(0xFFFFFFFF), // White text on Dark Cards
              primary: const Color(0xFFD4AF37),
              onPrimary: const Color(0xFF121212),
              secondary: const Color(0xFFD4AF37),
              onSecondary: const Color(0xFFFFFFFF),
            ),
            scaffoldBackgroundColor: const Color(0xFF121212), // Matte Black
            fontFamily: 'Manrope',
            textTheme: const TextTheme(
              headlineSmall: TextStyle(
                fontWeight: FontWeight.w700,
                color: Color(0xFFFFFFFF),
              ),
              titleMedium: TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFFFFFFFF),
              ),
              bodyMedium: TextStyle(
                height: 1.4,
                color: Color(0xFFBDBDBD),
              ),
            ).apply(
              fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
            ),
            inputDecorationTheme: InputDecorationTheme(
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              filled: true,
              fillColor: const Color(0xFF1F1F1F),
              labelStyle: const TextStyle(color: Color(0xFFBDBDBD)),
              hintStyle: const TextStyle(color: Color(0xFFBDBDBD)),
            ),
            cardTheme: CardThemeData(
              color: const Color(0xFF1F1F1F), // Dark Cards
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              shadowColor: Colors.black.withOpacity(0.3),
            ),
            appBarTheme: const AppBarTheme(
              centerTitle: false,
              backgroundColor: Color(0xFFD4AF37), // Gold AppBar
              foregroundColor: Color(0xFFFFFFFF), // White Text/Icons
              elevation: 0,
              iconTheme: IconThemeData(color: Color(0xFFFFFFFF)),
            ),
            iconTheme: const IconThemeData(
              color: Color(0xFFD4AF37), // Gold Icons
            ),
          ),
          themeMode: themeProvider.themeMode,
          onGenerateRoute: AppRouter.onGenerateRoute,
          onUnknownRoute: (settings) {
            // Handle unknown routes - might be deep links
            debugPrint('🔗 Unknown route detected: ${settings.name}');
            // Try to handle as password reset first
            final route = AppRouter.onGenerateRoute(settings);
            // If it's still the error route, check for recovery session
            if (route.settings.name == null) {
              return _handleUnknownRouteAsPasswordReset(settings);
            }
            return route;
          },
        ),
          );
        },
      ),
    );
  }
}

