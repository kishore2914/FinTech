import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/splash_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/signup_screen.dart';
import 'screens/auth/password_update_screen.dart';
import 'screens/auth/nbfc_admin_password_change_screen.dart';
import 'screens/auth/forgot_reset_screens.dart';
import 'screens/user/user_home_screen.dart';
import 'screens/user/loan_application_screen.dart';
import 'screens/user/product_detail_screen.dart';
import 'screens/user/payment_gateway_screen.dart';
import 'screens/user/digital_wallet_screen.dart';
import 'screens/user/wishlist_screen.dart';
import 'screens/user/cart_screen.dart';
import 'screens/user/profile_screen.dart';
import 'screens/user/edit_profile_screen.dart';
import 'screens/user/saved_accounts_screen.dart';
import 'screens/user/saved_addresses_screen.dart';
import 'screens/user/address_details_screen.dart';
import 'screens/user/language_selection_screen.dart';
import 'screens/user/notification_settings_screen.dart';
import 'screens/user/notifications_screen.dart';
import 'screens/user/my_orders_screen.dart';
import 'screens/user/reviews_screen.dart';
import 'screens/user/questions_answers_screen.dart';
import 'screens/user/terms_policies_screen.dart';
import 'screens/user/faqs_screen.dart';
import 'screens/user/privacy_center_screen.dart';
import 'screens/user/shipping_details_screen.dart';
import 'screens/user/loan_document_upload_screen.dart';
import 'screens/user/loan_application_tracking_screen.dart';
import 'screens/merchant/merchant_home_screen.dart';
import 'screens/merchant/merchant_products_screen.dart';
import 'screens/nbfc/nbfc_home_screen.dart';
import 'screens/nbfc/all_applications_screen.dart';
import 'screens/nbfc/referral_loans_screen.dart';
import 'screens/nbfc/simple_referral_loans_screen.dart';
import 'screens/merchant/referral_loan_application_screen.dart';
import 'screens/merchant/simple_referral_loan_screen.dart';
import 'screens/superadmin/superAdmin_home_screen.dart';
import 'screens/auth/migration_screen.dart';

class Routes {
  static const splash = '/';
  static const login = '/login';
  static const signup = '/signup';
  static const passwordUpdate = '/password-update';
  static const nbfcAdminPasswordChange = '/nbfc-admin-password-change';
  static const forgotPassword = '/forgot-password';
  static const resetPassword = '/reset-password';
  static const userHome = '/user/home';
  static const merchantHome = '/merchant/home';
  static const nbfcHome = '/nbfc/home';
  static const superadminHome = '/superadmin/home';
  static const loanApplication = '/loan/application';
  static const productDetail = '/product/detail';
  static const paymentGateway = '/payment/gateway';
  static const digitalWallet = '/wallet';
  static const wishlist = '/wishlist';
  static const cart = '/cart';
  static const profile = '/profile';
  static const editProfile = '/edit-profile';
  static const savedAccounts = '/saved-accounts';
  static const savedAddresses = '/saved-addresses';
  static const addressDetails = '/address-details';
  static const languageSelection = '/language-selection';
  static const notificationSettings = '/notification-settings';
  static const notifications = '/notifications';
  static const myOrders = '/my-orders';
  static const reviews = '/reviews';
  static const questionsAnswers = '/questions-answers';
  static const termsPolicies = '/terms-policies';
  static const faqs = '/faqs';
  static const privacyCenter = '/privacy-center';
  static const shippingDetails = '/shipping-details';
  static const allApplications = '/nbfc/all-applications';
  static const referralLoans = '/nbfc/referral-loans';
  static const simpleReferralLoans = '/nbfc/simple-referral-loans';
  static const referralLoanApplication = '/merchant/referral-loan-application';
  static const simpleReferralLoanApplication = '/merchant/simple-referral-loan-application';
  static const migration = '/migration';
  static const loanDocumentUpload = '/loan/document-upload';
  static const loanApplicationTracking = '/loan/application-tracking';
}

class AppRouter {
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final routeName = settings.name;
    
