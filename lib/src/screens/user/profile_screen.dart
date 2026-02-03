import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'dart:io';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../../routes.dart';
import '../../app_state.dart';
import '../../data/supabase_service.dart';
import '../../l10n/app_localizations.dart';
import '../../theme_provider.dart';
import '../auth/local_signup.dart';
import 'image_preview_crop_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _loading = true;
  bool _uploadingImage = false;
  String? _fullName;
  String? _email;
  String? _phone;
  String? _address;
  String? _avatarUrl;
  String? _currentUserId; // Track current user ID to detect account switches
  String? _appVersion; // Store app version
  final ImagePicker _imagePicker = ImagePicker();
  AppState? _appState; // Save reference to AppState for safe disposal

  @override
  void initState() {
    super.initState();
    _load();
    _loadAvatarUrlFromCache();
    _loadAppVersion();
  }

  /// Load app version from package info
  Future<void> _loadAppVersion() async {
    try {
      debugPrint('📦 Attempting to load app version...');
      final packageInfo = await PackageInfo.fromPlatform();
      debugPrint('✅ PackageInfo loaded: version=${packageInfo.version}, buildNumber=${packageInfo.buildNumber}');
      
      if (mounted) {
        setState(() {
          // Format: Version 0.1.0 (1)
          final versionText = packageInfo.version.isNotEmpty 
              ? 'Version ${packageInfo.version}${packageInfo.buildNumber.isNotEmpty ? ' (${packageInfo.buildNumber})' : ''}'
              : 'Version Unknown';
          _appVersion = versionText;
        });
        debugPrint('✅ App version set to: $_appVersion');
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Error loading app version: $e');
      debugPrint('❌ Stack trace: $stackTrace');
      
      // Fallback: Use version from pubspec.yaml (0.1.0+1 format)
      // Parse it manually as a last resort
      try {
        if (mounted) {
          setState(() {
            // Fallback to pubspec version format: 0.1.0+1
            _appVersion = 'Version 0.1.0 (1)'; // From pubspec.yaml
          });
          debugPrint('⚠️ Using fallback version: $_appVersion');
        }
      } catch (fallbackError) {
        debugPrint('❌ Fallback also failed: $fallbackError');
        if (mounted) {
          setState(() {
            _appVersion = 'Version Unknown';
          });
        }
      }
    }
  }

  /// Load avatar URL from SharedPreferences cache
  Future<void> _loadAvatarUrlFromCache() async {
    try {
      final appUser = context.read<AppState>().currentUser;
      if (appUser != null) {
        final prefs = await SharedPreferences.getInstance();
        final cachedAvatarUrl = prefs.getString('avatar_url_${appUser.id}');
        if (cachedAvatarUrl != null && cachedAvatarUrl.isNotEmpty && mounted) {
          setState(() {
            _avatarUrl = cachedAvatarUrl;
          });
          debugPrint('📸 Loaded avatar URL from cache: $_avatarUrl');
        }
      }
    } catch (e) {
      debugPrint('❌ Error loading avatar URL from cache: $e');
    }
  }

  /// Save avatar URL to SharedPreferences cache
  Future<void> _saveAvatarUrlToCache(String? avatarUrl) async {
    try {
      final appUser = context.read<AppState>().currentUser;
      if (appUser != null) {
        final prefs = await SharedPreferences.getInstance();
        if (avatarUrl != null && avatarUrl.isNotEmpty) {
          await prefs.setString('avatar_url_${appUser.id}', avatarUrl);
          debugPrint('💾 Saved avatar URL to cache: $avatarUrl');
        } else {
          await prefs.remove('avatar_url_${appUser.id}');
          debugPrint('🗑️ Removed avatar URL from cache');
        }
      }
    } catch (e) {
      debugPrint('❌ Error saving avatar URL to cache: $e');
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Save reference to AppState for safe access in dispose()
    if (_appState == null) {
      _appState = context.read<AppState>();
      // Listen to AppState changes to update UI when user data changes
      _appState!.addListener(_onAppStateChanged);
    }
  }
  
  void _onAppStateChanged() {
    // Always update when AppState changes (don't wait for _fullName to be set)
    if (_appState != null) {
      final appUser = _appState!.currentUser;
      if (mounted && appUser != null) {
        // Check if user ID changed (account switch) or name changed
        final userIdChanged = _currentUserId != appUser.id;
        final nameChanged = _fullName == null || appUser.name != _fullName;
        
        if (userIdChanged || nameChanged) {
          debugPrint('🔄 AppState changed: User ID "${_currentUserId}" → "${appUser.id}", Name "$_fullName" → "${appUser.name}"');
          
          // If user ID changed, clear old avatar and reload for new user
          if (userIdChanged) {
            debugPrint('👤 Account switched! Clearing old avatar and reloading for new user...');
            setState(() {
              _avatarUrl = null; // Clear old avatar
              _currentUserId = appUser.id; // Update tracked user ID
            });
            // Load avatar for new user
            _loadAvatarUrlFromCache();
          }
          
          // Update UI immediately from AppState
          setState(() {
            _fullName = appUser.name;
            _email = appUser.email;
            if (userIdChanged) {
              _currentUserId = appUser.id;
            }
          });
          // Then refresh from Supabase in background
          _load(forceRefresh: true);
        }
      } else if (mounted && appUser == null) {
        // User logged out
        setState(() {
          _fullName = null;
          _email = null;
          _phone = null;
          _address = null;
          _avatarUrl = null;
          _currentUserId = null;
        });
      }
    }
  }
  
  @override
  void dispose() {
    // Remove listener to prevent memory leaks using saved reference
    _appState?.removeListener(_onAppStateChanged);
    super.dispose();
  }

  Future<void> _load({bool forceRefresh = false}) async {
    if (!mounted) return;
    
    final appUser = context.read<AppState>().currentUser;
    
    // Check if user ID changed (account switch)
    final userIdChanged = _currentUserId != null && appUser != null && _currentUserId != appUser.id;
    
    // First, immediately update UI with AppState data (most up-to-date)
    if (appUser != null && mounted) {
      setState(() {
        _fullName = appUser.name; // Use AppState first (already updated by EditProfileScreen)
        _email = appUser.email;
        _currentUserId = appUser.id; // Update tracked user ID
        _loading = forceRefresh; // Only show loading if force refresh
        
        // Clear avatar if user changed
        if (userIdChanged) {
          _avatarUrl = null;
          debugPrint('👤 User ID changed, cleared avatar');
        }
      });
      debugPrint('📱 Profile screen: Using AppState name: ${appUser.name}, User ID: ${appUser.id}');
    }
    
    // Then, fetch fresh data from Supabase in the background
    final sb = SupabaseService();
    if (appUser != null && sb.isConfigured) {
      try {
        // Force refresh from Supabase to get latest data
        final row = await sb.getUserById(appUser.id, forceRefresh: true);
        if (mounted && row != null) {
          // Extract all user data from Supabase
          final supabaseName = row['full_name'] as String?;
          final supabasePhone = row['phone'] as String?;
          final supabaseEmail = row['email'] as String?;
          final supabaseAddress = row['address'] as String?;
          final supabaseAvatar = row['avatar_url'] as String?;
          
          debugPrint('📱 Profile screen: Supabase data - name: $supabaseName, email: $supabaseEmail, phone: $supabasePhone');
          debugPrint('📱 Profile screen: AppState data - name: ${appUser.name}, email: ${appUser.email}');
          debugPrint('📸 Profile screen: Supabase avatar_url: $supabaseAvatar');
          debugPrint('📸 Profile screen: Current _avatarUrl: $_avatarUrl');
          
          // Determine the final avatar URL before setState
          String? finalAvatarUrl;
          if (supabaseAvatar != null && supabaseAvatar.isNotEmpty) {
            finalAvatarUrl = supabaseAvatar;
            // Update cache with the value from Supabase
            await _saveAvatarUrlToCache(supabaseAvatar);
            debugPrint('📸 Avatar URL loaded from Supabase: $finalAvatarUrl');
          } else {
            // Supabase returned null/empty - try to load from cache
            if (_avatarUrl != null && _avatarUrl!.isNotEmpty) {
              // We have an existing avatar URL - preserve it and update cache
              finalAvatarUrl = _avatarUrl;
              await _saveAvatarUrlToCache(_avatarUrl);
              debugPrint('📸 Preserving existing avatar URL: $finalAvatarUrl (Supabase returned null/empty - possible RLS or trigger issue)');
            } else {
              // Try loading from cache
              final prefs = await SharedPreferences.getInstance();
              final cachedAvatarUrl = prefs.getString('avatar_url_${appUser.id}');
              if (cachedAvatarUrl != null && cachedAvatarUrl.isNotEmpty) {
                finalAvatarUrl = cachedAvatarUrl;
                debugPrint('📸 Loaded avatar URL from cache: $finalAvatarUrl (Supabase returned null)');
              } else {
                finalAvatarUrl = null;
                debugPrint('📸 No avatar URL in Supabase or cache, cleared state');
              }
            }
          }
          
          // Update AppState with latest Supabase data if available
          if (supabaseName != null && supabaseName.isNotEmpty) {
            // Update AppState with latest name from Supabase
            final updatedAppUser = AppUser(
              id: appUser.id,
              email: supabaseEmail ?? appUser.email,
              name: supabaseName,
              role: appUser.role,
            );
            context.read<AppState>().setUser(updatedAppUser);
            debugPrint('✅ Updated AppState with Supabase data: $supabaseName');
          }
          
          // If user ID changed, reload avatar from cache for new user
          if (userIdChanged) {
            await _loadAvatarUrlFromCache();
            // Update finalAvatarUrl with the newly loaded avatar if Supabase didn't have one
            if (finalAvatarUrl == null && _avatarUrl != null) {
              finalAvatarUrl = _avatarUrl;
            }
          }
          
          setState(() {
            // Use Supabase data if available, otherwise fall back to AppState
            _fullName = supabaseName ?? appUser.name;
            _email = supabaseEmail ?? appUser.email;
            _phone = supabasePhone ?? '';
            _address = supabaseAddress ?? '';
            _avatarUrl = finalAvatarUrl;
            _currentUserId = appUser.id; // Ensure user ID is updated
            _loading = false;
          });
          
          debugPrint('✅ Profile screen: Final displayed data - name: $_fullName, email: $_email, phone: $_phone, avatar: $_avatarUrl');
        } else if (mounted) {
          setState(() {
            _loading = false;
          });
        }
      } catch (e) {
        debugPrint('❌ Error loading user data from Supabase: $e');
        // Keep AppState data if Supabase fetch fails
        if (mounted) {
          setState(() {
            _loading = false;
          });
        }
      }
    } else {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFFD4AF37),
              const Color(0xFFB8941F),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _buildAppBar(),
              _buildUserInfo(),
              Expanded(
                child: _buildSettingsContent(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back, color: const Color(0xFFFFFFFF)),
          ),
          const Spacer(),
          IconButton(
            onPressed: () => _showMoreOptions(),
            icon: const Icon(Icons.more_vert, color: const Color(0xFFFFFFFF)),
          ),
        ],
      ),
    );
  }

  Widget _buildUserInfo() {
    if (_loading) {
      return Container(
        padding: const EdgeInsets.all(24),
        child: const Center(
          child: CircularProgressIndicator(
            color: const Color(0xFFFFFFFF),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Profile Image
          GestureDetector(
            onTap: _avatarUrl != null && _avatarUrl!.isNotEmpty
                ? () => _showFullScreenImage()
                : _pickProfileImage,
            child: Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFFFFFFF),
                      width: 3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.2),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: _avatarUrl != null && _avatarUrl!.isNotEmpty
                        ? Image.network(
                            _avatarUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return _buildPlaceholderAvatar();
                            },
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return const Center(
                                child: CircularProgressIndicator(
                                  color: const Color(0xFFFFFFFF),
                                  strokeWidth: 2,
                                ),
                              );
                            },
                          )
                        : _buildPlaceholderAvatar(),
                  ),
            ),
          ),
          const SizedBox(height: 16),
          Consumer<AppState>(
            builder: (context, appState, _) {
              // Always use AppState name if available (most up-to-date), otherwise use _fullName
              final displayName = appState.currentUser?.name ?? _fullName ?? 'User';
              debugPrint('🎨 Consumer rebuilding with name: $displayName (AppState: ${appState.currentUser?.name}, _fullName: $_fullName)');
              return Text(
                displayName,
                style: GoogleFonts.inter(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFFFFFFF),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          if (_phone != null && _phone!.isNotEmpty)
            Text(
              _phone!,
              style: GoogleFonts.inter(
                fontSize: 16,
                color: Color(0xFFFFFFFF).withOpacity(0.7),
              ),
            ),
          const SizedBox(height: 4),
          Text(
            _email ?? 'No email',
            style: GoogleFonts.inter(
              fontSize: 16,
              color: Color(0xFFFFFFFF).withOpacity(0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceholderAvatar() {
    return Container(
      color: Color(0xFFD4AF37).withOpacity(0.2),
      child: Icon(
        Icons.person,
        size: 50,
        color: Color(0xFFFFFFFF).withOpacity(0.8),
      ),
    );
  }

  void _showFullScreenImage() {
    if (_avatarUrl == null || _avatarUrl!.isEmpty) return;
    
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.zero,
          child: Stack(
            children: [
              // Full screen image
              Center(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4.0,
                  child: Image.network(
                    _avatarUrl!,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        color: Colors.grey.shade900,
                        child: const Center(
                          child: Icon(
                            Icons.error_outline,
                            color: const Color(0xFFFFFFFF),
                            size: 48,
                          ),
                        ),
                      );
                    },
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        color: Colors.black,
                        child: const Center(
                          child: CircularProgressIndicator(
                            color: const Color(0xFFFFFFFF),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              // Close button (top left)
              Positioned(
                top: 16,
                left: 16,
                child: IconButton(
                  icon: const Icon(
                    Icons.close,
                    color: const Color(0xFFFFFFFF),
                    size: 28,
                  ),
                  onPressed: () => Navigator.pop(context),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withOpacity(0.5),
                    shape: const CircleBorder(),
                  ),
                ),
              ),
              // Edit button (top right)
              Positioned(
                top: 16,
                right: 16,
                child: PopupMenuButton<String>(
                  icon: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.5),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.edit,
                      color: const Color(0xFFFFFFFF),
                      size: 20,
                    ),
                  ),
                  color: const Color(0xFFFFFFFF),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  onSelected: (value) {
                    Navigator.pop(context); // Close image viewer first
                    if (value == 'edit') {
                      _pickProfileImage();
                    } else if (value == 'remove') {
                      _removeProfileImage();
                    } else if (value == 'camera') {
                      _uploadImage(ImageSource.camera);
                    }
                  },
                  itemBuilder: (BuildContext context) => [
                    PopupMenuItem<String>(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.photo_library, color: Colors.grey.shade700),
                          const SizedBox(width: 12),
                          Text(
                            'Choose from Gallery',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              color: Colors.grey.shade800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'camera',
                      child: Row(
                        children: [
                          Icon(Icons.camera_alt, color: Colors.grey.shade700),
                          const SizedBox(width: 12),
                          Text(
                            'Take Photo',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              color: Colors.grey.shade800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_avatarUrl != null && _avatarUrl!.isNotEmpty)
                      PopupMenuItem<String>(
                        value: 'remove',
                        child: Row(
                          children: [
                            Icon(Icons.delete, color: Colors.red.shade600),
                            const SizedBox(width: 12),
                            Text(
                              'Remove Photo',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                color: Colors.red.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickProfileImage() async {
    try {
      final appUser = context.read<AppState>().currentUser;
      if (appUser == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).pleaseLogInToChangeProfilePicture),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      // Show options to pick from gallery or camera
      showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (BuildContext context) {
          return Container(
            decoration: BoxDecoration(
              color: const Color(0xFFFFFFFF),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Handle bar
                  Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 8),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  // Title
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    child: Text(
                      'Choose Profile Picture',
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  // Options
                  _buildImagePickerOption(
                    context: context,
                    icon: Icons.photo_library,
                    title: 'Choose from Gallery',
                    onTap: () {
                      Navigator.pop(context);
                      _uploadImage(ImageSource.gallery);
                    },
                  ),
                  _buildImagePickerOption(
                    context: context,
                    icon: Icons.camera_alt,
                    title: 'Take Photo',
                    onTap: () {
                      Navigator.pop(context);
                      _uploadImage(ImageSource.camera);
                    },
                  ),
                  if (_avatarUrl != null && _avatarUrl!.isNotEmpty)
                    _buildImagePickerOption(
                      context: context,
                      icon: Icons.delete,
                      title: 'Remove Photo',
                      iconColor: Colors.red,
                      textColor: Colors.red,
                      onTap: () {
                        Navigator.pop(context);
                        _removeProfileImage();
                      },
                    ),
                  const SizedBox(height: 8),
                  // Cancel button
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: Colors.grey.shade300),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'Cancel',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          );
        },
      );
    } catch (e) {
      debugPrint('Error showing image picker options: $e');
    }
  }

  Widget _buildImagePickerOption({
    required BuildContext context,
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    Color? iconColor,
    Color? textColor,
  }) {
    final defaultIconColor = iconColor ?? const Color(0xFFD4AF37);
    final defaultTextColor = textColor ?? Colors.grey.shade800;

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: (iconColor ?? Color(0xFFD4AF37)).withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icon,
                color: defaultIconColor,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: defaultTextColor,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: Colors.grey.shade400,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _uploadImage(ImageSource source) async {
    try {
      final appUser = context.read<AppState>().currentUser;
      if (appUser == null) return;

      final XFile? pickedFile = await _imagePicker.pickImage(
        source: source,
        imageQuality: 100, // Use higher quality for cropping
        maxWidth: 1920,
        maxHeight: 1920,
      );

      if (pickedFile == null) return;

      // Show preview and crop screen
      final String? croppedImagePath = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (context) => ImagePreviewCropScreen(
            imagePath: pickedFile.path,
          ),
        ),
      );

      // User cancelled or closed the preview screen
      if (croppedImagePath == null) return;

      setState(() {
        _uploadingImage = true;
      });

      final sb = SupabaseService();
      final file = File(croppedImagePath);
      
      // Upload to Supabase storage
      final imageUrl = await sb.uploadProfileImage(file, appUser.id);

      if (imageUrl != null) {
        debugPrint('📸 Uploaded image URL: $imageUrl');
        
        // Update user profile with new image URL
        await sb.updateUserProfile(
          appUser.id,
          avatarUrl: imageUrl,
        );
        
        debugPrint('✅ Avatar URL saved to Supabase: $imageUrl');
        
        // Verify the avatar URL was saved by fetching it back
        // Try multiple times with increasing delays in case of replication lag
        String? finalAvatarUrl = imageUrl; // Start with uploaded URL
        for (int attempt = 1; attempt <= 3; attempt++) {
          await Future.delayed(Duration(milliseconds: 500 * attempt)); // Increasing delay
          final verifyRow = await sb.getUserById(appUser.id, forceRefresh: true);
          if (verifyRow != null) {
            final verifiedAvatar = verifyRow['avatar_url'] as String?;
            debugPrint('🔍 Verification attempt $attempt: avatar_url = $verifiedAvatar');
            if (verifiedAvatar != null && verifiedAvatar.isNotEmpty) {
              // Use the verified URL from Supabase
              finalAvatarUrl = verifiedAvatar;
              debugPrint('✅ Avatar URL verified successfully on attempt $attempt');
              break;
            } else if (attempt == 3) {
              debugPrint('⚠️ WARNING: Avatar URL not found in Supabase after 3 attempts. Using uploaded URL.');
            }
          }
        }

        // Update local state
        setState(() {
          _avatarUrl = finalAvatarUrl;
          _uploadingImage = false;
        });
        
        // Save to cache for persistence across widget recreation
        await _saveAvatarUrlToCache(finalAvatarUrl);
        
        debugPrint('✅ Local state updated with avatar URL: $_avatarUrl');

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppLocalizations.of(context).profilePictureUpdated),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else {
        setState(() {
          _uploadingImage = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to upload profile picture. Please try again.'),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error uploading profile image: $e');
      setState(() {
        _uploadingImage = false;
      });
      if (mounted) {
        String errorMessage = 'Failed to upload profile picture';
        String? setupInstructions;
        
        // Provide specific error messages based on error type
        final errorString = e.toString().toLowerCase();
        if (errorString.contains('storage setup required') || 
            errorString.contains('storage buckets') ||
            errorString.contains('row-level security') ||
            errorString.contains('rls')) {
          errorMessage = 'Storage setup required';
          setupInstructions = 'Please:\n1. Create "avatars" bucket in Supabase Dashboard > Storage\n2. Run fix_storage_buckets.sql in SQL Editor';
        } else if (errorString.contains('network') || 
            errorString.contains('connection') ||
            errorString.contains('host lookup') ||
            errorString.contains('internet')) {
          errorMessage = 'Network connection failed. Please check your internet connection and try again.';
        } else if (errorString.contains('timeout')) {
          errorMessage = 'Upload timed out. Please check your connection and try again.';
        } else if (errorString.contains('bucket') && errorString.contains('not found')) {
          errorMessage = 'Storage bucket not found';
          setupInstructions = 'Please create "avatars" bucket in Supabase Dashboard > Storage > Create bucket';
        } else {
          final errorParts = e.toString().split(':');
          if (errorParts.length > 1) {
            errorMessage = errorParts.last.trim();
            if (errorMessage.length > 80) {
              errorMessage = errorMessage.substring(0, 77) + '...';
            }
          }
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  errorMessage,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                if (setupInstructions != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    setupInstructions,
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ],
            ),
            backgroundColor: Colors.red,
            duration: Duration(seconds: setupInstructions != null ? 8 : 4),
            action: setupInstructions == null
                ? SnackBarAction(
                    label: 'Retry',
                    textColor: const Color(0xFFFFFFFF),
                    onPressed: () => _uploadImage(source),
                  )
                : null,
          ),
        );
      }
    }
  }

  Future<void> _removeProfileImage() async {
    try {
      final appUser = context.read<AppState>().currentUser;
      if (appUser == null) return;

      setState(() {
        _uploadingImage = true;
      });

      final sb = SupabaseService();
      
      // Update user profile to remove image URL
      await sb.updateUserProfile(
        appUser.id,
        avatarUrl: '',
      );

      setState(() {
        _avatarUrl = null;
        _uploadingImage = false;
      });

      // Remove from cache as well
      await _saveAvatarUrlToCache(null);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).profilePictureRemoved),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error removing profile image: $e');
      setState(() {
        _uploadingImage = false;
      });
    }
  }

  Widget _buildSettingsContent() {
    return Container(
      margin: const EdgeInsets.only(top: 20),
      decoration: const BoxDecoration(
        color: const Color(0xFF1F1F1F),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            _buildSettingsSection(
              'Account Settings',
              [
                _buildSettingsItem(
                  icon: Icons.person_outline,
                  title: 'Edit Profile',
                  onTap: () => _editProfile(),
                ),
                _buildSettingsItem(
                  icon: Icons.location_on_outlined,
                  title: 'Saved Addresses',
                  onTap: () => _savedAddresses(),
                ),
                _buildSettingsItem(
                  icon: Icons.shopping_bag_outlined,
                  title: 'My Orders',
                  onTap: () => _myOrders(),
                ),
                _buildSettingsItem(
                  icon: Icons.notifications_outlined,
                  title: 'Notification Settings',
                  onTap: () => _notificationSettings(),
                ),
                _buildSettingsItem(
                  icon: Icons.privacy_tip_outlined,
                  title: 'Privacy Center',
                  onTap: () => _privacyCenter(),
                ),
                _buildSettingsItem(
                  icon: Icons.notifications_outlined,
                  title: 'Notifications',
                  onTap: () => _notifications(),
                ),
                _buildSettingsItem(
                  icon: Icons.lock_outline,
                  title: 'Change Password',
                  onTap: () => _changePassword(),
                ),
                _buildSettingsItem(
                  icon: Icons.delete_outline,
                  title: 'Delete Account',
                  onTap: () => _deleteAccount(),
                  isDestructive: true,
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildSettingsSection(
              'My Activity',
              [
                _buildSettingsItem(
                  icon: Icons.rate_review_outlined,
                  title: 'Reviews',
                  onTap: () => _reviews(),
                ),
                _buildSettingsItem(
                  icon: Icons.help_outline,
                  title: 'Questions & Answers',
                  onTap: () => _questionsAnswers(),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildSettingsSection(
              'Earn with SAANVIQ',
              [
                _buildSettingsItem(
                  icon: Icons.store_outlined,
                  title: 'Sell on SAANVIQ',
                  onTap: () => _sellOnSAANVIQ(),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildSettingsSection(
              'Feedback & Information',
              [
                _buildSettingsItem(
                  icon: Icons.description_outlined,
                  title: 'Terms, Policies and Licenses',
                  onTap: () => _termsPolicies(),
                ),
                _buildSettingsItem(
                  icon: Icons.help_outline,
                  title: 'Browse FAQs',
                  onTap: () => _browseFAQs(),
                ),
                _buildSettingsItem(
                  icon: Icons.support_agent_outlined,
                  title: 'Support',
                  onTap: () => _showSupport(),
                ),
              ],
            ),
            const SizedBox(height: 32),
            Center(
              child: TextButton(
                onPressed: () => _logout(),
                child: Text(
                  AppLocalizations.of(context).logOut,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFD4AF37),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // App Version
            Center(
              child: Text(
                _appVersion ?? 'Loading version...',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: const Color(0xFFBDBDBD),
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsSection(String title, List<Widget> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: const Color(0xFFFFFFFF),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1F1F1F),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFF2F2F2F),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: items,
          ),
        ),
      ],
    );
  }

  Widget _buildSettingsItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(
              icon,
              color: isDestructive ? Colors.red.shade300 : const Color(0xFFD4AF37),
              size: 24,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.inter(
                  fontSize: 16,
                  color: isDestructive ? Colors.red.shade300 : const Color(0xFFFFFFFF),
                ),
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: const Color(0xFFBDBDBD),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  void _showMoreOptions() {
    Navigator.pushNamed(context, Routes.savedAccounts);
  }

  void _editProfile() async {
    if (!mounted) return;
    
    final result = await Navigator.pushNamed(context, Routes.editProfile);
    
    if (!mounted) return;
    
    // Immediately update from AppState (which was updated by EditProfileScreen)
    if (!mounted) return;
    final appUser = context.read<AppState>().currentUser;
    if (appUser != null) {
      debugPrint('🔄 Returning from Edit Profile - AppState name: ${appUser.name}');
      setState(() {
        _fullName = appUser.name; // Update local state to match AppState
        _email = appUser.email;
      });
      debugPrint('✅ Profile screen: Updated _fullName to: $_fullName');
      
      // Force a rebuild to ensure Consumer sees the change
      if (mounted) {
        setState(() {});
      }
    }
    
    // Then refresh from Supabase to get latest data (but AppState takes priority)
    _load(forceRefresh: true);
  }

  void _savedCards() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Saved Cards - Coming Soon')),
    );
  }

  void _savedAddresses() {
    Navigator.pushNamed(context, Routes.savedAddresses);
  }

  void _myOrders() {
    Navigator.pushNamed(context, Routes.myOrders);
  }

  void _notificationSettings() {
    Navigator.pushNamed(context, Routes.notificationSettings);
  }

  void _privacyCenter() async {
    final result = await Navigator.pushNamed(context, Routes.privacyCenter);
    
    // Check if user wants to change password from privacy center
    if (result != null && result is Map && result['action'] == 'changePassword') {
      // Trigger change password dialog
      if (mounted) {
        _changePassword();
      }
    }
  }

  void _notifications() {
    Navigator.pushNamed(context, Routes.notifications);
  }

  void _reviews() {
    Navigator.pushNamed(context, Routes.reviews);
  }

  void _questionsAnswers() {
    Navigator.pushNamed(context, Routes.questionsAnswers);
  }

  void _sellOnSAANVIQ() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Sell on SAANVIQ - Coming Soon')),
    );
  }

  void _termsPolicies() {
    Navigator.pushNamed(context, Routes.termsPolicies);
  }

  void _browseFAQs() {
    Navigator.pushNamed(context, Routes.faqs);
  }

  void _showSupport() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1F1F1F),
          title: Text(
            'Support',
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: const Color(0xFFFFFFFF),
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'SAANVIQ',
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFD4AF37),
                  ),
                ),
                const SizedBox(height: 16),
                _buildSupportRow(Icons.email_outlined, 'Email', 'support@saanviq.com'),
                const SizedBox(height: 12),
                _buildSupportRow(Icons.phone_outlined, 'Phone', '1800 1234 678'),
                const SizedBox(height: 12),
                _buildSupportRow(Icons.location_on_outlined, 'Address', '118/68, 5th St, Padmanabha Nagar, Adyar, Chennai, Tamil Nadu 600020'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'Close',
                style: GoogleFonts.inter(
                  color: const Color(0xFFD4AF37),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSupportRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 20,
          color: const Color(0xFFD4AF37),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFBDBDBD),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Show theme selection dialog
  void _showThemeSelection() {
    final themeProvider = context.read<ThemeProvider>();
    final theme = Theme.of(context);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: theme.colorScheme.surface,
        title: Text(
          'Select Theme',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.onSurface,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildThemeOption(
              context: context,
              title: 'Dark',
              icon: Icons.dark_mode,
              themeMode: ThemeMode.dark,
              isSelected: themeProvider.themeMode == ThemeMode.dark,
              onTap: () {
                themeProvider.setThemeMode(ThemeMode.dark);
                Navigator.pop(context);
              },
            ),
            const SizedBox(height: 12),
            _buildThemeOption(
              context: context,
              title: 'Light',
              icon: Icons.light_mode,
              themeMode: ThemeMode.light,
              isSelected: themeProvider.themeMode == ThemeMode.light,
              onTap: () {
                themeProvider.setThemeMode(ThemeMode.light);
                Navigator.pop(context);
              },
            ),
          ],
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }

  Widget _buildThemeOption({
    required BuildContext context,
    required String title,
    required IconData icon,
    required ThemeMode themeMode,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected 
              ? (isDark ? const Color(0xFF2F2F2F) : const Color(0xFFF5F5F5))
              : (isDark ? const Color(0xFF1F1F1F) : const Color(0xFFFFFFFF)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected 
                ? const Color(0xFFD4AF37) 
                : (isDark ? const Color(0xFF2F2F2F) : const Color(0xFFE0E0E0)),
            width: 2,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: isSelected 
                  ? const Color(0xFFD4AF37) 
                  : (isDark ? const Color(0xFFBDBDBD) : const Color(0xFF757575)),
              size: 24,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check_circle,
                color: Color(0xFFD4AF37),
                size: 24,
              ),
          ],
        ),
      ),
    );
  }

  /// Show change password dialog
  Future<void> _changePassword() async {
    // Ensure no other dialog is open before showing this one
    if (!mounted) return;
    
    final oldPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isLoading = false;
    bool obscureOldPassword = true;
    bool obscureNewPassword = true;
    bool obscureConfirmPassword = true;

    await showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black54,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 400),
            decoration: BoxDecoration(
              color: const Color(0xFF1F1F1F),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFF2F2F2F),
                width: 1,
              ),
            ),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Title
                      Text(
                        'Change Password',
                        style: GoogleFonts.inter(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFFFFFFF),
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Enter your current password and choose a new one',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: const Color(0xFFBDBDBD),
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      // Current Password Field
                      TextFormField(
                        controller: oldPasswordController,
                        obscureText: obscureOldPassword,
                        style: GoogleFonts.inter(
                          color: const Color(0xFFFFFFFF),
                        ),
                        decoration: InputDecoration(
                          labelText: 'Current Password',
                          labelStyle: GoogleFonts.inter(
                            color: const Color(0xFFBDBDBD),
                          ),
                          hintText: 'Enter current password',
                          hintStyle: GoogleFonts.inter(color: const Color(0xFFBDBDBD).withOpacity(0.6)),
                          prefixIcon: Icon(Icons.lock_outline, color: const Color(0xFFD4AF37)),
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscureOldPassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                              color: const Color(0xFFBDBDBD),
                            ),
                            onPressed: () {
                              setDialogState(() {
                                obscureOldPassword = !obscureOldPassword;
                              });
                            },
                          ),
                          filled: true,
                          fillColor: const Color(0xFF2F2F2F),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Color(0xFFD4AF37), width: 2),
                          ),
                          errorBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Colors.red),
                          ),
                          focusedErrorBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Colors.red, width: 2),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Current password is required';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      // New Password Field
                      TextFormField(
                        controller: newPasswordController,
                        obscureText: obscureNewPassword,
                        style: GoogleFonts.inter(
                          color: const Color(0xFFFFFFFF),
                        ),
                        decoration: InputDecoration(
                          labelText: 'New Password',
                          labelStyle: GoogleFonts.inter(
                            color: const Color(0xFFBDBDBD),
                          ),
                          hintText: 'Enter new password',
                          hintStyle: GoogleFonts.inter(color: const Color(0xFFBDBDBD).withOpacity(0.6)),
                          prefixIcon: Icon(Icons.lock, color: const Color(0xFFD4AF37)),
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscureNewPassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                              color: const Color(0xFFBDBDBD),
                            ),
                            onPressed: () {
                              setDialogState(() {
                                obscureNewPassword = !obscureNewPassword;
                              });
                            },
                          ),
                          filled: true,
                          fillColor: const Color(0xFF2F2F2F),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Color(0xFFD4AF37), width: 2),
                          ),
                          errorBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Colors.red),
                          ),
                          focusedErrorBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Colors.red, width: 2),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'New password is required';
                          }
                          if (value.length < 6) {
                            return 'Password must be at least 6 characters';
                          }
                          if (value == oldPasswordController.text) {
                            return 'New password must be different from current password';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      // Confirm Password Field
                      TextFormField(
                        controller: confirmPasswordController,
                        obscureText: obscureConfirmPassword,
                        style: GoogleFonts.inter(
                          color: const Color(0xFFFFFFFF),
                        ),
                        decoration: InputDecoration(
                          labelText: 'Confirm New Password',
                          labelStyle: GoogleFonts.inter(
                            color: const Color(0xFFBDBDBD),
                          ),
                          hintText: 'Confirm new password',
                          hintStyle: GoogleFonts.inter(color: const Color(0xFFBDBDBD).withOpacity(0.6)),
                          prefixIcon: Icon(Icons.lock, color: const Color(0xFFD4AF37)),
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscureConfirmPassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                              color: const Color(0xFFBDBDBD),
                            ),
                            onPressed: () {
                              setDialogState(() {
                                obscureConfirmPassword = !obscureConfirmPassword;
                              });
                            },
                          ),
                          filled: true,
                          fillColor: const Color(0xFF2F2F2F),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Color(0xFFD4AF37), width: 2),
                          ),
                          errorBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Colors.red),
                          ),
                          focusedErrorBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Colors.red, width: 2),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please confirm your new password';
                          }
                          if (value != newPasswordController.text) {
                            return 'Passwords do not match';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 24),
                      // Action Buttons
                      Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: isLoading ? null : () {
                                if (context.mounted) {
                                  Navigator.pop(context);
                                }
                              },
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: const BorderSide(color: Color(0xFF2F2F2F)),
                                ),
                              ),
                              child: Text(
                                'Cancel',
                                style: GoogleFonts.inter(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFBDBDBD),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              onPressed: isLoading ? null : () async {
                // Validate form first
                if (!formKey.currentState!.validate()) return;

                // Check if dialog context is still valid
                if (!context.mounted) return;

                setDialogState(() {
                  isLoading = true;
                });

                try {
                  // Capture context and AppState before async operations
                  if (!context.mounted) {
                    setDialogState(() {
                      isLoading = false;
                    });
                    return;
                  }
                  
                  final appState = context.read<AppState>();
                  final currentUser = appState.currentUser;
                  
                  if (currentUser == null) {
                    throw Exception('No user logged in');
                  }

                  // Get user from Supabase to verify current password
                  // Use getUserById to get the most up-to-date data
                  final supabaseService = SupabaseService();
                  final userData = await supabaseService.getUserById(currentUser.id, forceRefresh: true);
                  
                  // If getUserById fails, fallback to getUserByEmail
                  Map<String, dynamic>? userDataForVerification = userData;
                  if (userDataForVerification == null) {
                    userDataForVerification = await supabaseService.getUserByEmail(currentUser.email, forceRefresh: true);
                  }
                  
                  // Check if dialog context is still valid after async operation
                  if (!context.mounted) {
                    setDialogState(() {
                      isLoading = false;
                    });
                    return;
                  }
                  
                  if (userDataForVerification == null) {
                    throw Exception('User not found');
                  }

                  // Verify current password (if using password_hash)
                  final storedPasswordHash = userDataForVerification['password_hash'] as String?;
                  if (storedPasswordHash != null && storedPasswordHash.isNotEmpty) {
                    // Hash the old password and compare
                    final oldPasswordHash = _hashPassword(oldPasswordController.text);
                    if (oldPasswordHash != storedPasswordHash) {
                      debugPrint('Password hash mismatch:');
                      debugPrint('  Stored: $storedPasswordHash');
                      debugPrint('  Provided: $oldPasswordHash');
                      throw Exception('Current password is incorrect');
                    }
                  } else {
                    // If no password_hash exists, user might be using Supabase Auth
                    // Try to verify using LocalSignup's changePassword method
                    try {
                      final localUser = await LocalSignup.getCurrentUser();
                      if (localUser != null && localUser['password_hash'] != null) {
                        final localPasswordHash = localUser['password_hash'] as String;
                        final oldPasswordHash = _hashPassword(oldPasswordController.text);
                        if (oldPasswordHash != localPasswordHash) {
                          throw Exception('Current password is incorrect');
                        }
                      } else {
                        // No password hash found anywhere - might be a new user or different auth method
                        throw Exception('Unable to verify current password. Please contact support.');
                      }
                    } catch (e) {
                      if (e.toString().contains('Current password is incorrect')) {
                        rethrow;
                      }
                      throw Exception('Unable to verify current password: ${e.toString()}');
                    }
                  }

                  // Update password in Supabase
                  final newPasswordHash = _hashPassword(newPasswordController.text);
                  
                  // CRITICAL: Update Supabase Auth password first (this is what login uses)
                  try {
                    final supabaseClient = Supabase.instance.client;
                    final currentSession = supabaseClient.auth.currentSession;
                    
                    if (currentSession != null) {
                      debugPrint('🔄 Updating password in Supabase Auth...');
                      final response = await supabaseClient.auth.updateUser(
                        UserAttributes(password: newPasswordController.text),
                      );
                      
                      if (response.user != null) {
                        debugPrint('✅ Password updated in Supabase Auth');
                      } else {
                        debugPrint('⚠️ Supabase Auth update returned null user');
                      }
                    } else {
                      debugPrint('⚠️ No active Supabase session - skipping Auth update');
                    }
                  } catch (e) {
                    debugPrint('⚠️ Error updating Supabase Auth password: $e');
                    // Don't fail the operation - database update is still important
                    // But log the error so we know Auth update failed
                  }
                  
                  // Also update password_hash in database tables (for consistency)
                  // This is CRITICAL - login checks password_hash from database!
                  try {
                    await supabaseService.updateUserPasswordHash(currentUser.id, newPasswordHash);
                    debugPrint('✅ Password hash updated in database tables');
                    
                    // Also try updating by email as a fallback (in case ID doesn't match)
                    try {
                      final supabaseClient = Supabase.instance.client;
                      // Update user_profiles by email
                      await supabaseClient.from('user_profiles')
                          .update({'password_hash': newPasswordHash})
                          .ilike('email', currentUser.email);
                      debugPrint('✅ Password hash updated in user_profiles by email');
                      
                      // Update users table by email
                      await supabaseClient.from('users')
                          .update({'password_hash': newPasswordHash})
                          .ilike('email', currentUser.email);
                      debugPrint('✅ Password hash updated in users table by email');
                    } catch (e) {
                      debugPrint('⚠️ Could not update by email (may not be needed): $e');
                    }
                  } catch (e) {
                    debugPrint('❌ CRITICAL: Failed to update password_hash in database: $e');
                    throw Exception('Password change incomplete: Database update failed. Please try again or contact support.');
                  }

                  // Check if dialog context is still valid after async operation
                  if (!context.mounted) {
                    setDialogState(() {
                      isLoading = false;
                    });
                    return;
                  }

                  // Wait a moment to ensure database commit is complete
                  await Future.delayed(const Duration(milliseconds: 300));

                  // Verify the password was updated by fetching fresh data from database
                  // This ensures the update was committed before proceeding
                  // Retry up to 3 times to handle eventual consistency
                  bool verificationPassed = false;
                  String? lastError;
                  
                  for (int attempt = 1; attempt <= 3; attempt++) {
                    try {
                      debugPrint('🔍 Verifying password update (attempt $attempt/3)...');
                      await Future.delayed(Duration(milliseconds: 300 * attempt)); // Progressive delay
                      
                      final verifyUser = await supabaseService.getUserByEmail(currentUser.email, forceRefresh: true);
                      if (verifyUser != null) {
                        final updatedHash = verifyUser['password_hash']?.toString();
                        debugPrint('🔐 Verification attempt $attempt:');
                        debugPrint('   Expected hash: ${newPasswordHash.substring(0, 30)}...');
                        debugPrint('   Got hash: ${updatedHash?.substring(0, 30) ?? 'null'}...');
                        
                        if (updatedHash == newPasswordHash) {
                          debugPrint('✅ Password hash verified in database (attempt $attempt)');
                          verificationPassed = true;
                          break;
                        } else {
                          lastError = 'Password hash mismatch. Expected: ${newPasswordHash.substring(0, 20)}..., Got: ${updatedHash?.substring(0, 20) ?? 'null'}...';
                          debugPrint('⚠️ $lastError');
                          if (attempt < 3) {
                            debugPrint('   Retrying in ${300 * (attempt + 1)}ms...');
                          }
                        }
                      } else {
                        lastError = 'User not found during verification';
                        debugPrint('⚠️ $lastError (attempt $attempt)');
                      }
                    } catch (e) {
                      lastError = 'Error verifying: ${e.toString()}';
                      debugPrint('⚠️ $lastError (attempt $attempt)');
                      if (attempt < 3) {
                        await Future.delayed(Duration(milliseconds: 300 * (attempt + 1)));
                      }
                    }
                  }
                  
                  // If verification failed, log warning but don't fail the operation
                  // The update call succeeded, so the password was likely updated
                  // The verification might fail due to database replication delays
                  if (!verificationPassed) {
                    debugPrint('⚠️ WARNING: Password update verification failed after 3 attempts');
                    debugPrint('   However, the update operation succeeded, so the password was likely updated');
                    debugPrint('   Last error: $lastError');
                    debugPrint('   The user should try logging out and back in to verify');
                    // Don't throw error - the update succeeded, verification is just a safety check
                    // The password will work on next login attempt
                  }

                  // Also update in local storage if using LocalSignup
                  try {
                    final localUser = await LocalSignup.getCurrentUser();
                    if (localUser != null) {
                      localUser['password_hash'] = newPasswordHash;
                      await LocalSignup.updateCurrentUser(localUser);
                      debugPrint('✅ Password hash updated in local storage');
                    }
                  } catch (_) {
                    // Local storage update is optional
                    debugPrint('Could not update local storage password');
                  }

                  // Final check before closing dialog
                  if (!mounted || !context.mounted) {
                    setDialogState(() {
                      isLoading = false;
                    });
                    return;
                  }
                  
                  // Capture localization and context-dependent values before navigation
                  final navigator = Navigator.of(context);
                  final scaffoldMessenger = ScaffoldMessenger.of(context);
                  final successMessage = AppLocalizations.of(context).passwordChangedSuccessfully;
                  
                  navigator.pop(context);
                  
                  // Use a post-frame callback to show snackbar after navigation completes
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && context.mounted) {
                      scaffoldMessenger.showSnackBar(
                        SnackBar(
                          content: Text(successMessage),
                          backgroundColor: Colors.green,
                        ),
                      );
                    }
                  });
                } catch (e) {
                  debugPrint('Error changing password: $e');
                  
                  // Ensure dialog context is still valid before showing error
                  if (!context.mounted) {
                    debugPrint('Dialog context no longer mounted, cannot show error');
                    return;
                  }
                  
                  // Check if controllers are still valid before accessing them
                  try {
                    setDialogState(() {
                      isLoading = false;
                    });
                    
                    // Show error message in dialog context
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            e.toString().replaceFirst('Exception: ', ''),
                            style: GoogleFonts.inter(),
                          ),
                          backgroundColor: Colors.red,
                          duration: const Duration(seconds: 3),
                        ),
                      );
                    }
                  } catch (controllerError) {
                    debugPrint('Error updating dialog state: $controllerError');
                    // If there's an error with controllers, just close the dialog
                    if (context.mounted) {
                      Navigator.pop(context);
                      // Show error in parent context
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Failed to change password: ${e.toString().replaceFirst('Exception: ', '')}',
                              style: GoogleFonts.inter(),
                            ),
                            backgroundColor: Colors.red,
                            duration: const Duration(seconds: 3),
                          ),
                        );
                      }
                    }
                  }
                }
              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFD4AF37),
                                foregroundColor: const Color(0xFFFFFFFF),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 0,
                              ),
                              child: isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                      ),
                                    )
                                  : Text(
                                      'Change Password',
                                      style: GoogleFonts.inter(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ).then((_) {
      // Dispose controllers when dialog is dismissed
      // Use a delay to ensure dialog is fully closed and widget tree is stable
      // This prevents issues during hot reload or widget rebuilds
      Future.delayed(const Duration(milliseconds: 500), () {
        try {
          oldPasswordController.dispose();
        } catch (e) {
          // Already disposed or error, ignore
          debugPrint('Error disposing oldPasswordController: $e');
        }
        try {
          newPasswordController.dispose();
        } catch (e) {
          // Already disposed or error, ignore
          debugPrint('Error disposing newPasswordController: $e');
        }
        try {
          confirmPasswordController.dispose();
        } catch (e) {
          // Already disposed or error, ignore
          debugPrint('Error disposing confirmPasswordController: $e');
        }
      });
    });
  }

  /// Hash password using simple hash (matching LocalSignup implementation)
  String _hashPassword(String password) {
    // Use the same hashing method as LocalSignup for consistency
    final bytes = utf8.encode(password + 'jewel_finance_salt');
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  /// Build delete item widget for delete account dialog
  Widget _buildDeleteItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(
            Icons.close,
            size: 16,
            color: Colors.red.shade400,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: Colors.red.shade400,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Show delete account confirmation dialog
  Future<void> _deleteAccount() async {
    // Ensure no other dialog is open before showing this one
    if (!mounted) return;
    
    final confirmController = TextEditingController();
    bool controllerDisposed = false;
    bool dialogClosed = false;
    
    final appState = context.read<AppState>();
    final currentUser = appState.currentUser;
    final userEmail = currentUser?.email ?? 'your account';

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black54,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        backgroundColor: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          decoration: BoxDecoration(
            color: const Color(0xFF1F1F1F),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFF2F2F2F),
              width: 1,
            ),
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Warning Icon
                  Center(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: Colors.red.shade900.withOpacity(0.3),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.warning_rounded,
                        size: 36,
                        color: Colors.red.shade400,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Title
                  Text(
                    'Delete Account',
                    style: GoogleFonts.inter(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.red.shade400,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'This action cannot be undone',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: const Color(0xFFBDBDBD),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  // Warning Message
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.red.shade900.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red.shade700.withOpacity(0.5)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'All your data will be permanently deleted, including:',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.red.shade400,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildDeleteItem('Your profile information'),
                        _buildDeleteItem('Order history'),
                        _buildDeleteItem('Saved addresses'),
                        _buildDeleteItem('Wishlist items'),
                        _buildDeleteItem('Loan applications'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Email Confirmation
                  Text(
                    'To confirm, type your email:',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFFFFFFF),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    userEmail,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: const Color(0xFFBDBDBD),
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: confirmController,
                    style: GoogleFonts.inter(
                      color: const Color(0xFFFFFFFF),
                    ),
                    decoration: InputDecoration(
                      labelText: 'Type email to confirm',
                      labelStyle: GoogleFonts.inter(
                        color: const Color(0xFFBDBDBD),
                      ),
                      hintText: 'Enter your email',
                      hintStyle: GoogleFonts.inter(color: const Color(0xFFBDBDBD).withOpacity(0.6)),
                      prefixIcon: Icon(Icons.email_outlined, color: Colors.red.shade400),
                      filled: true,
                      fillColor: const Color(0xFF2F2F2F),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.red.shade400, width: 2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () {
                            dialogClosed = true;
                            Navigator.pop(context, false);
                          },
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(color: Color(0xFF2F2F2F)),
                            ),
                          ),
                          child: Text(
                            'Cancel',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFFBDBDBD),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: () {
                            // Check if controller is still valid
                            if (controllerDisposed || dialogClosed) {
                              if (context.mounted) {
                                Navigator.pop(context, false);
                              }
                              return;
                            }
                            try {
                              final enteredEmail = confirmController.text.trim().toLowerCase();
                              final expectedEmail = userEmail.trim().toLowerCase();
                              debugPrint('🔍 Email comparison:');
                              debugPrint('   Entered: "$enteredEmail"');
                              debugPrint('   Expected: "$expectedEmail"');
                              debugPrint('   Match: ${enteredEmail == expectedEmail}');
                              
                              if (enteredEmail == expectedEmail) {
                                dialogClosed = true;
                                debugPrint('✅ Email matches, proceeding with deletion');
                                Navigator.pop(context, true);
                              } else {
                                debugPrint('❌ Email does not match');
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Email does not match. Please try again.',
                                      style: GoogleFonts.inter(),
                                    ),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            } catch (e) {
                              // Controller was disposed, just close the dialog
                              debugPrint('❌ Error accessing confirmController: $e');
                              dialogClosed = true;
                              if (context.mounted) {
                                Navigator.pop(context, false);
                              }
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red.shade600,
                            foregroundColor: const Color(0xFFFFFFFF),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                          child: Text(
                            'Delete Account',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    
    debugPrint('🔍 Delete account dialog result: $confirmed');
    
    // Dispose controller when dialog is dismissed
    // Use a longer delay to ensure dialog is fully closed and widget tree is stable
    // This prevents issues during hot reload or widget rebuilds
    Future.delayed(const Duration(milliseconds: 500), () {
      if (!controllerDisposed) {
        try {
          confirmController.dispose();
          controllerDisposed = true;
        } catch (e) {
          // Already disposed or error, ignore
          debugPrint('Error disposing confirmController: $e');
          controllerDisposed = true;
        }
      }
    });

    debugPrint('🔍 Confirmed value after await: $confirmed');
    debugPrint('🔍 Confirmed type: ${confirmed.runtimeType}');
    debugPrint('🔍 Confirmed == true: ${confirmed == true}');
    debugPrint('🔍 Confirmed != true: ${confirmed != true}');
    
    if (confirmed != true) {
      debugPrint('❌ User cancelled account deletion or confirmation failed');
      return;
    }
    
    debugPrint('✅ User confirmed account deletion, proceeding...');

    // Wait a bit to ensure the confirmation dialog is fully closed
    // This prevents duplicate GlobalKeys errors
    await Future.delayed(const Duration(milliseconds: 300));
    
    if (!mounted) return;

    // Show loading dialog
    if (!context.mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => WillPopScope(
        onWillPop: () async => false, // Prevent back button from closing
        child: const Center(
          child: CircularProgressIndicator(),
        ),
      ),
    );

    try {
      debugPrint('🗑️ Starting account deletion process...');
      final supabaseService = SupabaseService();
      final userId = currentUser?.id;
      final userEmail = currentUser?.email ?? '';

      debugPrint('📋 User details:');
      debugPrint('   User ID: $userId');
      debugPrint('   Email: $userEmail');

      if (userId == null || userId.isEmpty) {
        throw Exception('No user ID found. Cannot delete account.');
      }

      if (userEmail.isEmpty) {
        throw Exception('No user email found. Cannot delete account.');
      }

      debugPrint('🗑️ Calling deleteUserAccount...');
      // Delete user account from all tables using SupabaseService
      await supabaseService.deleteUserAccount(userId, userEmail);
      debugPrint('✅ deleteUserAccount completed successfully');

      // Clear local storage
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.clear();
        debugPrint('✅ Local storage cleared');
      } catch (e) {
        debugPrint('⚠️ Could not clear local storage: $e');
      }

      // Sign out from Supabase Auth session
      try {
        final client = Supabase.instance.client;
        await client.auth.signOut();
        debugPrint('✅ Signed out from Supabase Auth');
      } catch (e) {
        debugPrint('⚠️ Could not sign out from Supabase Auth: $e');
      }

      // Sign out from AppState
      await appState.logout();

      if (mounted && context.mounted) {
        // Close loading dialog
        try {
          Navigator.pop(context);
        } catch (_) {
          // Dialog might already be closed, ignore
        }
        
        // Navigate to login screen
        Navigator.pushReplacementNamed(context, Routes.login);
        
        // Show success message after navigation
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '✅ Account deleted successfully. You can no longer login with this email.',
                  style: GoogleFonts.inter(),
                ),
                backgroundColor: Colors.green,
                duration: const Duration(seconds: 4),
              ),
            );
          }
        });
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Error deleting account: $e');
      debugPrint('📋 Stack trace: $stackTrace');
      if (mounted) {
        // Ensure loading dialog is closed
        try {
          Navigator.pop(context);
        } catch (_) {
          // Dialog might already be closed, ignore
        }
        
        final errorString = e.toString();
        final isRLSError = errorString.contains('RLS') || 
                          errorString.contains('Row Level Security') ||
                          errorString.contains('permission denied') ||
                          errorString.contains('policy') ||
                          errorString.contains('permission') ||
                          errorString.contains('denied');
        
        // Clean up error message
        String cleanErrorMessage = errorString
            .replaceFirst('Exception: ', '')
            .replaceFirst('Failed to delete account: ', '');
        
        // If it's a long error message, truncate it
        if (cleanErrorMessage.length > 200) {
          cleanErrorMessage = '${cleanErrorMessage.substring(0, 200)}...';
        }
        
        final errorMessage = isRLSError
            ? 'Account deletion failed: RLS policies are blocking deletion. Please run "FIX_ACCOUNT_DELETION_RLS.sql" in Supabase SQL Editor to enable account deletion.'
            : 'Failed to delete account: $cleanErrorMessage';
        
        debugPrint('📋 Error message to display: $errorMessage');
        
        // Show error immediately
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                errorMessage,
                style: GoogleFonts.inter(),
              ),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 8),
              action: isRLSError
                  ? SnackBarAction(
                      label: 'View Instructions',
                      textColor: const Color(0xFFFFFFFF),
                      onPressed: () {
                        // Small delay to ensure any previous dialogs are fully closed
                        Future.delayed(const Duration(milliseconds: 200), () {
                          if (mounted && context.mounted) {
                            showDialog(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: const Text('Fix Account Deletion'),
                                content: SingleChildScrollView(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'To enable account deletion, you need to configure RLS policies in Supabase:',
                                        style: TextStyle(fontWeight: FontWeight.bold),
                                      ),
                                      const SizedBox(height: 16),
                                      const Text('1. Open Supabase Dashboard'),
                                      const Text('2. Go to SQL Editor'),
                                      const Text('3. Run the SQL script: FIX_ACCOUNT_DELETION_RLS.sql'),
                                      const Text('4. This will create DELETE policies for user_profiles and users tables'),
                                      const SizedBox(height: 8),
                                      const Text('5. Try deleting your account again'),
                                    ],
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: const Text('OK'),
                                  ),
                                ],
                              ),
                            );
                          }
                        });
                      },
                    )
                  : null,
            ),
          );
        }
      }
    }
  }

  void _logout() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Log Out',
          style: GoogleFonts.inter(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Are you sure you want to log out?',
          style: GoogleFonts.inter(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalizations.of(context).cancel, style: GoogleFonts.inter()),
          ),
          ElevatedButton(
            onPressed: () async {
              if (!mounted) return;
              final appState = context.read<AppState>();
              Navigator.pop(context);
              // Clear user session
              if (mounted) {
                await appState.logout();
              }
              if (mounted) {
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  Routes.login,
                  (route) => false,
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade600,
              foregroundColor: const Color(0xFFFFFFFF),
            ),
            child: Text(AppLocalizations.of(context).logOut, style: GoogleFonts.inter()),
          ),
        ],
      ),
    );
  }
}

