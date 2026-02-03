import 'package:flutter/material.dart';
import 'screens/auth/local_signup.dart';
import 'services/metal_pricing_monitor_service.dart';
import 'services/notification_service.dart';

enum UserRole { user, merchant, nbfcAdmin, superadmin }

class AppUser {
  final String id;
  final String email;
  final String name;
  final UserRole role;

  const AppUser({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
  });

  factory AppUser.fromMap(Map<String, dynamic> map) {
    return AppUser(
      id: map['id'] ?? '',
      email: map['email'] ?? '',
      name: map['name'] ?? '',
      role: AppState.fromSchemaRole(map['role'] ?? 'user'),
    );
  }
}

class AppState extends ChangeNotifier {
  AppUser? currentUser;
  bool _isInitialized = false;

  AppState() {
    _loadUserSession();
  }

  /// Load user session from SharedPreferences on app startup
  Future<void> _loadUserSession() async {
    try {
      final userData = await LocalSignup.getCurrentUser();
      if (userData != null) {
        final userId = LocalSignup.migrateUserIdIfNeeded(userData['id'] as String);
        final userRole = fromSchemaRole(userData['role'] as String);
        
        currentUser = AppUser(
          id: userId,
          email: userData['email'] as String,
          name: userData['full_name'] as String,
          role: userRole,
        );
        debugPrint('✅ Restored user session: ${currentUser?.name}');
        
        // Set user ID for notifications
        await NotificationService.setCurrentUserId(userId);
        
        // Start metal pricing monitor
        _startMetalPricingMonitor();
        
        notifyListeners();
      } else {
        debugPrint('ℹ️ No saved user session found');
      }
    } catch (e) {
      debugPrint('❌ Error loading user session: $e');
    } finally {
      _isInitialized = true;
      notifyListeners();
    }
  }

  /// Start metal pricing monitor
  void _startMetalPricingMonitor() {
    try {
      MetalPricingMonitorService.instance.startMonitoring();
      debugPrint('✅ Metal pricing monitor started');
    } catch (e) {
      debugPrint('⚠️ Error starting metal pricing monitor: $e');
    }
  }

  /// Check if AppState has finished loading the user session
  bool get isInitialized => _isInitialized;

  static UserRole fromSchemaRole(String role) {
    switch (role) {
      case 'merchant':
        return UserRole.merchant;
      case 'nbfc_admin':
        return UserRole.nbfcAdmin;
      case 'super_admin':
        return UserRole.superadmin;
      case 'user':
      default:
        return UserRole.user;
    }
  }

  static String toSchemaRole(UserRole role) {
    switch (role) {
      case UserRole.merchant:
        return 'merchant';
      case UserRole.nbfcAdmin:
        return 'nbfc_admin';
      case UserRole.superadmin:
        return 'super_admin';
      case UserRole.user:
      default:
        return 'user';
    }
  }

  void setUser(AppUser? user) {
    currentUser = user;
    notifyListeners();
  }

  void setCurrentUser(AppUser user) {
    currentUser = user;
    // Set user ID for notifications
    NotificationService.setCurrentUserId(user.id);
    // Start metal pricing monitor
    _startMetalPricingMonitor();
    notifyListeners();
  }

  Future<void> logout() async {
    currentUser = null;
    // Clear saved session from SharedPreferences
    await LocalSignup.signOut();
    notifyListeners();
  }
}