    // STEP 0: Check for error parameters related to password reset (OTP expired, etc.)
    // This handles cases where the route has error params but should still go to reset password
    // This prevents showing error screen when user clicks reset password link
    if (routeName != null) {
      // Try parsing as URI (handles both full URLs and route paths with query params)
      final uri = Uri.tryParse(routeName);
      if (uri != null) {
        final errorCode = uri.queryParameters['error_code'];
        final error = uri.queryParameters['error'];
        final errorDescription = uri.queryParameters['error_description'] ?? '';
        
        // Check if it's a password reset related error (OTP expired, access denied, etc.)
        final isPasswordResetError = errorCode == 'otp_expired' || 
                                    errorCode == 'token_expired' ||
                                    error == 'access_denied' ||
                                    errorDescription.toLowerCase().contains('expired') ||
                                    errorDescription.toLowerCase().contains('invalid') ||
                                    errorDescription.toLowerCase().contains('password') ||
                                    errorDescription.toLowerCase().contains('email link');
        
        if (isPasswordResetError) {
          debugPrint('⚠️ Password reset error detected: $errorCode / $error');
          debugPrint('   Description: $errorDescription');
          debugPrint('   Route: $routeName');
          debugPrint('   Navigating directly to reset password screen (bypassing error screen)...');
          
          // Try to get token from session if available
          String? token;
          try {
            final client = Supabase.instance.client;
            final session = client.auth.currentSession;
            if (session != null) {
              token = session.accessToken;
              debugPrint('   ✅ Token found in session');
            } else {
              debugPrint('   ⚠️ No session available - user may need to request new reset link');
            }
          } catch (e) {
            debugPrint('   ⚠️ Error checking session: $e');
          }
          
          // Navigate directly to reset password screen (even if token is expired)
          // The screen will handle showing appropriate message if token is invalid
          return MaterialPageRoute(
            builder: (_) => ResetPasswordScreen(
              accessToken: token,
              type: 'recovery',
            ),
            settings: settings,
          );
        }
      }
      
      // Also check if route name itself contains error parameters (as string)
      if (routeName.contains('error=') || routeName.contains('error_code=')) {
        // Try to extract error parameters from route name string
        final errorMatch = RegExp(r'error=([^&]+)').firstMatch(routeName);
        final errorCodeMatch = RegExp(r'error_code=([^&]+)').firstMatch(routeName);
        final errorDescMatch = RegExp(r'error_description=([^&#]+)').firstMatch(routeName);
        
        final error = errorMatch?.group(1);
        final errorCode = errorCodeMatch?.group(1);
        final errorDescription = errorDescMatch?.group(1) ?? '';
        
        // Check if it's a password reset related error
        final isPasswordResetError = errorCode == 'otp_expired' || 
                                    errorCode == 'token_expired' ||
                                    error == 'access_denied' ||
                                    errorDescription.toLowerCase().contains('expired') ||
                                    errorDescription.toLowerCase().contains('invalid') ||
                                    errorDescription.toLowerCase().contains('password') ||
                                    errorDescription.toLowerCase().contains('email link');
        
        if (isPasswordResetError) {
          debugPrint('⚠️ Password reset error detected in route string: $errorCode / $error');
          debugPrint('   Navigating directly to reset password screen...');
          
          // Try to get token from session
          String? token;
          try {
            final client = Supabase.instance.client;
            final session = client.auth.currentSession;
            if (session != null) {
              token = session.accessToken;
            }
          } catch (e) {
            debugPrint('   ⚠️ Error checking session: $e');
          }
          
          return MaterialPageRoute(
            builder: (_) => ResetPasswordScreen(
              accessToken: token,
              type: 'recovery',
            ),
            settings: settings,
          );
        }
      }
    }
    
    // STEP 1: ALWAYS check for password reset deep links FIRST
    if (routeName != null && _isPasswordResetDeepLink(routeName)) {
      debugPrint('✅ Password reset deep link detected: $routeName');
      return _handlePasswordResetRoute(routeName, settings);
    }
    
    // STEP 2: Check Supabase session for recovery - ONLY if route suggests password reset
    // Don't check on normal routes - this causes false positives
    if (routeName != null && (routeName.contains('reset') || routeName.contains('password') || routeName == Routes.splash)) {
      debugPrint('🔍 Checking for recovery session (route suggests password reset)...');
      final recoveryRoute = _checkRecoverySessionRoute(settings);
      if (recoveryRoute != null) {
        debugPrint('✅ Recovery session found - routing to reset password');
        return recoveryRoute;
      }
    }
    
