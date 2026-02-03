import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';
import '../../app_state.dart';
import '../../data/supabase_service.dart';
import '../../l10n/app_localizations.dart';
import '../auth/local_signup.dart';
import 'image_preview_crop_screen.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  
  bool _loading = true;
  bool _saving = false;
  bool _uploadingImage = false;
  String? _error;
  String? _success;
  String? _avatarUrl;
  final ImagePicker _imagePicker = ImagePicker();
  AppState? _appState; // Save reference to AppState for safe disposal

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _loadAvatarUrlFromCache();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Save AppState reference when dependencies are available
    if (_appState == null) {
      _appState = context.read<AppState>();
      _appState?.addListener(_onAppStateChanged);
    }
    // Reload avatar when screen comes back into focus
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadAvatarUrlFromCache();
      }
    });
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
          debugPrint('📸 Edit Profile: Loaded avatar URL from cache: $_avatarUrl');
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
          debugPrint('💾 Edit Profile: Saved avatar URL to cache: $avatarUrl');
        } else {
          await prefs.remove('avatar_url_${appUser.id}');
          debugPrint('🗑️ Edit Profile: Removed avatar URL from cache');
        }
      }
    } catch (e) {
      debugPrint('❌ Error saving avatar URL to cache: $e');
    }
  }
  
  void _onAppStateChanged() {
    // Update name field if AppState name changed
    // Check if widget is still mounted before accessing context
    if (!mounted) return;
    
    try {
      final appUser = context.read<AppState>().currentUser;
      if (appUser != null && _nameController.text != appUser.name) {
        debugPrint('🔄 Edit Profile: AppState name changed to ${appUser.name}, updating field');
        if (mounted) {
          setState(() {
            _nameController.text = appUser.name;
          });
        }
      }
    } catch (e) {
      // Widget is deactivated, ignore
      debugPrint('⚠️ Edit Profile: Cannot access context in _onAppStateChanged: $e');
    }
  }

  @override
  void dispose() {
    // Remove listener to prevent memory leaks using saved reference
    _appState?.removeListener(_onAppStateChanged);
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _loadUserData() async {
    final appUser = context.read<AppState>().currentUser;
    
    if (appUser == null) {
      setState(() {
        _nameController.text = '';
        _emailController.text = '';
        _phoneController.text = '';
        _loading = false;
      });
      return;
    }
    
    // Set email from AppState immediately (always available)
    setState(() {
      _emailController.text = appUser.email;
      _nameController.text = appUser.name.isNotEmpty ? appUser.name : '';
      _loading = true; // Show loading while fetching from Supabase
    });
    debugPrint('📝 Edit Profile: Loaded from AppState - Name: ${appUser.name}, Email: ${appUser.email}');
    
    // Fetch from Supabase to get complete user data (name, phone, etc.)
    final sb = SupabaseService();
    if (sb.isConfigured) {
      try {
        debugPrint('🔍 Edit Profile: Fetching user data from Supabase for ID: ${appUser.id}');
        Map<String, dynamic>? row = await sb.getUserById(appUser.id, forceRefresh: true);
        
        // If not found by ID, try by email as fallback
        if (row == null) {
          debugPrint('⚠️ User not found by ID, trying by email: ${appUser.email}');
          row = await sb.getUserByEmail(appUser.email);
        }
        
        if (mounted && row != null) {
          final supabaseName = row['full_name'] as String? ?? row['name'] as String?;
          final supabasePhone = row['phone'] as String?;
          final supabaseEmail = row['email'] as String?;
          
          debugPrint('📝 Edit Profile: Fetched from Supabase:');
          debugPrint('   - Name: $supabaseName');
          debugPrint('   - Phone: $supabasePhone (type: ${supabasePhone.runtimeType})');
          debugPrint('   - Email: $supabaseEmail');
          debugPrint('   - Full row keys: ${row.keys.toList()}');
          
          // Also try to get phone from user_profiles if not in main row
          String? phoneNumber = supabasePhone;
          if ((phoneNumber == null || phoneNumber.isEmpty) && sb.isConfigured) {
            try {
              // Try fetching directly from user_profiles table
              final userId = appUser.id;
              final userProfile = await sb.getUserById(userId, forceRefresh: true);
              if (userProfile != null) {
                final profilePhone = userProfile['phone'] as String?;
                if (profilePhone != null && profilePhone.isNotEmpty) {
                  phoneNumber = profilePhone;
                  debugPrint('📱 Found phone in user_profiles via getUserById: $phoneNumber');
                }
              }
            } catch (e) {
              debugPrint('⚠️ Error fetching phone from user_profiles: $e');
            }
          }
          
          setState(() {
            // Update name from Supabase if available, otherwise keep AppState value
            if (supabaseName != null && supabaseName.isNotEmpty) {
              _nameController.text = supabaseName;
              debugPrint('✅ Updated name from Supabase: $supabaseName');
            } else if (appUser.name.isNotEmpty) {
              // Keep AppState name if Supabase doesn't have it
              _nameController.text = appUser.name;
              debugPrint('✅ Using AppState name: ${appUser.name}');
            } else {
              _nameController.text = '';
              debugPrint('⚠️ No name found anywhere');
            }
            
            // Update phone from Supabase or user_profiles
            if (phoneNumber != null && phoneNumber.isNotEmpty) {
              _phoneController.text = phoneNumber;
              debugPrint('✅ Updated phone from database: $phoneNumber');
            } else {
              _phoneController.text = '';
              debugPrint('⚠️ No phone number found in database');
            }
            
            // Update email if Supabase has a different one
            if (supabaseEmail != null && supabaseEmail.isNotEmpty && supabaseEmail != appUser.email) {
              _emailController.text = supabaseEmail;
              debugPrint('✅ Updated email from Supabase: $supabaseEmail');
            }
            
            _loading = false;
          });
        } else {
          debugPrint('⚠️ No user data found in Supabase for ID: ${appUser.id} or email: ${appUser.email}');
          if (mounted) {
            setState(() {
              _loading = false;
            });
          }
        }
      } catch (e) {
        debugPrint('❌ Error loading user data from Supabase: $e');
        if (mounted) {
          setState(() {
            _loading = false;
            // Keep AppState values as fallback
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

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
      _error = null;
      _success = null;
    });

    try {
      final appUser = context.read<AppState>().currentUser;
      final sb = SupabaseService();
      
      if (appUser == null) {
        throw Exception('No current user found');
      }

      // Normalize phone number (remove non-digit characters for storage)
      final phoneNumber = _phoneController.text.trim();
      final normalizedPhone = phoneNumber.replaceAll(RegExp(r'\D'), '');
      
      // Update user profile in Supabase
      await sb.updateUserProfile(
        appUser.id,
        fullName: _nameController.text.trim(),
        phone: normalizedPhone.isNotEmpty ? normalizedPhone : null,
      );
      
      debugPrint('✅ Profile update initiated:');
      debugPrint('   Name: ${_nameController.text.trim()}');
      debugPrint('   Phone: $normalizedPhone');

      // Immediately update AppState with the new name (don't wait for Supabase)
      // This ensures the UI updates instantly
      final newName = _nameController.text.trim();
      final updatedUser = AppUser(
        id: appUser.id,
        email: appUser.email,
        name: newName,
        role: appUser.role,
      );
      
      // Get AppState reference
      final appState = context.read<AppState>();
      
      // Update AppState and verify it was set
      appState.setUser(updatedUser);
      
      // Verify the update worked
      final verifyUser = appState.currentUser;
      debugPrint('✅ Immediately updated AppState with name: $newName');
      debugPrint('   Old name was: ${appUser.name}');
      debugPrint('   New name is: $newName');
      debugPrint('   AppState.currentUser after update: ${verifyUser?.name}');
      debugPrint('   Update successful: ${verifyUser?.name == newName}');
      
      // Force a small delay to ensure notifyListeners() has propagated
      await Future.delayed(const Duration(milliseconds: 100));
      
      // Then verify with Supabase (in background, don't block)
      // Wait longer to ensure Supabase cache has cleared
      Future.delayed(const Duration(seconds: 2), () async {
        try {
          final updatedUserData = await sb.getUserById(appUser.id, forceRefresh: true);
          if (updatedUserData != null) {
            final supabaseName = updatedUserData['full_name'] as String?;
            debugPrint('🔍 Background verification: Supabase name = $supabaseName, Expected = $newName');
            if (supabaseName != null && supabaseName == newName) {
              // Supabase matches what we saved - good!
              debugPrint('✅ Supabase verified: name matches saved value');
            } else if (supabaseName != null && supabaseName != newName) {
              // Supabase still has old data - might be cache, don't overwrite AppState
              debugPrint('⚠️ Supabase still shows old name ($supabaseName), likely cache. Keeping AppState value ($newName)');
            }
          }
        } catch (e) {
          debugPrint('⚠️ Could not verify update with Supabase: $e');
        }
      });

      // Update the saved session in SharedPreferences so changes persist after app restart
      final currentSession = await LocalSignup.getCurrentUser();
      if (currentSession != null && currentSession['id'] == appUser.id) {
        // Update the session data with new values (use form values since we just saved them)
        currentSession['full_name'] = newName;
        if (normalizedPhone.isNotEmpty) {
          currentSession['phone'] = normalizedPhone;
        }
        // Save updated session
        await LocalSignup.updateCurrentUser(currentSession);
        debugPrint('✅ Updated local session with new profile data');
        debugPrint('   Session name: ${currentSession['full_name']}');
        debugPrint('   Session phone: ${currentSession['phone']}');
        
        // Also update session in background after Supabase verification
        Future.delayed(const Duration(milliseconds: 600), () async {
          try {
            final verifiedData = await sb.getUserById(appUser.id, forceRefresh: true);
            if (verifiedData != null) {
              final session = await LocalSignup.getCurrentUser();
              if (session != null && session['id'] == appUser.id) {
                session['full_name'] = verifiedData['full_name'] ?? newName;
                if (verifiedData['phone'] != null) {
                  session['phone'] = verifiedData['phone'];
                }
                await LocalSignup.updateCurrentUser(session);
                debugPrint('✅ Verified and updated session with Supabase data');
              }
            }
          } catch (e) {
            debugPrint('⚠️ Could not verify session update: $e');
          }
        });
      }

      setState(() {
        _saving = false;
        _success = 'Profile updated successfully!';
      });

      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated successfully!'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );

      // Wait a moment to ensure AppState update has propagated to all listeners
      // Then navigate back so Profile screen can show updated data
      await Future.delayed(const Duration(milliseconds: 300));
      if (mounted) {
        // Verify AppState one more time before navigating
        final finalCheck = context.read<AppState>().currentUser;
        debugPrint('🔍 Final check before navigation: AppState name = ${finalCheck?.name}');
        Navigator.pop(context, true); // Pass true to indicate successful update
      }

    } catch (e) {
      debugPrint('❌ Error saving profile: $e');
      setState(() {
        _saving = false;
        _error = 'Failed to update profile. Please check your internet connection and try again.';
      });
      
      // Show error message to user
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update profile: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        title: Text(
          'Edit Profile',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            color: const Color(0xFFFFFFFF),
          ),
        ),
        backgroundColor: const Color(0xFFD4AF37),
        foregroundColor: const Color(0xFFFFFFFF),
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back, color: const Color(0xFFFFFFFF)),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Profile Picture Section
                    Center(
                      child: Column(
                        children: [
                          const SizedBox(height: 20),
                          GestureDetector(
                            onTap: _pickProfileImage,
                            child: Stack(
                              children: [
                                CircleAvatar(
                                  radius: 50,
                                  backgroundColor: const Color(0xFFE5C158),
                                  child: _avatarUrl != null && _avatarUrl!.isNotEmpty
                                      ? ClipOval(
                                          child: Image.network(
                                            _avatarUrl!,
                                            width: 100,
                                            height: 100,
                                            fit: BoxFit.cover,
                                            errorBuilder: (context, error, stackTrace) {
                                              return _buildPlaceholderAvatar();
                                            },
                                            loadingBuilder: (context, child, loadingProgress) {
                                              if (loadingProgress == null) return child;
                                              return const Center(
                                                child: CircularProgressIndicator(
                                                  color: const Color(0xFFD4AF37),
                                                  strokeWidth: 2,
                                                ),
                                              );
                                            },
                                          ),
                                        )
                                      : _buildPlaceholderAvatar(),
                                ),
                                // Camera icon overlay
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFD4AF37),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: const Color(0xFFFFFFFF),
                                        width: 2,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.camera_alt,
                                      size: 18,
                                      color: const Color(0xFFFFFFFF),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            AppLocalizations.of(context).profilePicture,
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: _uploadingImage ? null : _pickProfileImage,
                            icon: Icon(
                              Icons.camera_alt,
                              size: 18,
                              color: _uploadingImage
                                  ? Colors.grey
                                  : const Color(0xFFD4AF37),
                            ),
                            label: Text(
                              _uploadingImage
                                  ? AppLocalizations.of(context).loading
                                  : AppLocalizations.of(context).changeProfilePicture,
                              style: TextStyle(
                                color: _uploadingImage
                                    ? Colors.grey
                                    : const Color(0xFFD4AF37),
                              ),
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFFD4AF37),
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 32),
                    
                    // Form Fields
                    _buildFormField(
                      controller: _nameController,
                      label: 'Full Name',
                      icon: Icons.person_outline,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your full name';
                        }
                        return null;
                      },
                    ),
                    
                    const SizedBox(height: 16),
                    
                    _buildFormField(
                      controller: _emailController,
                      label: 'Email Address',
                      icon: Icons.email_outlined,
                      enabled: false, // Email is usually not editable
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your email';
                        }
                        final emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+');
                        if (!emailRegex.hasMatch(value.trim())) {
                          return 'Please enter a valid email';
                        }
                        return null;
                      },
                    ),
                    
                    const SizedBox(height: 16),
                    
                    _buildFormField(
                      controller: _phoneController,
                      label: 'Phone Number',
                      icon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your phone number';
                        }
                        // Validate phone number format (at least 10 digits)
                        final phoneDigits = value.replaceAll(RegExp(r'\D'), '');
                        if (phoneDigits.length < 10) {
                          return 'Please enter a valid phone number (at least 10 digits)';
                        }
                        return null;
                      },
                    ),
                    
                    const SizedBox(height: 32),
                    
                    // Error/Success Messages
                    if (_error != null)
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline, color: Colors.red.shade600),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _error!,
                                style: GoogleFonts.inter(
                                  color: Colors.red.shade700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    
                    if (_success != null)
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.check_circle_outline, color: Colors.green.shade600),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _success!,
                                style: GoogleFonts.inter(
                                  color: Colors.green.shade700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    
                    // Save Button
                    ElevatedButton(
                      onPressed: _saving ? null : _saveProfile,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD4AF37),
                        foregroundColor: const Color(0xFFFFFFFF),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 2,
                      ),
                      child: _saving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: const Color(0xFFFFFFFF),
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              'Save Changes',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                    
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildFormField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    bool enabled = true,
  }) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      validator: validator,
      style: GoogleFonts.inter(
        fontSize: 16,
        color: enabled ? const Color(0xFFFFFFFF) : const Color(0xFFBDBDBD),
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.inter(
          color: const Color(0xFFBDBDBD),
        ),
        prefixIcon: Icon(
          icon,
          color: enabled ? const Color(0xFFD4AF37) : const Color(0xFFBDBDBD),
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
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
    );
  }
  
  Widget _buildPlaceholderAvatar() {
    return Container(
      color: const Color(0xFFE5C158),
      child: Icon(
        Icons.person,
        size: 50,
        color: const Color(0xFFD4AF37),
      ),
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
                      AppLocalizations.of(context).changeProfilePicture,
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
                    icon: Icons.photo_library,
                    title: 'Choose from Gallery',
                    onTap: () {
                      Navigator.pop(context);
                      _uploadImage(ImageSource.gallery);
                    },
                  ),
                  _buildImagePickerOption(
                    icon: Icons.camera_alt,
                    title: 'Take Photo',
                    onTap: () {
                      Navigator.pop(context);
                      _uploadImage(ImageSource.camera);
                    },
                  ),
                  if (_avatarUrl != null && _avatarUrl!.isNotEmpty)
                    _buildImagePickerOption(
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
                          AppLocalizations.of(context).cancel,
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
                color: defaultIconColor.withOpacity(0.1),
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
        imageQuality: 100,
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

      if (croppedImagePath == null) return;

      setState(() {
        _uploadingImage = true;
      });

      final sb = SupabaseService();
      final file = File(croppedImagePath);
      
      // Upload to Supabase storage
      final imageUrl = await sb.uploadProfileImage(file, appUser.id);

      if (imageUrl != null) {
        // Update user profile with new image URL
        await sb.updateUserProfile(
          appUser.id,
          avatarUrl: imageUrl,
        );
        
        // Verify the avatar URL was saved
        String? finalAvatarUrl = imageUrl;
        for (int attempt = 1; attempt <= 3; attempt++) {
          await Future.delayed(Duration(milliseconds: 500 * attempt));
          final verifyRow = await sb.getUserById(appUser.id, forceRefresh: true);
          if (verifyRow != null) {
            final verifiedAvatar = verifyRow['avatar_url'] as String?;
            if (verifiedAvatar != null && verifiedAvatar.isNotEmpty) {
              finalAvatarUrl = verifiedAvatar;
              break;
            }
          }
        }

        // Update local state
        setState(() {
          _avatarUrl = finalAvatarUrl;
          _uploadingImage = false;
        });
        
        // Save to cache
        await _saveAvatarUrlToCache(finalAvatarUrl);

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
            SnackBar(
              content: Text(AppLocalizations.of(context).failedToSave),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 3),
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to upload profile picture: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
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
      
      // Remove from Supabase
      await sb.updateUserProfile(
        appUser.id,
        avatarUrl: null,
      );

      // Update local state
      setState(() {
        _avatarUrl = null;
        _uploadingImage = false;
      });

      // Remove from cache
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to remove profile picture: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}




