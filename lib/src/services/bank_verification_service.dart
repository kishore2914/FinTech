import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/env.dart';

/// Service for verifying bank account details using real APIs
/// 
/// Options for bank account verification in India:
/// 1. Razorpay Account Verification API
/// 2. Cashfree Account Verification API
/// 3. PayU Account Verification API
/// 4. Bank-specific APIs (if available)
/// 
/// This service provides a unified interface that can work with any of these providers.
class BankVerificationService {
  static const String _razorpayBaseUrl = 'https://api.razorpay.com/v1';
  static const String _cashfreeBaseUrl = 'https://api.cashfree.com';
  
  /// Verify bank account using Razorpay API
  /// 
  /// Requirements:
  /// 1. Sign up at https://razorpay.com
  /// 2. Get API keys from Dashboard → Settings → API Keys
  /// 3. Add keys to your environment/config file
  /// 
  /// API Documentation: https://razorpay.com/docs/api/account-validation/
  static Future<Map<String, dynamic>> verifyWithRazorpay({
    required String accountNumber,
    required String ifscCode,
    required String accountHolderName,
  }) async {
    try {
      // Get API credentials from environment
      final apiKey = Env.razorpayKeyId ?? '';
      final apiSecret = Env.razorpayKeySecret ?? '';
      
      if (apiKey.isEmpty || apiSecret.isEmpty) {
        return {
          'verified': false,
          'message': 'Bank verification service not configured. Please contact support.',
          'error': 'API_KEYS_MISSING',
        };
      }

      // Create basic auth header
      final credentials = base64Encode(utf8.encode('$apiKey:$apiSecret'));
      
      final uri = Uri.parse('$_razorpayBaseUrl/accounts/validate');
      
      final response = await http.post(
        uri,
        headers: {
          'Authorization': 'Basic $credentials',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'account_number': accountNumber,
          'ifsc': ifscCode,
          'name': accountHolderName,
        }),
      ).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception('Request timeout');
        },
      );

      final responseData = jsonDecode(response.body);

      if (response.statusCode == 200) {
        // Razorpay returns account details if verification succeeds
        final accountDetails = responseData['account_details'] ?? responseData;
        
        // Check if account holder name matches (case-insensitive, partial match)
        final returnedName = (accountDetails['name'] ?? '').toString().toLowerCase();
        final providedName = accountHolderName.toLowerCase();
        
        // Name matching logic (can be adjusted based on requirements)
        final nameMatches = returnedName.contains(providedName) || 
                          providedName.contains(returnedName) ||
                          _calculateNameSimilarity(returnedName, providedName) > 0.7;
        
        if (nameMatches) {
          return {
            'verified': true,
            'message': 'Bank account verified successfully. Account details match bank records.',
            'accountDetails': accountDetails,
          };
        } else {
          return {
            'verified': false,
            'message': 'Account holder name does not match bank records. Please verify the name.',
            'error': 'NAME_MISMATCH',
          };
        }
      } else {
        // Handle different error codes
        final errorMessage = responseData['error']?['description'] ?? 
                           responseData['message'] ?? 
                           'Bank account verification failed.';
        
        return {
          'verified': false,
          'message': errorMessage,
          'error': responseData['error']?['code'] ?? 'VERIFICATION_FAILED',
        };
      }
    } catch (e) {
      return {
        'verified': false,
        'message': 'Unable to verify bank account. Please check your internet connection and try again.',
        'error': 'NETWORK_ERROR',
        'details': e.toString(),
      };
    }
  }

  /// Verify bank account using Cashfree API
  /// 
  /// Requirements:
  /// 1. Sign up at https://cashfree.com
  /// 2. Get API keys from Dashboard → Settings → API Keys
  /// 3. Add keys to your environment/config file
  /// 
  /// API Documentation: https://docs.cashfree.com/docs/account-verification
  static Future<Map<String, dynamic>> verifyWithCashfree({
    required String accountNumber,
    required String ifscCode,
    required String accountHolderName,
  }) async {
    try {
      final apiKey = Env.cashfreeApiKey ?? '';
      final apiSecret = Env.cashfreeApiSecret ?? '';
      
      if (apiKey.isEmpty || apiSecret.isEmpty) {
        return {
          'verified': false,
          'message': 'Bank verification service not configured. Please contact support.',
          'error': 'API_KEYS_MISSING',
        };
      }

      final uri = Uri.parse('$_cashfreeBaseUrl/pg/verification/bankAccount');
      
      final response = await http.post(
        uri,
        headers: {
          'x-api-version': '2022-09-01',
          'x-client-id': apiKey,
          'x-client-secret': apiSecret,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'accountNumber': accountNumber,
          'ifsc': ifscCode,
          'name': accountHolderName,
        }),
      ).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception('Request timeout');
        },
      );

      final responseData = jsonDecode(response.body);

      if (response.statusCode == 200 && responseData['status'] == 'SUCCESS') {
        final accountDetails = responseData['data'] ?? {};
        final nameMatches = _checkNameMatch(
          accountDetails['name']?.toString() ?? '',
          accountHolderName,
        );
        
        if (nameMatches) {
          return {
            'verified': true,
            'message': 'Bank account verified successfully. Account details match bank records.',
            'accountDetails': accountDetails,
          };
        } else {
          return {
            'verified': false,
            'message': 'Account holder name does not match bank records. Please verify the name.',
            'error': 'NAME_MISMATCH',
          };
        }
      } else {
        return {
          'verified': false,
          'message': responseData['message'] ?? 'Bank account verification failed.',
          'error': responseData['code'] ?? 'VERIFICATION_FAILED',
        };
      }
    } catch (e) {
      return {
        'verified': false,
        'message': 'Unable to verify bank account. Please check your internet connection and try again.',
        'error': 'NETWORK_ERROR',
        'details': e.toString(),
      };
    }
  }

  /// Unified verification method that tries multiple providers
  /// 
  /// This method will try Razorpay first, then Cashfree if Razorpay fails
  static Future<Map<String, dynamic>> verifyAccount({
    required String accountNumber,
    required String ifscCode,
    required String accountHolderName,
    String? preferredProvider, // 'razorpay' or 'cashfree'
  }) async {
    // First, do basic format validation
    if (!RegExp(r'^[A-Z]{4}0[0-9]{6}$').hasMatch(ifscCode)) {
      return {
        'verified': false,
        'message': 'Invalid IFSC code format. Please check and try again.',
        'error': 'INVALID_IFSC_FORMAT',
      };
    }

    if (!RegExp(r'^[0-9]{8,18}$').hasMatch(accountNumber)) {
      return {
        'verified': false,
        'message': 'Invalid account number format. Account number must be 8-18 digits.',
        'error': 'INVALID_ACCOUNT_FORMAT',
      };
    }

    if (accountHolderName.trim().length < 3) {
      return {
        'verified': false,
        'message': 'Invalid account holder name. Please enter a valid name.',
        'error': 'INVALID_NAME',
      };
    }

    // Try preferred provider first, or default to Razorpay
    final provider = preferredProvider?.toLowerCase() ?? 'razorpay';
    
    Map<String, dynamic> result;
    
    if (provider == 'razorpay') {
      result = await verifyWithRazorpay(
        accountNumber: accountNumber,
        ifscCode: ifscCode,
        accountHolderName: accountHolderName,
      );
      
      // If Razorpay fails due to configuration, try Cashfree
      if (!result['verified'] && result['error'] == 'API_KEYS_MISSING') {
        result = await verifyWithCashfree(
          accountNumber: accountNumber,
          ifscCode: ifscCode,
          accountHolderName: accountHolderName,
        );
      }
    } else {
      result = await verifyWithCashfree(
        accountNumber: accountNumber,
        ifscCode: ifscCode,
        accountHolderName: accountHolderName,
      );
      
      // If Cashfree fails due to configuration, try Razorpay
      if (!result['verified'] && result['error'] == 'API_KEYS_MISSING') {
        result = await verifyWithRazorpay(
          accountNumber: accountNumber,
          ifscCode: ifscCode,
          accountHolderName: accountHolderName,
        );
      }
    }

    return result;
  }

  /// Calculate name similarity using Levenshtein distance
  static double _calculateNameSimilarity(String name1, String name2) {
    if (name1.isEmpty || name2.isEmpty) return 0.0;
    
    final s1 = name1.toLowerCase().replaceAll(RegExp(r'\s+'), '');
    final s2 = name2.toLowerCase().replaceAll(RegExp(r'\s+'), '');
    
    if (s1 == s2) return 1.0;
    
    final distance = _levenshteinDistance(s1, s2);
    final maxLength = s1.length > s2.length ? s1.length : s2.length;
    
    return 1.0 - (distance / maxLength);
  }

  /// Calculate Levenshtein distance between two strings
  static int _levenshteinDistance(String s1, String s2) {
    if (s1.isEmpty) return s2.length;
    if (s2.isEmpty) return s1.length;

    final matrix = List.generate(
      s1.length + 1,
      (i) => List.generate(s2.length + 1, (j) => 0),
    );

    for (int i = 0; i <= s1.length; i++) {
      matrix[i][0] = i;
    }
    for (int j = 0; j <= s2.length; j++) {
      matrix[0][j] = j;
    }

    for (int i = 1; i <= s1.length; i++) {
      for (int j = 1; j <= s2.length; j++) {
        final cost = s1[i - 1] == s2[j - 1] ? 0 : 1;
        matrix[i][j] = [
          matrix[i - 1][j] + 1,      // deletion
          matrix[i][j - 1] + 1,      // insertion
          matrix[i - 1][j - 1] + cost, // substitution
        ].reduce((a, b) => a < b ? a : b);
      }
    }

    return matrix[s1.length][s2.length];
  }

  /// Check if account holder name matches (with fuzzy matching)
  static bool _checkNameMatch(String bankName, String providedName) {
    final bankNameNormalized = bankName.toLowerCase().trim();
    final providedNameNormalized = providedName.toLowerCase().trim();
    
    // Exact match
    if (bankNameNormalized == providedNameNormalized) return true;
    
    // Contains match (for partial names)
    if (bankNameNormalized.contains(providedNameNormalized) || 
        providedNameNormalized.contains(bankNameNormalized)) {
      return true;
    }
    
    // Split into words and check if key words match
    final bankWords = bankNameNormalized.split(RegExp(r'\s+'));
    final providedWords = providedNameNormalized.split(RegExp(r'\s+'));
    
    // Check if at least 2 words match (for names like "John Doe" vs "John M Doe")
    int matchingWords = 0;
    for (final word in providedWords) {
      if (word.length > 2 && bankWords.contains(word)) {
        matchingWords++;
      }
    }
    
    if (matchingWords >= 2 || matchingWords == providedWords.length) {
      return true;
    }
    
    // Similarity check
    return _calculateNameSimilarity(bankNameNormalized, providedNameNormalized) > 0.7;
  }
}