    // STEP 3: Now handle normal routes
    switch (settings.name) {
      case Routes.splash:
        return MaterialPageRoute(builder: (_) => const SplashScreen());
      case Routes.login:
        return MaterialPageRoute(builder: (_) => const LoginScreen());
      case Routes.signup:
        return MaterialPageRoute(builder: (_) => const SignupScreen());
      case Routes.passwordUpdate:
        return MaterialPageRoute(builder: (_) => const PasswordUpdateScreen());
      case Routes.nbfcAdminPasswordChange:
        return MaterialPageRoute(builder: (_) => const NbfcAdminPasswordChangeScreen());
      case Routes.forgotPassword:
        return MaterialPageRoute(builder: (_) => const ForgotPasswordScreen());
      case Routes.resetPassword:
        final args = settings.arguments as Map<String, dynamic>?;
        return MaterialPageRoute(
          builder: (_) => ResetPasswordScreen(
            accessToken: args?['access_token'] as String?,
            type: args?['type'] as String?,
          ),
        );
      case Routes.userHome:
        return MaterialPageRoute(builder: (_) => const UserHomeScreen());
      case Routes.merchantHome:
        return MaterialPageRoute(builder: (_) => const MerchantHomeScreen());
      case Routes.nbfcHome:
        return MaterialPageRoute(builder: (_) => const NbfcHomeScreen());
      case Routes.superadminHome:
        return MaterialPageRoute(builder: (_) => const SuperAdminHomeScreen());
      case Routes.loanApplication:
        return MaterialPageRoute(
          builder: (_) => LoanApplicationScreen(
            arguments: settings.arguments as Map<String, dynamic>?,
          ),
        );
      case Routes.productDetail:
        final args = settings.arguments as Map<String, dynamic>?;
        return MaterialPageRoute(
          builder: (_) => ProductDetailScreen(
            product: args?['product'] ?? {},
          ),
        );
      case Routes.paymentGateway:
        return MaterialPageRoute(
          builder: (_) => PaymentGatewayScreen(
            arguments: settings.arguments as Map<String, dynamic>?,
          ),
        );
      case Routes.digitalWallet:
        return MaterialPageRoute(builder: (_) => const DigitalWalletScreen());
      case Routes.wishlist:
        return MaterialPageRoute(
          builder: (_) => const WishlistScreen(),
          settings: settings,
        );
      case Routes.cart:
        return MaterialPageRoute(
          builder: (_) => const CartScreen(),
          settings: settings,
        );
      case Routes.profile:
        return MaterialPageRoute(builder: (_) => const ProfileScreen());
      case Routes.editProfile:
        return MaterialPageRoute(builder: (_) => const EditProfileScreen());
      case Routes.savedAccounts:
        return MaterialPageRoute(builder: (_) => const SavedAccountsScreen());
      case Routes.savedAddresses:
        final args = settings.arguments as Map<String, dynamic>?;
        return MaterialPageRoute(
          builder: (_) => SavedAddressesScreen(
            isSelectionMode: args?['isSelectionMode'] ?? false,
          ),
        );
      case Routes.addressDetails:
        return MaterialPageRoute(
          builder: (_) => const AddressDetailsScreen(),
          settings: settings,
        );
      case Routes.languageSelection:
        return MaterialPageRoute(builder: (_) => const LanguageSelectionScreen());
      case Routes.notificationSettings:
        return MaterialPageRoute(builder: (_) => const NotificationSettingsScreen());
      case Routes.notifications:
        return MaterialPageRoute(builder: (_) => const NotificationsScreen());
      case Routes.myOrders:
        return MaterialPageRoute(builder: (_) => const MyOrdersScreen());
      case Routes.reviews:
        return MaterialPageRoute(builder: (_) => const ReviewsScreen());
      case Routes.questionsAnswers:
        return MaterialPageRoute(builder: (_) => const QuestionsAnswersScreen());
      case Routes.termsPolicies:
        return MaterialPageRoute(builder: (_) => const TermsPoliciesScreen());
      case Routes.faqs:
        return MaterialPageRoute(builder: (_) => const FAQsScreen());
      case Routes.privacyCenter:
        return MaterialPageRoute(builder: (_) => const PrivacyCenterScreen());
      case Routes.shippingDetails:
        return MaterialPageRoute(builder: (_) => const ShippingDetailsScreen());
      case Routes.allApplications:
        return MaterialPageRoute(builder: (_) => const AllApplicationsScreen());
      case Routes.referralLoans:
        return MaterialPageRoute(builder: (_) => const ReferralLoansScreen());
      case Routes.simpleReferralLoans:
        return MaterialPageRoute(builder: (_) => const SimpleReferralLoansScreen());
      case Routes.referralLoanApplication:
        return MaterialPageRoute(
          builder: (_) => ReferralLoanApplicationScreen(
            arguments: settings.arguments as Map<String, dynamic>?,
          ),
        );
      case Routes.simpleReferralLoanApplication:
        return MaterialPageRoute(
          builder: (_) => SimpleReferralLoanScreen(
            arguments: settings.arguments as Map<String, dynamic>?,
          ),
        );
      case Routes.migration:
        return MaterialPageRoute(builder: (_) => const MigrationScreen());
      case Routes.loanDocumentUpload:
        final args = settings.arguments as Map<String, dynamic>?;
        return MaterialPageRoute(
          builder: (_) => LoanDocumentUploadScreen(
            loanApplication: args?['loanApplication'] ?? {},
            viewOnly: args?['viewOnly'] ?? false,
          ),
        );
      case Routes.loanApplicationTracking:
        final args = settings.arguments as Map<String, dynamic>?;
        return MaterialPageRoute(
          builder: (_) => LoanApplicationTrackingScreen(
            application: args?['application'] ?? {},
          ),
        );
      default:
        // This should not be reached for password reset URLs (handled above)
        // But keep as fallback for other unknown routes
        final routeName = settings.name;
        debugPrint('🔍 Processing default route: $routeName');
        
        if (routeName != null) {
          // Try to parse as URI (handles both route paths and full URLs)
          final uri = Uri.tryParse(routeName);
          
          // Check if it's a reset password URL pattern (in path or full URL)
          // Handle both deep link format (jewelfinance://reset-password) and web format
          final path = uri?.path ?? routeName;
          final host = uri?.host ?? '';
          final scheme = uri?.scheme ?? '';
          
          // Be very aggressive in matching reset password URLs
          final isResetPassword = 
              // Path contains reset password keywords
              path.contains('reset-password') || 
              path.contains('password-recovery') ||
              path.contains('password_recovery') ||
              (path.contains('reset') && path.contains('password')) ||
              // Route name contains reset password keywords
              routeName.contains('reset-password') ||
              routeName.contains('password-recovery') ||
              routeName.contains('password_recovery') ||
              (routeName.contains('reset') && routeName.contains('password')) ||
              // Deep link scheme with reset-related paths
              (scheme == 'jewelfinance' && (path.isEmpty || path == '/' || path.contains('reset') || path.contains('password'))) ||
              // Host contains reset
              (host.contains('reset') && (path.contains('password') || path.isEmpty));
          
          // Special case: If it's a jewelfinance:// deep link, check session
          final isJewelfinanceDeepLink = scheme == 'jewelfinance';
          if (isJewelfinanceDeepLink && !isResetPassword) {
            // Check if we have a recovery session - if yes, treat as password reset
            try {
              final client = Supabase.instance.client;
              final session = client.auth.currentSession;
              if (session != null) {
                final user = session.user;
                final mightBeRecovery = (user.userMetadata?.isEmpty ?? true) && 
                                       (user.appMetadata?.isEmpty ?? true);
                if (mightBeRecovery) {
                  debugPrint('🔗 jewelfinance:// deep link with recovery session detected');
                  // Treat as password reset
                  final token = session.accessToken;
                  final type = 'recovery';
                  
                  debugPrint('🔗 Password reset URL detected: $routeName');
                  debugPrint('   Token extracted: Yes (from session)');
                  
                  return MaterialPageRoute(
                    builder: (_) => ResetPasswordScreen(
                      accessToken: token,
                      type: type,
                    ),
                  );
                }
              }
            } catch (e) {
              debugPrint('⚠️ Error checking session for deep link: $e');
            }
          }
          
          if (isResetPassword) {
            // Extract token from URL if present
            String? token;
            if (uri != null) {
              token = uri.queryParameters['token'] ?? 
                      uri.queryParameters['access_token'] ??
                      uri.queryParameters['hash'];
              
              // Also check fragment if token not in query params
              if (token == null && uri.fragment.isNotEmpty) {
                try {
                  final fragmentParams = uri.fragment.split('&');
                  for (final param in fragmentParams) {
                    if (param.contains('access_token=')) {
                      token = param.split('=').last;
                      break;
                    } else if (param.contains('token=')) {
                      token = param.split('=').last;
                      break;
                    }
                  }
                } catch (e) {
                  debugPrint('⚠️ Error parsing fragment: $e');
                }
              }
            }
            final type = uri?.queryParameters['type'] ?? 'recovery';
            
            debugPrint('🔗 Password reset URL detected: $routeName');
            debugPrint('   Scheme: $scheme');
            debugPrint('   Host: $host');
            debugPrint('   Path: $path');
            if (token != null && token.isNotEmpty) {
              debugPrint('   Token extracted: Yes (${token.length} chars)');
            } else {
              debugPrint('   Token extracted: No (will use Supabase session)');
            }
            debugPrint('   Query params: ${uri?.queryParameters}');
            debugPrint('   Fragment: ${uri?.fragment}');
            
            return MaterialPageRoute(
              builder: (_) => ResetPasswordScreen(
                accessToken: token,
                type: type,
              ),
            );
          }
          
          // Check if it's a forgot password URL
          final isForgotPassword = path.contains('forgot-password') || 
                                   path.contains('forgot_password') ||
                                   routeName.contains('forgot-password') ||
                                   routeName.contains('forgot_password');
          
          if (isForgotPassword) {
            return MaterialPageRoute(builder: (_) => const ForgotPasswordScreen());
          }
        }
        
        // Last resort: Check if this might be a password reset by checking Supabase session
        debugPrint('⚠️ Route not matched: $routeName');
        debugPrint('   Attempting to check Supabase session for password recovery...');
        
        // Try checking recovery session route helper first
        final recoveryRoute = _checkRecoverySessionRoute(settings);
        if (recoveryRoute != null) {
          return recoveryRoute;
        }
        
        // Also try direct session check as fallback
        try {
          final client = Supabase.instance.client;
          final session = client.auth.currentSession;
          
          if (session != null) {
            debugPrint('   Session found - checking if it\'s a recovery session');
            final user = session.user;
            final mightBeRecovery = (user.userMetadata?.isEmpty ?? true) && 
                                   (user.appMetadata?.isEmpty ?? true);
            final hasEmailButNoName = user.email != null && 
                                     user.email!.isNotEmpty &&
                                     (user.userMetadata?['full_name'] == null && 
                                      user.userMetadata?['name'] == null);
            
            // Be very permissive - if session exists with minimal data, treat as recovery
            if (mightBeRecovery || hasEmailButNoName) {
              debugPrint('   ✅ Detected potential recovery session, navigating to reset password');
              return MaterialPageRoute(
                builder: (_) => ResetPasswordScreen(
                  accessToken: session.accessToken,
                  type: 'recovery',
                ),
                settings: settings,
              );
            }
          } else {
            debugPrint('   No session found');
          }
        } catch (e) {
          debugPrint('   ⚠️ Error checking session: $e');
        }
        
        // Default: Route not found
        return MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(
              title: const Text('Error'),
              backgroundColor: const Color(0xFFD4AF37),
              foregroundColor: const Color(0xFFFFFFFF),
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 64,
                      color: Colors.red.shade400,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Route not found',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'The requested page could not be found.',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (routeName != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Route: $routeName',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.of(_).pushNamedAndRemoveUntil(
                          Routes.splash,
                          (route) => false,
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD4AF37),
                        foregroundColor: const Color(0xFFFFFFFF),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 32,
                          vertical: 12,
                        ),
                      ),
                      child: const Text('Go to Home'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
    }
  }

  // Helper method to check if a route name is a password reset deep link
  static bool _isPasswordResetDeepLink(String? routeName) {
    if (routeName == null) return false;
    
    final uri = Uri.tryParse(routeName);
    if (uri == null) {
      // Check if it contains reset password keywords
      return routeName.contains('reset-password') ||
             routeName.contains('password-recovery') ||
             routeName.contains('password_recovery') ||
             (routeName.contains('reset') && routeName.contains('password'));
    }
    
    final scheme = uri.scheme;
    final path = uri.path;
    final host = uri.host;
    
    // Check if it's a jewelfinance:// deep link
    if (scheme == 'jewelfinance') {
      return true; // All jewelfinance:// links are potential password reset
    }
    
    // Check path and host for reset password indicators
    return path.contains('reset-password') ||
           path.contains('password-recovery') ||
           path.contains('password_recovery') ||
           (path.contains('reset') && path.contains('password')) ||
           (host.contains('reset') && (path.contains('password') || path.isEmpty));
  }

  // Helper method to handle password reset routes
  static Route<dynamic> _handlePasswordResetRoute(String routeName, RouteSettings settings) {
    debugPrint('🔗 Handling password reset route: $routeName');
    
    final uri = Uri.tryParse(routeName);
    String? token;
    String type = 'recovery';
    
    // Extract token from URL if present
    if (uri != null) {
      token = uri.queryParameters['token'] ?? 
              uri.queryParameters['access_token'] ??
              uri.queryParameters['hash'];
      
      // Also check fragment if token not in query params
      if (token == null && uri.fragment.isNotEmpty) {
        try {
          final fragmentParams = uri.fragment.split('&');
          for (final param in fragmentParams) {
            if (param.contains('access_token=')) {
              token = param.split('=').last;
              break;
            } else if (param.contains('token=')) {
              token = param.split('=').last;
              break;
            }
          }
        } catch (e) {
          debugPrint('⚠️ Error parsing fragment: $e');
        }
      }
      
      type = uri.queryParameters['type'] ?? 'recovery';
    }
    
    // If no token in URL, check Supabase session
    if (token == null || token.isEmpty) {
      try {
        final client = Supabase.instance.client;
        final session = client.auth.currentSession;
        if (session != null) {
          token = session.accessToken;
          debugPrint('   Token extracted from Supabase session');
        }
      } catch (e) {
        debugPrint('⚠️ Error getting session: $e');
      }
    }
    
    debugPrint('   Scheme: ${uri?.scheme ?? "N/A"}');
    debugPrint('   Host: ${uri?.host ?? "N/A"}');
    debugPrint('   Path: ${uri?.path ?? routeName}');
    if (token != null && token.isNotEmpty) {
      debugPrint('   Token extracted: Yes (${token.length} chars)');
    } else {
      debugPrint('   Token extracted: No (will use Supabase session)');
    }
    debugPrint('   Query params: ${uri?.queryParameters}');
    debugPrint('   Fragment: ${uri?.fragment}');
    
    return MaterialPageRoute(
      builder: (_) => ResetPasswordScreen(
        accessToken: token,
        type: type,
      ),
      settings: settings,
    );
  }

  // Helper to check for recovery session when route is unknown
  static Route<dynamic>? _checkRecoverySessionRoute(RouteSettings settings) {
    try {
      final client = Supabase.instance.client;
      
      // Check session immediately (Supabase should have processed deep link by now)
      final session = client.auth.currentSession;
      
      if (session != null) {
        debugPrint('   ✅ Session found - checking if recovery...');
        final user = session.user;
        
        debugPrint('      User ID: ${user.id}');
        debugPrint('      Email: ${user.email}');
        debugPrint('      User metadata: ${user.userMetadata}');
        debugPrint('      App metadata: ${user.appMetadata}');
        
        // Only check for explicit recovery flag - don't use heuristics that cause false positives
        final hasRecoveryFlag = user.userMetadata?['recovery'] == true || 
                               user.appMetadata?['recovery'] == true;
        
        debugPrint('      Has recovery flag: $hasRecoveryFlag');
        
        // Only route to reset password if there's an explicit recovery flag
        // Don't check for minimal profile or missing name - these can be normal users
        if (hasRecoveryFlag) {
          debugPrint('   ✅ Recovery session detected (explicit flag) - navigating to reset password');
          return MaterialPageRoute(
            builder: (_) => ResetPasswordScreen(
              accessToken: session.accessToken,
              type: 'recovery',
            ),
            settings: settings,
          );
        } else {
          debugPrint('   ⚠️ No explicit recovery flag - not routing to reset password');
        }
      } else {
        debugPrint('   ⚠️ No session found');
      }
    } catch (e) {
      debugPrint('   ⚠️ Error checking recovery session: $e');
    }
    return null;
  }
}
