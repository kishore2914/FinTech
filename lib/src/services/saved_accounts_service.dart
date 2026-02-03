import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart';
import 'dart:typed_data';

/// Service to manage saved accounts for quick switching
/// 
/// IMPORTANT: Saved accounts are DEVICE-SPECIFIC and stored in SharedPreferences.
/// Accounts saved on one device will NOT appear on another device.
/// 
/// Example:
/// - User A adds User B's account on User A's device → User A sees both accounts on their device
/// - User B logs in on User B's device → User B only sees their own account on their device
/// - Accounts are never synced across devices for privacy and security
class SavedAccountsService {
  static const String _savedAccountsKey = 'saved_accounts';
  static const String _encryptedPasswordsKey = 'encrypted_passwords';

  /// Simple encryption key (in production, use flutter_secure_storage)
  static String _getEncryptionKey(String email) {
    // Use email as part of key (device-specific would be better)
    final bytes = utf8.encode('jewel_finance_$email');
    final hash = sha256.convert(bytes);
    return hash.toString();
  }

  /// Encrypt password (simple XOR encryption - for production use proper encryption)
  static String _encryptPassword(String password, String key) {
    final passwordBytes = utf8.encode(password);
    final keyBytes = utf8.encode(key);
    final encrypted = Uint8List(passwordBytes.length);
    
    for (int i = 0; i < passwordBytes.length; i++) {
      encrypted[i] = passwordBytes[i] ^ keyBytes[i % keyBytes.length];
    }
    
    return base64Encode(encrypted);
  }

  /// Decrypt password
  static String _decryptPassword(String encryptedPassword, String key) {
    try {
      final encryptedBytes = base64Decode(encryptedPassword);
      final keyBytes = utf8.encode(key);
      final decrypted = Uint8List(encryptedBytes.length);
      
      for (int i = 0; i < encryptedBytes.length; i++) {
        decrypted[i] = encryptedBytes[i] ^ keyBytes[i % keyBytes.length];
      }
      
      return utf8.decode(decrypted);
    } catch (e) {
      debugPrint('Error decrypting password: $e');
      return '';
    }
  }

  /// Save an account to the saved accounts list with optional password
  static Future<void> saveAccount({
    required String id,
    required String email,
    required String name,
    required String role,
    String? avatarUrl,
    String? password, // Optional: store password for quick switching
  }) async {
    try {
      final accounts = await getSavedAccounts();
      
      // Remove existing account with same email (to update it)
      accounts.removeWhere((account) => account['email'] == email);
      
      // Add/update account
      accounts.add({
        'id': id,
        'email': email,
        'name': name,
        'role': role,
        'avatarUrl': avatarUrl ?? '',
        'lastLogin': DateTime.now().toIso8601String(),
      });
      
      // Save to SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_savedAccountsKey, jsonEncode(accounts));
      
      // Save encrypted password if provided
      if (password != null && password.isNotEmpty) {
        final encryptedPasswords = await _getEncryptedPasswords();
        final key = _getEncryptionKey(email);
        encryptedPasswords[email] = _encryptPassword(password, key);
        await prefs.setString(_encryptedPasswordsKey, jsonEncode(encryptedPasswords));
      }
      
      debugPrint('✅ Saved account: $email');
    } catch (e) {
      debugPrint('❌ Error saving account: $e');
    }
  }

  /// Get encrypted passwords map
  static Future<Map<String, String>> _getEncryptedPasswords() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final passwordsJson = prefs.getString(_encryptedPasswordsKey);
      if (passwordsJson != null) {
        final Map<String, dynamic> passwordsMap = jsonDecode(passwordsJson);
        return passwordsMap.cast<String, String>();
      }
      return {};
    } catch (e) {
      debugPrint('Error getting encrypted passwords: $e');
      return {};
    }
  }

  /// Get decrypted password for an account
  static Future<String?> getPasswordForAccount(String email) async {
    try {
      final encryptedPasswords = await _getEncryptedPasswords();
      if (encryptedPasswords.containsKey(email)) {
        final key = _getEncryptionKey(email);
        return _decryptPassword(encryptedPasswords[email]!, key);
      }
      return null;
    } catch (e) {
      debugPrint('Error getting password for account: $e');
      return null;
    }
  }

  /// Get all saved accounts for this device
  /// 
  /// Returns only accounts that were saved on THIS device.
  /// Accounts saved on other devices will NOT be included.
  static Future<List<Map<String, dynamic>>> getSavedAccounts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final accountsJson = prefs.getString(_savedAccountsKey);
      
      if (accountsJson != null) {
        final List<dynamic> accountsList = jsonDecode(accountsJson);
        return accountsList.cast<Map<String, dynamic>>();
      }
      
      return [];
    } catch (e) {
      debugPrint('❌ Error getting saved accounts: $e');
      return [];
    }
  }

  /// Remove an account from saved accounts
  static Future<void> removeAccount(String email) async {
    try {
      final accounts = await getSavedAccounts();
      accounts.removeWhere((account) => account['email'] == email);
      
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_savedAccountsKey, jsonEncode(accounts));
      
      // Also remove encrypted password
      final encryptedPasswords = await _getEncryptedPasswords();
      encryptedPasswords.remove(email);
      await prefs.setString(_encryptedPasswordsKey, jsonEncode(encryptedPasswords));
      
      debugPrint('✅ Removed account: $email');
    } catch (e) {
      debugPrint('❌ Error removing account: $e');
    }
  }

  /// Clear all saved accounts
  static Future<void> clearAllAccounts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_savedAccountsKey);
      debugPrint('✅ Cleared all saved accounts');
    } catch (e) {
      debugPrint('❌ Error clearing accounts: $e');
    }
  }
}

