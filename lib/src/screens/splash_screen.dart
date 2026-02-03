import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app_state.dart';
import '../routes.dart';

class StarData {
  final double x;
  final double y;
  final double size;
  final bool isGold;
  final double delay;

  StarData({
    required this.x,
    required this.y,
    required this.size,
    required this.isGold,
    required this.delay,
  });
}

class StarFieldPainter extends CustomPainter {
  final List<StarData> stars;
  final double animationValue;

  StarFieldPainter(this.stars, this.animationValue);

  @override
  void paint(Canvas canvas, Size size) {
    final goldPaint = Paint()
      ..color = const Color(0xFFD4AF37)
      ..style = PaintingStyle.fill;
    
    final silverPaint = Paint()
      ..color = const Color(0xFFC0C0C0)
      ..style = PaintingStyle.fill;

    for (final star in stars) {
      final time = (animationValue + star.delay) % 1.0;
      // Create twinkling effect: opacity varies from 0.3 to 1.0
      final opacity = 0.3 + (math.sin(time * math.pi * 2) * 0.5 + 0.5) * 0.7;
      
      final paint = star.isGold ? goldPaint : silverPaint;
      final color = paint.color.withOpacity(opacity);
      final starPaint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;

      final x = star.x * size.width;
      final y = star.y * size.height;
      
      // Draw star as a small circle with sparkle effect
      canvas.drawCircle(Offset(x, y), star.size, starPaint);
      
      // Add sparkle lines for extra glitter effect
      if (opacity > 0.6) {
        final sparklePaint = Paint()
          ..color = color.withOpacity(opacity * 0.5)
          ..strokeWidth = 1;
        
        // Draw cross sparkle
        canvas.drawLine(
          Offset(x - star.size * 2, y),
          Offset(x + star.size * 2, y),
          sparklePaint,
        );
        canvas.drawLine(
          Offset(x, y - star.size * 2),
          Offset(x, y + star.size * 2),
          sparklePaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(StarFieldPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue;
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late AnimationController _starController;
  late List<StarData> _stars;

  @override
  void initState() {
    super.initState();
    _starController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
    _generateStars();
    _checkAuthAndRoute();
  }

  @override
  void dispose() {
    _starController.dispose();
    super.dispose();
  }

  void _generateStars() {
    _stars = List.generate(50, (index) {
      final random = (index * 17.3) % 1.0; // Pseudo-random based on index
      return StarData(
        x: (index * 23.7) % 1.0,
        y: (index * 31.1) % 1.0,
        size: 2 + (random * 4),
        isGold: index % 2 == 0,
        delay: random * 2,
      );
    });
  }

  Future<void> _checkAuthAndRoute() async {
    // IMPORTANT: Check for password recovery session IMMEDIATELY (from deep link)
    // This must happen FIRST before any other checks
    final recoveryDetected = await _checkPasswordRecovery();
    
    // If recovery was detected, don't continue with normal routing
    if (recoveryDetected) {
      return;
    }
    
    // Wait for AppState to finish loading user session
    final appState = context.read<AppState>();
    
    // Wait until AppState is initialized (user session loaded)
    while (!appState.isInitialized) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    
    // Add a small delay for smooth splash screen experience
    await Future.delayed(const Duration(milliseconds: 500));
    
    if (!mounted) return;
    
    _routeNext();
  }

  Future<bool> _checkPasswordRecovery() async {
    try {
      final client = Supabase.instance.client;
      
      // Wait longer for Supabase to process the deep link if app just opened
      // Try multiple times to catch the session
      for (int i = 0; i < 10; i++) {
        await Future.delayed(const Duration(milliseconds: 300));
        
        final session = client.auth.currentSession;
        
        if (i == 0) {
          debugPrint('🔍 Splash: Checking for password recovery session...');
        }
        debugPrint('   Attempt ${i + 1}/10 - Session exists: ${session != null}');
        
        if (session != null) {
          final user = session.user;
          
          if (i == 0) {
            debugPrint('   User ID: ${user.id}');
            debugPrint('   Email: ${user.email}');
            debugPrint('   User metadata: ${user.userMetadata}');
            debugPrint('   App metadata: ${user.appMetadata}');
          }
          
          // Check multiple indicators of a recovery session:
          // 1. Recovery flag in metadata
          final hasRecoveryFlag = user.userMetadata?['recovery'] == true || 
                                 user.appMetadata?['recovery'] == true;
          
          // 2. Session is recent (recovery sessions are temporary)
          final isRecentSession = _isPasswordRecoverySession(session);
          
          // 3. User doesn't have full profile (recovery sessions are minimal)
          final hasMinimalProfile = (user.userMetadata?.isEmpty ?? true) && 
                                    (user.appMetadata?.isEmpty ?? true);
          
          // 4. Check if email exists but no name (typical of recovery sessions)
          final hasEmailButNoName = user.email != null && 
                                   user.email!.isNotEmpty &&
                                   (user.userMetadata?['full_name'] == null && 
                                    user.userMetadata?['name'] == null);
          
          // 5. Check if this is a new session (recovery sessions are created when link is clicked)
          final isNewSession = session.expiresAt != null && 
                              (session.expiresAt! - DateTime.now().millisecondsSinceEpoch ~/ 1000) > 0;
          
          if (i == 0) {
            debugPrint('   Has recovery flag: $hasRecoveryFlag');
            debugPrint('   Is recent session: $isRecentSession');
            debugPrint('   Has minimal profile: $hasMinimalProfile');
            debugPrint('   Has email but no name: $hasEmailButNoName');
            debugPrint('   Is new session: $isNewSession');
          }
          
          // Only navigate to reset password if there's an explicit recovery flag
          // Don't use heuristics like minimal profile or missing name - these cause false positives
          // Only check for explicit recovery flag to avoid showing reset password on normal app startup
          if (hasRecoveryFlag) {
            debugPrint('✅ Password recovery session detected in splash screen (explicit flag)!');
            if (mounted) {
              Navigator.of(context).pushReplacementNamed(
                Routes.resetPassword,
                arguments: {
                  'access_token': session.accessToken,
                  'type': 'recovery',
                },
              );
              return true; // Recovery detected
            }
          } else {
            debugPrint('⚠️ No explicit recovery flag - not routing to reset password');
          }
        }
      }
      
      debugPrint('⚠️ No recovery session found after 10 attempts');
      return false; // No recovery detected
    } catch (e) {
      debugPrint('⚠️ Error checking recovery session: $e');
      return false; // Continue with normal routing
    }
  }

  bool _isPasswordRecoverySession(Session session) {
    // Check various indicators of a password recovery session
    // Supabase creates a recovery session when password reset link is clicked
    try {
      // Check if session was created recently (within last 5 minutes)
      final createdAt = session.expiresAt;
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final isRecent = createdAt != null && (createdAt - now) > 0;
      
      // If session exists and user is not fully authenticated, it might be recovery
      // Recovery sessions typically don't have a full user profile
      return isRecent;
    } catch (e) {
      return false;
    }
  }

  void _routeNext() {
    final appState = context.read<AppState>();
    final user = appState.currentUser;
    
    if (user == null) {
      debugPrint('ℹ️ No user session found, navigating to login');
      Navigator.of(context).pushReplacementNamed(Routes.login);
      return;
    }
    
    debugPrint('✅ User session found: ${user.name} (${user.role}), navigating to home');
    
    switch (user.role) {
      case UserRole.user:
        Navigator.of(context).pushReplacementNamed(Routes.userHome);
        break;
      case UserRole.merchant:
        Navigator.of(context).pushReplacementNamed(Routes.merchantHome);
        break;
      case UserRole.nbfcAdmin:
        Navigator.of(context).pushReplacementNamed(Routes.nbfcHome);
        break;
      case UserRole.superadmin:
        Navigator.of(context).pushReplacementNamed(Routes.superadminHome);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Glittering stars background
          AnimatedBuilder(
            animation: _starController,
            builder: (context, child) {
              return CustomPaint(
                painter: StarFieldPainter(_stars, _starController.value),
                size: Size.infinite,
              );
            },
          ),
          // Main content
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // SAANVIQ Logo with transparent background (unchanged)
                Image.asset(
                  'assets/images/SAANVIQ.png',
                  width: 200,
                  height: 200,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    // Fallback if logo not found - show text logo
                    return Column(
                      children: [
                        Icon(
                          Icons.diamond,
                          size: 80,
                          color: const Color(0xFFD4AF37),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'SAANVIQ',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFD4AF37),
                            letterSpacing: 2,
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 4),
                // SAANVIQ Text with gradient background
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFFD4AF37), // Gold
                        Color(0xFFC0C0C0), // Silver
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [
                        Colors.white,
                        Colors.white,
                      ],
                    ).createShader(bounds),
                    child: Text(
                      'SAANVIQ',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 40),
                // Loading indicator
                CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(const Color(0xFFD4AF37)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

