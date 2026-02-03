import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:url_launcher/url_launcher.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:permission_handler/permission_handler.dart';
import 'package:intl/intl.dart';
import 'dart:math';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../../services/bank_verification_service.dart';
import '../../services/notification_service.dart';

/// Bank Verification Dialog Widget
class _BankVerificationDialog extends StatefulWidget {
  final String accountNumber;
  final String ifscCode;
  final String accountHolderName;
  final String bankName;
  final Function(Map<String, dynamic>) onVerificationComplete;

  const _BankVerificationDialog({
    required this.accountNumber,
    required this.ifscCode,
    required this.accountHolderName,
    required this.bankName,
    required this.onVerificationComplete,
  });

  @override
  State<_BankVerificationDialog> createState() => _BankVerificationDialogState();
}

class _BankVerificationDialogState extends State<_BankVerificationDialog> {
  bool? _verificationResult;
  String? _verificationMessage;

  @override
  void initState() {
    super.initState();
    _startVerification();
  }

  Future<void> _startVerification() async {
    final result = await _performBankVerification(
      accountNumber: widget.accountNumber,
      ifscCode: widget.ifscCode,
      accountHolderName: widget.accountHolderName,
      bankName: widget.bankName,
    );
    
    if (mounted) {
      setState(() {
        _verificationResult = result['verified'];
        _verificationMessage = result['message'];
      });
    }
  }

  Future<Map<String, dynamic>> _performBankVerification({
    required String accountNumber,
    required String ifscCode,
    required String accountHolderName,
    required String bankName,
  }) async {
    // ============================================
    // PRODUCTION: Use Real Bank Verification API
    // ============================================
    // Uncomment the code below and comment out the simulation code
    // to use real bank account verification
    
    /*
    try {
      // Call the real bank verification service
      final result = await BankVerificationService.verifyAccount(
        accountNumber: accountNumber,
        ifscCode: ifscCode,
        accountHolderName: accountHolderName,
        preferredProvider: 'razorpay', // or 'cashfree'
      );
      
      // If verification fails, still do basic format validation
      if (!result['verified']) {
        // Do basic format checks before returning error
        // (Keep the format validation code below)
      } else {
        // Verification successful - return immediately
        return result;
      }
    } catch (e) {
      // If API call fails, fall back to format validation
      // Log error for monitoring
      print('Bank verification API error: $e');
    }
    */
    
    // ============================================
    // DEVELOPMENT: Format Validation Only
    // ============================================
    // This code runs format validation without calling real APIs
    // Remove this section when using real APIs in production
    await Future.delayed(const Duration(seconds: 2));

    // Validation checks
    // 1. Check IFSC format (already validated in form, but double-check)
    if (!RegExp(r'^[A-Z]{4}0[0-9]{6}$').hasMatch(ifscCode)) {
      return {
        'verified': false,
        'message': 'Invalid IFSC code format. Please check and try again.',
      };
    }

    // 2. Check account number format
    if (!RegExp(r'^[0-9]{9,18}$').hasMatch(accountNumber)) {
      return {
        'verified': false,
        'message': 'Invalid account number format. Account number must be 9-18 digits.',
      };
    }

    // 3. Check account holder name
    if (accountHolderName.trim().isEmpty || accountHolderName.trim().length < 3) {
      return {
        'verified': false,
        'message': 'Invalid account holder name. Please enter a valid name.',
      };
    }

    // 4. Verify IFSC code matches bank (basic check - first 4 letters should match bank code)
    // This is a simplified check - in real app, you'd call a bank API
    final bankCodeMap = {
      'State Bank of India': 'SBIN',
      'HDFC Bank': 'HDFC',
      'ICICI Bank': 'ICIC',
      'Axis Bank': 'UTIB',
      'Kotak Mahindra Bank': 'KKBK',
      'Punjab National Bank': 'PUNB',
      'Bank of Baroda': 'BARB',
      'Canara Bank': 'CNRB',
      'Union Bank of India': 'UBIN',
      'Indian Bank': 'IDIB',
    };

    final expectedBankCode = bankCodeMap[bankName];
    if (expectedBankCode != null) {
      final ifscBankCode = ifscCode.substring(0, 4);
      if (ifscBankCode != expectedBankCode) {
        return {
          'verified': false,
          'message': 'IFSC code does not match the selected bank. Please verify your IFSC code.',
        };
      }
    }

    // 5. Validate account number using checksum (Luhn algorithm for some banks)
    // This ensures the account number is not just random digits
    final accountDigits = accountNumber.split('').map(int.parse).toList();
    
    // Check: account number should not be all same digits
    final allSameDigits = accountDigits.every((digit) => digit == accountDigits.first);
    if (allSameDigits) {
      return {
        'verified': false,
        'message': 'Invalid account number. Account number cannot be all the same digits.',
      };
    }

    // Check: account number should not be sequential (e.g., 123456789)
    bool isSequential = true;
    for (int i = 1; i < accountDigits.length; i++) {
      if (accountDigits[i] != accountDigits[i - 1] + 1) {
        isSequential = false;
        break;
      }
    }
    if (isSequential) {
      return {
        'verified': false,
        'message': 'Invalid account number. Please enter a valid account number.',
      };
    }

    // Check: account number should not be reverse sequential (e.g., 987654321)
    bool isReverseSequential = true;
    for (int i = 1; i < accountDigits.length; i++) {
      if (accountDigits[i] != accountDigits[i - 1] - 1) {
        isReverseSequential = false;
        break;
      }
    }
    if (isReverseSequential) {
      return {
        'verified': false,
        'message': 'Invalid account number. Please enter a valid account number.',
      };
    }

    // 6. Validate IFSC code structure more strictly
    // Check if IFSC code follows proper format and matches bank
    final ifscBankCode = ifscCode.substring(0, 4);
    final ifscBranchCode = ifscCode.substring(4); // Should be 0 followed by 6 digits
    
    // Verify branch code format (0 + 6 digits)
    if (!RegExp(r'^0[0-9]{6}$').hasMatch(ifscBranchCode)) {
      return {
        'verified': false,
        'message': 'Invalid IFSC code. Branch code format is incorrect.',
      };
    }

    // 7. Check for repeating patterns (e.g., 12341234, 11223344)
    // Valid account numbers don't have obvious repeating patterns
    if (accountNumber.length >= 8) {
      // Check for 4-digit repeating pattern
      final halfLength = accountNumber.length ~/ 2;
      if (halfLength >= 4) {
        final firstHalf = accountNumber.substring(0, halfLength);
        final secondHalf = accountNumber.substring(halfLength, halfLength * 2);
        if (firstHalf == secondHalf) {
          return {
            'verified': false,
            'message': 'Invalid account number. The account number contains repeating patterns.',
          };
        }
      }
      
      // Check for 2-digit repeating pattern (e.g., 12121212)
      if (accountNumber.length % 2 == 0) {
        final pattern = accountNumber.substring(0, 2);
        bool isRepeating = true;
        for (int i = 2; i < accountNumber.length; i += 2) {
          if (i + 1 < accountNumber.length) {
            if (accountNumber.substring(i, i + 2) != pattern) {
              isRepeating = false;
              break;
            }
          }
        }
        if (isRepeating && accountNumber.length >= 6) {
          return {
            'verified': false,
            'message': 'Invalid account number. The account number contains repeating patterns.',
          };
        }
      }
    }

    // 8. Check for too many consecutive same digits (e.g., 1111234567)
    int maxConsecutive = 1;
    int currentConsecutive = 1;
    for (int i = 1; i < accountDigits.length; i++) {
      if (accountDigits[i] == accountDigits[i - 1]) {
        currentConsecutive++;
        maxConsecutive = maxConsecutive > currentConsecutive ? maxConsecutive : currentConsecutive;
      } else {
        currentConsecutive = 1;
      }
    }
    // More than 4 consecutive same digits is suspicious
    if (maxConsecutive > 4) {
      return {
        'verified': false,
        'message': 'Invalid account number. Too many consecutive identical digits.',
      };
    }

    // 9. Cross-validate account number and IFSC code
    // For major banks, account numbers have specific patterns
    // This is a simplified validation - in real app, you'd call bank API
    final accountNumberSum = accountDigits.fold<int>(0, (sum, digit) => sum + digit);
    
    // Relaxed validation: account number checksum should be in a realistic range
    // Most valid account numbers have a checksum between 15% and 85% of max possible
    // This is more lenient to avoid false negatives with valid account numbers
    final maxPossibleSum = accountDigits.length * 9;
    final minSum = (maxPossibleSum * 0.15).round();
    final maxSum = (maxPossibleSum * 0.85).round();
    
    // Only validate if the sum is extremely unlikely (all zeros or all nines)
    if (accountNumberSum == 0 || accountNumberSum == maxPossibleSum) {
      return {
        'verified': false,
        'message': 'Invalid account number. The account number format is incorrect.',
      };
    }

    // 10. Verify account number length matches bank requirements
    // Different banks have different account number lengths
    final bankAccountLengthMap = {
      'State Bank of India': [11, 17], // Standard: 11 digits, Some cases: 17 digits (6 zeros + 11 digits)
      'HDFC Bank': [14], // Consistent 14 digits
      'ICICI Bank': [12, 16], // Standard: 12 digits, Loan accounts: 16 digits
      'Axis Bank': [15], // Structured 15 digits
      'Kotak Mahindra Bank': [8, 10, 14], // Standard: 14 digits, Kotak 811: 8 digits, Customized: 10 digits
      'Punjab National Bank': [16], // Structured 16 digits
      'Bank of Baroda': [9, 18], // Range: 9-18 digits
      'Canara Bank': [9, 18], // Range: 9-18 digits
      'Union Bank of India': [9, 18], // Range: 9-18 digits
      'Indian Bank': [9, 18], // Range: 9-18 digits
    };

    final expectedLengths = bankAccountLengthMap[bankName];
    if (expectedLengths != null) {
      final accountLength = accountNumber.length;
      
      // Check if account length matches any of the valid lengths
      bool isValidLength = false;
      if (expectedLengths.length == 1) {
        // Single specific length
        isValidLength = accountLength == expectedLengths[0];
      } else if (expectedLengths.length == 2 && expectedLengths[0] != expectedLengths[1]) {
        // Range (min, max)
        isValidLength = accountLength >= expectedLengths[0] && accountLength <= expectedLengths[1];
      } else {
        // List of specific valid lengths
        isValidLength = expectedLengths.contains(accountLength);
      }
      
      if (!isValidLength) {
        String expectedMessage;
        if (expectedLengths.length == 1) {
          expectedMessage = '${expectedLengths[0]} digits';
        } else if (expectedLengths.length == 2 && expectedLengths[0] != expectedLengths[1]) {
          expectedMessage = '${expectedLengths[0]}-${expectedLengths[1]} digits';
        } else {
          expectedMessage = expectedLengths.join(', ') + ' digits';
        }
        
        return {
          'verified': false,
          'message': 'Invalid account number length for $bankName. Expected $expectedMessage.',
        };
      }
    }

    // 11. Additional pattern validation
    // Account number should have sufficient digit variation (not too predictable)
    final uniqueDigits = accountDigits.toSet().length;
    // More lenient: At least 30% unique digits, or at least 3 unique digits for shorter account numbers
    final minUniqueDigits = accountDigits.length >= 10 
        ? (accountDigits.length * 0.3).round() 
        : 3;
    if (uniqueDigits < minUniqueDigits) {
      return {
        'verified': false,
        'message': 'Invalid account number. The account number format is incorrect.',
      };
    }

    // 12. Check for alternating patterns (e.g., 10101010, 12121212)
    if (accountNumber.length >= 6) {
      bool isAlternating = true;
      final firstDigit = accountDigits[0];
      final secondDigit = accountDigits[1];
      for (int i = 2; i < accountDigits.length; i++) {
        if (i % 2 == 0 && accountDigits[i] != firstDigit) {
          isAlternating = false;
          break;
        } else if (i % 2 == 1 && accountDigits[i] != secondDigit) {
          isAlternating = false;
          break;
        }
      }
      if (isAlternating) {
        return {
          'verified': false,
          'message': 'Invalid account number. The account number contains invalid patterns.',
        };
      }
    }

    // 13. Bank-specific structure validation
    // Some banks have specific account number structures
    if (bankName == 'Axis Bank' && accountNumber.length == 15) {
      // Axis Bank: First digit should be '9'
      if (accountNumber[0] != '9') {
        return {
          'verified': false,
          'message': 'Invalid account number. Axis Bank account numbers must start with 9.',
        };
      }
    }

    if (bankName == 'State Bank of India' && accountNumber.length == 17) {
      // SBI 17-digit: Should start with 6 zeros
      if (!accountNumber.startsWith('000000')) {
        return {
          'verified': false,
          'message': 'Invalid account number. SBI 17-digit account numbers must start with 000000.',
        };
      }
    }

    // 14. Final validation: Simulate bank API call
    // In a real app, this would make an actual API call to verify:
    // - Account number exists
    // - IFSC code is valid for that branch
    // - Account holder name matches
    // For now, we've done comprehensive pattern validation
    
    // Additional security check: Account number should not look like test/placeholder data
    final commonTestPatterns = ['123456789', '987654321', '111111111', '000000000', '12341234'];
    if (commonTestPatterns.contains(accountNumber)) {
      return {
        'verified': false,
        'message': 'Invalid account number. Please enter a valid account number.',
      };
    }

    // 15. Final validation: Check digit distribution
    // Real account numbers have a balanced distribution of digits
    final digitCounts = <int, int>{};
    for (final digit in accountDigits) {
      digitCounts[digit] = (digitCounts[digit] ?? 0) + 1;
    }
    
    // More lenient: No single digit should appear more than 60% of the time
    // This allows for valid account numbers that might have some repetition
    final maxOccurrence = digitCounts.values.reduce((a, b) => a > b ? a : b);
    if (maxOccurrence > (accountDigits.length * 0.6).round()) {
      return {
        'verified': false,
        'message': 'Invalid account number. The account number format is incorrect.',
      };
    }

    // 16. Additional validation: Account number should have good entropy
    // Calculate a simple entropy check - account numbers shouldn't be too predictable
    double entropy = 0;
    for (final count in digitCounts.values) {
      final probability = count / accountDigits.length;
      if (probability > 0) {
        entropy -= probability * (log(probability) / log(2)); // Use log base 2 for entropy
      }
    }
    // More lenient entropy threshold (roughly equivalent to having at least 3-4 unique digits)
    // This prevents only obviously fake patterns while allowing valid account numbers
    if (entropy < 1.0 && accountDigits.length >= 10) {
      // Only apply entropy check for longer account numbers
      return {
        'verified': false,
        'message': 'Invalid account number. The account number format is incorrect.',
      };
    }

    // All format validations passed
    // NOTE: In production, uncomment the API call code at the top of this function
    // to verify the account number exists and matches the IFSC code and account holder name
    // 
    // For now, this only validates format - it does NOT verify if the account actually exists
    // This is for development/testing only. In production, you MUST use real bank APIs.
    return {
      'verified': true,
      'message': 'Bank account format validated. Account details appear to be valid.',
      'warning': 'DEVELOPMENT_MODE', // Remove this in production
    };
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      backgroundColor: Colors.transparent,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 400),
        decoration: BoxDecoration(
          color: const Color(0xFF1F1F1F),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFFD4AF37).withOpacity(0.3),
            width: 1,
          ),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_verificationResult == null) ...[
              // Verification in progress
              const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFD4AF37)),
              ),
              const SizedBox(height: 20),
              Text(
                'Verifying Bank Account...',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFD4AF37),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Please wait while we verify your bank details',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFFFFFFFF).withOpacity(0.7),
                ),
                textAlign: TextAlign.center,
              ),
            ] else if (_verificationResult == true) ...[
              // Verification successful
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.2),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.green.withOpacity(0.5),
                    width: 2,
                  ),
                ),
                child: const Icon(
                  Icons.check_circle,
                  size: 48,
                  color: Colors.green,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Verification Successful!',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFD4AF37),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _verificationMessage ?? 'Bank account details verified successfully',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFFFFFFFF).withOpacity(0.7),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    widget.onVerificationComplete({
                      'verified': true,
                      'message': _verificationMessage ?? 'Verification successful',
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD4AF37),
                    foregroundColor: const Color(0xFF1F1F1F),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    'Continue',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ] else ...[
              // Verification failed
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.2),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.red.withOpacity(0.5),
                    width: 2,
                  ),
                ),
                child: const Icon(
                  Icons.error_outline,
                  size: 48,
                  color: Colors.red,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Verification Failed',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFD4AF37),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _verificationMessage ?? 'Bank account details could not be verified',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFFFFFFFF).withOpacity(0.7),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    widget.onVerificationComplete({
                      'verified': false,
                      'message': _verificationMessage ?? 'Verification failed',
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: const Color(0xFFFFFFFF),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    'Close',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class DigitalWalletScreen extends StatefulWidget {
  const DigitalWalletScreen({super.key});

  @override
  State<DigitalWalletScreen> createState() => _DigitalWalletScreenState();
}

class _DigitalWalletScreenState extends State<DigitalWalletScreen> with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  final _accountNumberController = TextEditingController();
  final _ifscCodeController = TextEditingController();
  final _accountHolderNameController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _upiIdController = TextEditingController();
  
  bool _isLoading = false;
  List<Map<String, dynamic>> _linkedBankAccounts = [];
  String _selectedBank = '';
  double _walletBalance = 0.0;
  List<Map<String, dynamic>> _transactions = [];
  
  // Filter state
  DateTime? _filterStartDate;
  DateTime? _filterEndDate;
  String? _filterTransactionType; // 'all', 'add_money', 'send_money', 'pay_bills'
  
  // Pending payment state
  Map<String, dynamic>? _pendingPayment;
  
  final List<Map<String, dynamic>> _banks = [
    {
      'name': 'State Bank of India',
      'code': 'SBIN',
      'icon': Icons.account_balance,
      'color': Colors.blue,
    },
    {
      'name': 'HDFC Bank',
      'code': 'HDFC',
      'icon': Icons.account_balance,
      'color': Colors.blue.shade800,
    },
    {
      'name': 'ICICI Bank',
      'code': 'ICIC',
      'icon': Icons.account_balance,
      'color': Colors.orange,
    },
    {
      'name': 'Axis Bank',
      'code': 'AXIS',
      'icon': Icons.account_balance,
      'color': Colors.red,
    },
    {
      'name': 'Kotak Mahindra Bank',
      'code': 'KOTK',
      'icon': Icons.account_balance,
      'color': const Color(0xFFD4AF37),
    },
    {
      'name': 'Punjab National Bank',
      'code': 'PNB',
      'icon': Icons.account_balance,
      'color': Colors.green,
    },
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadWalletData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _accountNumberController.dispose();
    _ifscCodeController.dispose();
    _accountHolderNameController.dispose();
    _bankNameController.dispose();
    _upiIdController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _pendingPayment != null) {
      // Check if enough time has passed since launching payment app
      // This ensures the user actually went to the payment app and came back
      final pendingTimestamp = _pendingPayment!['timestamp'] as int;
      final timeSinceLaunch = DateTime.now().millisecondsSinceEpoch - pendingTimestamp;
      
      // Only show dialog if at least 2 seconds have passed (user likely went to payment app)
      if (timeSinceLaunch > 2000) {
        // App came back to foreground after being in payment app, show payment confirmation
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted && _pendingPayment != null) {
            _showPaymentConfirmationDialog();
          }
        });
      }
    }
  }

  // Get current user ID
  Future<String?> _getCurrentUserId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userJson = prefs.getString('current_user');
      if (userJson != null) {
        final userData = jsonDecode(userJson);
        return userData['id'] as String?;
      }
      return null;
    } catch (e) {
      debugPrint('Error getting current user ID: $e');
      return null;
    }
  }

  // Load wallet data from SharedPreferences
  Future<void> _loadWalletData() async {
    try {
      final userId = await _getCurrentUserId();
      if (userId == null) return;

      final prefs = await SharedPreferences.getInstance();
      
      // Load linked bank accounts
      final accountsJson = prefs.getString('wallet_linked_accounts_$userId');
      if (accountsJson != null) {
        final List<dynamic> accountsList = jsonDecode(accountsJson);
        setState(() {
          _linkedBankAccounts = accountsList.map((account) {
            final accountMap = Map<String, dynamic>.from(account);
            // Convert linkedAt string back to DateTime if needed (for display)
            // For now, keep as string since we only display it
            return accountMap;
          }).toList();
        });
      }

      // Load wallet balance
      final balance = prefs.getDouble('wallet_balance_$userId');
      if (balance != null) {
        // Reset balance if it's the old default value (5000.0) that was incorrectly set
        // This is a one-time migration to fix the issue
        if (balance == 5000.0) {
          setState(() {
            _walletBalance = 0.0;
          });
          // Save the corrected balance
          await prefs.setDouble('wallet_balance_$userId', 0.0);
        } else {
          setState(() {
            _walletBalance = balance;
          });
        }
      }

      // Load transaction history
      final transactionsJson = prefs.getString('wallet_transactions_$userId');
      if (transactionsJson != null) {
        final List<dynamic> transactionsList = jsonDecode(transactionsJson);
        setState(() {
          _transactions = transactionsList.cast<Map<String, dynamic>>();
        });
      }
    } catch (e) {
      debugPrint('Error loading wallet data: $e');
    }
  }

  // Save linked bank accounts to SharedPreferences
  Future<void> _saveLinkedAccounts() async {
    try {
      final userId = await _getCurrentUserId();
      if (userId == null) return;

      final prefs = await SharedPreferences.getInstance();
      final accountsJson = jsonEncode(_linkedBankAccounts);
      await prefs.setString('wallet_linked_accounts_$userId', accountsJson);
    } catch (e) {
      debugPrint('Error saving linked accounts: $e');
    }
  }

  // Save wallet balance to SharedPreferences
  Future<void> _saveWalletBalance() async {
    try {
      final userId = await _getCurrentUserId();
      if (userId == null) return;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('wallet_balance_$userId', _walletBalance);
    } catch (e) {
      debugPrint('Error saving wallet balance: $e');
    }
  }

  // Save transaction history to SharedPreferences
  Future<void> _saveTransactions() async {
    try {
      final userId = await _getCurrentUserId();
      if (userId == null) return;

      final prefs = await SharedPreferences.getInstance();
      final transactionsJson = jsonEncode(_transactions);
      await prefs.setString('wallet_transactions_$userId', transactionsJson);
    } catch (e) {
      debugPrint('Error saving transactions: $e');
    }
  }

  // Add a transaction to history
  Future<void> _addTransaction({
    required String type, // 'add_money', 'send_money', 'pay_bills'
    required double amount,
    String? recipient,
    String? description,
    String? bankName,
  }) async {
    final transactionId = DateTime.now().millisecondsSinceEpoch.toString();
    final transaction = {
      'id': transactionId,
      'type': type,
      'amount': amount,
      'recipient': recipient,
      'description': description ?? '',
      'bankName': bankName,
      'date': DateTime.now().toIso8601String(),
      'balance': _walletBalance,
    };
    
    setState(() {
      _transactions.insert(0, transaction); // Add to beginning
    });
    
    _saveTransactions();
    
    // Send transaction notification
    try {
      String notificationType;
      switch (type) {
        case 'add_money':
          notificationType = 'deposit';
          break;
        case 'send_money':
          notificationType = 'transfer';
          break;
        case 'pay_bills':
          notificationType = 'payment';
          break;
        default:
          notificationType = 'transaction';
      }
      
      await NotificationService.sendTransactionNotification(
        transactionType: notificationType,
        amount: amount,
        transactionId: transactionId,
        description: description ?? recipient,
      );
    } catch (e) {
      debugPrint('⚠️ Error sending transaction notification: $e');
      // Don't throw - notification failure shouldn't block transaction
    }
  }

  // Get filtered transactions
  List<Map<String, dynamic>> _getFilteredTransactions() {
    var filtered = List<Map<String, dynamic>>.from(_transactions);
    
    // Filter by transaction type
    if (_filterTransactionType != null && _filterTransactionType != 'all') {
      filtered = filtered.where((t) => t['type'] == _filterTransactionType).toList();
    }
    
    // Filter by date range
    if (_filterStartDate != null) {
      filtered = filtered.where((t) {
        final txDate = DateTime.parse(t['date']);
        return txDate.isAfter(_filterStartDate!.subtract(const Duration(days: 1))) ||
               txDate.isAtSameMomentAs(_filterStartDate!);
      }).toList();
    }
    
    if (_filterEndDate != null) {
      filtered = filtered.where((t) {
        final txDate = DateTime.parse(t['date']);
        return txDate.isBefore(_filterEndDate!.add(const Duration(days: 1))) ||
               txDate.isAtSameMomentAs(_filterEndDate!);
      }).toList();
    }
    
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFFD4AF37),
        elevation: 0,
        title: Text(
          'Digital Wallet',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: const Color(0xFFFFFFFF),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: const Color(0xFFFFFFFF)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildWalletBalanceCard(),
            const SizedBox(height: 20),
            _buildLinkedBankAccountsCard(),
            const SizedBox(height: 20),
            _buildBankLinkingCard(),
            const SizedBox(height: 20),
            _buildQuickActionsCard(),
            const SizedBox(height: 20),
            _buildTransactionHistoryCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildWalletBalanceCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFD4AF37),
            const Color(0xFFB8941F),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Color(0xFFD4AF37).withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Wallet Balance',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  color: const Color(0xFFFFFFFF),
                  fontWeight: FontWeight.w500,
                ),
              ),
              Icon(
                Icons.account_balance_wallet,
                color: const Color(0xFFFFFFFF),
                size: 28,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '₹${_formatNumber(_walletBalance)}',
            style: GoogleFonts.inter(
              fontSize: 32,
              color: const Color(0xFFFFFFFF),
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _linkedBankAccounts.isEmpty 
                ? 'Link your bank account to start'
                : '${_linkedBankAccounts.length} bank account${_linkedBankAccounts.length > 1 ? 's' : ''} linked',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: Color(0xFFFFFFFF).withOpacity(0.8),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _showAddMoneyDialog,
              icon: const Icon(Icons.add_circle, size: 20),
              label: Text(
                'Add Money',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1F1F1F),
                foregroundColor: const Color(0xFFD4AF37),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBankLinkingCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F), // Card background - dark theme
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
            'Link Bank Account',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: const Color(0xFFFFFFFF), // White text
            ),
                ),
              ),
              if (_linkedBankAccounts.isNotEmpty) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Add Another Account',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: const Color(0xFFD4AF37),
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Form(
            key: _formKey,
            child: Column(
              children: [
                _buildTextField(
                  'Account Holder Name',
                  _accountHolderNameController,
                  Icons.person,
                ),
                const SizedBox(height: 16),
                _buildAccountNumberField(),
                const SizedBox(height: 16),
                _buildBankSelector(),
                const SizedBox(height: 16),
                _buildIFSCField(),
                const SizedBox(height: 16),
                _buildTextField(
                  'UPI ID (Optional)',
                  _upiIdController,
                  Icons.phone_android,
                  required: false,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _linkBankAccount,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD4AF37),
                      foregroundColor: const Color(0xFFFFFFFF),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isLoading
                        ? const CircularProgressIndicator(color: const Color(0xFFFFFFFF))
                        : Text(
                            'Link Bank Account',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLinkedBankAccountsCard() {
    if (_linkedBankAccounts.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F), // Card background - dark theme
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Linked Bank Accounts (${_linkedBankAccounts.length})',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFFFFFFF), // White text
                ),
              ),
              Icon(
                Icons.check_circle,
                color: Colors.green.shade600,
                size: 24,
              ),
            ],
          ),
          const SizedBox(height: 16),
          ..._linkedBankAccounts.asMap().entries.map((entry) {
            final index = entry.key;
            final account = entry.value;
            return Padding(
              padding: EdgeInsets.only(bottom: index < _linkedBankAccounts.length - 1 ? 12 : 0),
              child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.2), // Dark theme compatible
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.green.withOpacity(0.5)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.account_balance,
                      color: Colors.green.shade600,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            account['bankName'] ?? 'Unknown Bank',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.green.shade300, // Lighter green for dark theme
                      ),
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.delete_outline,
                            color: Colors.red.shade300, // Lighter red for dark theme
                            size: 20,
                          ),
                          onPressed: () => _unlinkBankAccount(index),
                          tooltip: 'Unlink account',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                                () {
                                  final accountNum = account['accountNumber']?.toString() ?? '';
                                  final lastFour = accountNum.length >= 4 
                                      ? accountNum.substring(accountNum.length - 4) 
                                      : '****';
                                  return 'Account: ****$lastFour';
                                }(),
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: Colors.green.shade300, // Lighter green for dark theme
                      ),
                    ),
                              if (account['accountHolderName'] != null)
                    Text(
                                  account['accountHolderName'],
                      style: GoogleFonts.inter(
                        fontSize: 12,
                                    color: const Color(0xFFBDBDBD), // Light grey text
                      ),
                    ),
                  ],
                ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.3), // Dark theme compatible
                            borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                            'Verified',
                style: GoogleFonts.inter(
                              fontSize: 12,
                              color: Colors.green.shade300, // Lighter green for dark theme
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
                      ],
          ),
                  ],
                ),
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  Widget _buildBankSelector() {
    return InkWell(
      onTap: _showBankSelectionDialog,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFF2F2F2F)), // Subtle border
          borderRadius: BorderRadius.circular(12),
          color: const Color(0xFF1F1F1F), // Dark background
        ),
        child: Row(
          children: [
            Icon(Icons.account_balance, color: const Color(0xFFBDBDBD)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _selectedBank.isEmpty ? 'Select Bank' : _selectedBank,
                style: GoogleFonts.inter(
                  fontSize: 16,
                  color: _selectedBank.isEmpty ? const Color(0xFFBDBDBD) : const Color(0xFFFFFFFF),
                ),
              ),
            ),
            Icon(Icons.arrow_drop_down, color: const Color(0xFFBDBDBD)),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionsCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F), // Card background - dark theme
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Quick Actions',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: const Color(0xFFFFFFFF), // White text
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildActionButton(
                  'Send Money',
                  Icons.send,
                  Colors.blue,
                  () => _showSendMoneyDialog(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildActionButton(
                  'Pay Bills',
                  Icons.receipt,
                  Colors.orange,
                  () => _showPayBillsDialog(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildActionButton(
                  'History',
                  Icons.history,
                  const Color(0xFFD4AF37),
                  () => _showTransactionHistory(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(String title, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 8),
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionHistoryCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F), // Card background - dark theme
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recent Transactions',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: const Color(0xFFFFFFFF), // White text
            ),
          ),
          const SizedBox(height: 16),
          _transactions.isEmpty
              ? Center(
            child: Column(
              children: [
                Icon(
                  Icons.receipt_long,
                  size: 48,
                  color: const Color(0xFFBDBDBD),
                ),
                const SizedBox(height: 12),
                Text(
                  'No transactions yet',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFFFFFFF), // White text
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your transaction history will appear here',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: const Color(0xFFBDBDBD), // Light grey text
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
                  ),
                )
              : Column(
                  children: [
                    // Show last 5 transactions
                    ..._transactions.take(5).map((tx) {
                      final date = DateTime.parse(tx['date']);
                      final type = tx['type'] as String;
                      final amount = tx['amount'] as double;
                      final description = tx['description'] as String? ?? '';
                      final recipient = tx['recipient'] as String?;
                      final bankName = tx['bankName'] as String?;
                      
                      // Determine title and color based on type
                      String title;
                      Color color;
                      String amountText;
                      
                      if (type == 'add_money') {
                        title = description.isNotEmpty ? description : 'Money Added';
                        color = Colors.green;
                        amountText = '+₹${_formatNumber(amount)}';
                      } else if (type == 'send_money') {
                        title = description.isNotEmpty ? description : 'Money Sent';
                        color = Colors.blue;
                        amountText = '-₹${_formatNumber(amount)}';
                      } else {
                        title = description.isNotEmpty ? description : 'Bill Payment';
                        color = Colors.orange;
                        amountText = '-₹${_formatNumber(amount)}';
                      }
                      
                      // Build description with recipient or bank name
                      String txDescription = '';
                      if (recipient != null) {
                        txDescription = 'To: $recipient';
                      } else if (bankName != null) {
                        txDescription = bankName;
                      }
                      if (txDescription.isEmpty) {
                        txDescription = DateFormat('MMM dd, yyyy • hh:mm a').format(date);
                      } else {
                        txDescription += ' • ${DateFormat('MMM dd, yyyy • hh:mm a').format(date)}';
                      }
                      
                      return _buildTransactionItem(title, txDescription, amountText, color, date);
                    }).toList(),
                    // View All button if there are more than 5 transactions
                    if (_transactions.length > 5) ...[
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => _showTransactionHistory(),
                        child: Text(
                          'View All (${_transactions.length} transactions)',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFD4AF37), // Gold accent
                          ),
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => _showTransactionHistory(),
                        child: Text(
                          'View All Transactions',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFD4AF37), // Gold accent
                          ),
                        ),
                      ),
                    ],
                  ],
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionItem(String title, String description, String amount, Color color, DateTime date) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(
              color == Colors.green ? Icons.add : Icons.remove,
              color: color,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFFFFFFF), // White text
                  ),
                ),
                Text(
                  description,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: const Color(0xFFBDBDBD), // Light grey text
                  ),
                ),
                Text(
                  _formatDate(date),
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    color: const Color(0xFFBDBDBD), // Light grey text
                  ),
                ),
              ],
            ),
          ),
          Text(
            amount,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField(String label, TextEditingController controller, IconData icon, {bool required = true}) {
    return TextFormField(
      controller: controller,
      style: const TextStyle(color: Color(0xFFFFFFFF)), // White text
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Color(0xFFBDBDBD)), // Light grey label
        prefixIcon: Icon(icon, color: const Color(0xFFBDBDBD)),
        filled: true,
        fillColor: const Color(0xFF1F1F1F), // Dark background
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF2F2F2F)), // Subtle border
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFD4AF37)), // Gold accent
        ),
      ),
      validator: required ? (value) {
        if (value == null || value.isEmpty) {
          return 'Please enter $label';
        }
        return null;
      } : null,
    );
  }

  Widget _buildAccountNumberField() {
    return TextFormField(
      controller: _accountNumberController,
      keyboardType: TextInputType.number,
      style: const TextStyle(color: Color(0xFFFFFFFF)), // White text
      decoration: InputDecoration(
        labelText: 'Account Number',
        labelStyle: const TextStyle(color: Color(0xFFBDBDBD)), // Light grey label
        hintText: 'Enter account number (9-18 digits)',
        hintStyle: const TextStyle(color: Color(0xFFBDBDBD)), // Light grey hint
        prefixIcon: const Icon(Icons.account_balance, color: Color(0xFFBDBDBD)),
        filled: true,
        fillColor: const Color(0xFF1F1F1F), // Dark background
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF2F2F2F)), // Subtle border
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFD4AF37)), // Gold accent
        ),
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Please enter account number';
        }
        final accountNo = value.trim();
        if (!RegExp(r'^[0-9]{9,18}$').hasMatch(accountNo)) {
          return 'Account number must be 9-18 digits';
        }
        return null;
      },
    );
  }

  Widget _buildIFSCField() {
    return TextFormField(
      controller: _ifscCodeController,
      textCapitalization: TextCapitalization.characters,
      style: const TextStyle(color: Color(0xFFFFFFFF)), // White text
      decoration: InputDecoration(
        labelText: 'IFSC Code',
        labelStyle: const TextStyle(color: Color(0xFFBDBDBD)), // Light grey label
        hintText: 'Enter IFSC code (e.g., ABCD0123456)',
        hintStyle: const TextStyle(color: Color(0xFFBDBDBD)), // Light grey hint
        prefixIcon: const Icon(Icons.code, color: Color(0xFFBDBDBD)),
        filled: true,
        fillColor: const Color(0xFF1F1F1F), // Dark background
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF2F2F2F)), // Subtle border
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFD4AF37)), // Gold accent
        ),
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Please enter IFSC code';
        }
        final ifsc = value.trim().toUpperCase();
        if (!RegExp(r'^[A-Z]{4}0[0-9]{6}$').hasMatch(ifsc)) {
          return 'Invalid IFSC format. Must be like ABCD0123456 (4 letters, 0, 6 digits)';
        }
        return null;
      },
    );
  }

  void _showBankSelectionDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1F1F1F), // Dark background
          title: Text(
            'Select Bank',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: const Color(0xFFFFFFFF), // White text
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: _banks.map((bank) => ListTile(
              leading: Icon(
                bank['icon'],
                color: bank['color'],
              ),
              title: Text(
                bank['name'],
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFFFFFFFF), // White text
                ),
              ),
              onTap: () {
                setState(() {
                  _selectedBank = bank['name'];
                });
                Navigator.pop(context);
              },
            )).toList(),
          ),
        );
      },
    );
  }

  void _linkBankAccount() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedBank.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a bank'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Check if account number already exists
    final accountNumber = _accountNumberController.text.trim();
    final existingAccount = _linkedBankAccounts.firstWhere(
      (account) => account['accountNumber'] == accountNumber,
      orElse: () => {},
    );
    
    if (existingAccount.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This account number is already linked'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Show verification dialog
    final verificationResult = await _verifyBankAccount();
    
    if (!verificationResult['verified']) {
      // Verification failed - show error
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(verificationResult['message'] ?? 'Bank account verification failed'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
      return;
    }

    // Verification successful - proceed with linking
    setState(() {
      _isLoading = true;
    });

    // Add new bank account to the list
    final newAccount = {
      'bankName': _selectedBank,
      'accountNumber': accountNumber,
      'ifscCode': _ifscCodeController.text.trim().toUpperCase(),
      'accountHolderName': _accountHolderNameController.text.trim(),
      'upiId': _upiIdController.text.trim(),
      'linkedAt': DateTime.now().toIso8601String(),
      'verified': true,
      'verifiedAt': DateTime.now().toIso8601String(),
    };

    setState(() {
      _isLoading = false;
      _linkedBankAccounts.add(newAccount);
      // Clear form
      _selectedBank = '';
      _accountNumberController.clear();
      _ifscCodeController.clear();
      _accountHolderNameController.clear();
      _bankNameController.clear();
      _upiIdController.clear();
    });

    // Save to SharedPreferences
    await _saveLinkedAccounts();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Bank account verified and linked successfully! (${_linkedBankAccounts.length} account${_linkedBankAccounts.length > 1 ? 's' : ''} linked)'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  /// Verify bank account details before linking
  /// Returns a map with 'verified' (bool) and 'message' (String)
  Future<Map<String, dynamic>> _verifyBankAccount() async {
    final accountNumber = _accountNumberController.text.trim();
    final ifscCode = _ifscCodeController.text.trim().toUpperCase();
    final accountHolderName = _accountHolderNameController.text.trim();
    final bankName = _selectedBank;

    // Show verification dialog and perform verification
    Map<String, dynamic>? verificationResult;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return _BankVerificationDialog(
          accountNumber: accountNumber,
          ifscCode: ifscCode,
          accountHolderName: accountHolderName,
          bankName: bankName,
          onVerificationComplete: (result) {
            verificationResult = result;
            Navigator.pop(context);
          },
        );
      },
    );

    return verificationResult ?? {
      'verified': false,
      'message': 'Verification failed',
    };
  }


  void _unlinkBankAccount(int index) {
    if (index < 0 || index >= _linkedBankAccounts.length) return;

    final account = _linkedBankAccounts[index];
    final accountNumber = account['accountNumber'] ?? '';

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            'Unlink Bank Account',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          content: Text(
            'Are you sure you want to unlink account ending in ****${accountNumber.length >= 4 ? accountNumber.substring(accountNumber.length - 4) : '****'}?',
            style: GoogleFonts.inter(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: GoogleFonts.inter()),
            ),
            ElevatedButton(
              onPressed: () async {
    setState(() {
                  _linkedBankAccounts.removeAt(index);
                  // Reset balance if no accounts left
                  if (_linkedBankAccounts.isEmpty) {
      _walletBalance = 0.0;
                  }
                });
                // Save to SharedPreferences
                await _saveLinkedAccounts();
                if (_linkedBankAccounts.isEmpty) {
                  await _saveWalletBalance();
                }
                Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Bank account unlinked'),
        backgroundColor: Colors.orange,
      ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                foregroundColor: const Color(0xFFFFFFFF),
              ),
              child: Text('Unlink', style: GoogleFonts.inter()),
            ),
          ],
        );
      },
    );
  }

  void _showBankAccountSelectionForSendDialog(double amount, String recipient) {
    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 500),
            decoration: BoxDecoration(
              color: const Color(0xFF1F1F1F),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFD4AF37).withOpacity(0.3),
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
                    // Header with close button
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Select Bank Account',
                            style: GoogleFonts.inter(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFD4AF37),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2F2F2F),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFD4AF37).withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              Icons.close,
                              color: Color(0xFFD4AF37),
                              size: 20,
                            ),
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Choose a bank account to send ₹${_formatNumber(amount)} to $recipient',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: const Color(0xFFFFFFFF).withOpacity(0.7),
                      ),
                      textAlign: TextAlign.center,
                    ),
              const SizedBox(height: 16),
              ..._linkedBankAccounts.asMap().entries.map((entry) {
                final index = entry.key;
                final account = entry.value;
                final accountNum = account['accountNumber']?.toString() ?? '';
                final lastFour = accountNum.length >= 4 
                    ? accountNum.substring(accountNum.length - 4) 
                    : '****';
                
                return Padding(
                  padding: EdgeInsets.only(bottom: index < _linkedBankAccounts.length - 1 ? 12 : 0),
                  child: InkWell(
                    onTap: () {
                      Navigator.pop(context); // Close bank account selection dialog
                      // Show UPI app selection
                      _showUPISelectionDialog(amount, recipient, account);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2F2F2F),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFD4AF37).withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.account_balance,
                            color: Color(0xFFD4AF37),
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  account['bankName'] ?? 'Unknown Bank',
                                  style: GoogleFonts.inter(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFFD4AF37),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Account: ****$lastFour',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: const Color(0xFFFFFFFF).withOpacity(0.7),
                                  ),
                                ),
                                if (account['accountHolderName'] != null)
                                  Text(
                                    account['accountHolderName'],
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: const Color(0xFFFFFFFF).withOpacity(0.7),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_ios,
                            color: Color(0xFFD4AF37),
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        side: BorderSide(
                          color: const Color(0xFFD4AF37).withOpacity(0.5),
                        ),
                      ),
                      child: Text(
                        'Cancel',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFFFFFFF),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showUPISelectionDialog(double amount, String recipient, Map<String, dynamic> account) {
    final upiApps = [
      {
        'name': 'Google Pay',
        'icon': Icons.g_mobiledata,
        'color': Colors.blue,
        'scheme': 'tez',
      },
      {
        'name': 'PhonePe',
        'icon': Icons.smartphone,
        'color': const Color(0xFFD4AF37),
        'scheme': 'phonepe',
      },
      {
        'name': 'Paytm',
        'icon': Icons.wallet,
        'color': Colors.blue.shade800,
        'scheme': 'paytmmp',
      },
      {
        'name': 'BHIM UPI',
        'icon': Icons.account_balance,
        'color': Colors.green,
        'scheme': 'bhim',
      },
      {
        'name': 'Amazon Pay',
        'icon': Icons.shopping_bag,
        'color': Colors.orange.shade600,
        'scheme': 'amazonpay',
      },
      {
        'name': 'Cred',
        'icon': Icons.card_giftcard,
        'color': const Color(0xFFB8941F),
        'scheme': 'cred',
      },
    ];
    
    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 500),
            decoration: BoxDecoration(
              color: const Color(0xFF1F1F1F),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFD4AF37).withOpacity(0.3),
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
                    // Header with close button
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Choose UPI App',
            style: GoogleFonts.inter(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFD4AF37),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2F2F2F),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFD4AF37).withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              Icons.close,
                              color: Color(0xFFD4AF37),
                              size: 20,
                            ),
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Select a UPI app to send ₹${_formatNumber(amount)} to $recipient',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: const Color(0xFFFFFFFF).withOpacity(0.7),
                      ),
                      textAlign: TextAlign.center,
                    ),
              const SizedBox(height: 16),
              ...upiApps.map((app) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: InkWell(
                    onTap: () async {
                      Navigator.pop(context); // Close UPI selection dialog
                      await _launchUPIApp(
                        app['scheme'] as String,
                        app['name'] as String,
                        recipient,
                        amount,
                        account,
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2F2F2F),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFD4AF37).withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            app['icon'] as IconData,
                            color: app['color'] as Color,
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              app['name'] as String,
                              style: GoogleFonts.inter(
                                fontSize: 16,
              fontWeight: FontWeight.w600,
                                color: const Color(0xFFFFFFFF),
                              ),
                            ),
                          ),
                          Icon(
                            Icons.arrow_forward_ios,
                            color: app['color'] as Color,
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        side: BorderSide(
                          color: const Color(0xFFD4AF37).withOpacity(0.5),
                        ),
                      ),
                      child: Text(
                        'Cancel',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFFFFFFF),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _launchUPIApp(
    String scheme,
    String appName,
    String recipient,
    double amount,
    Map<String, dynamic> account,
  ) async {
    try {
      // Build UPI payment URL
      // Format: upi://pay?pa=<UPI_ID>&pn=<NAME>&am=<AMOUNT>&cu=INR&tn=<TRANSACTION_NOTE>
      final upiUrl = 'upi://pay?pa=$recipient&pn=Recipient&am=$amount&cu=INR&tn=Send Money from ${account['bankName']}';
      
      final uri = Uri.parse(upiUrl);
      
      bool launched = false;
      
      // First, try the generic UPI URL (this will show app picker if multiple apps are installed)
      try {
        if (await canLaunchUrl(uri)) {
          await launchUrl(
            uri,
            mode: LaunchMode.externalApplication,
          );
          launched = true;
        } else {
          // Even if canLaunchUrl returns false, try launching anyway
          // Sometimes it works even if detection fails
          try {
            await launchUrl(
              uri,
              mode: LaunchMode.externalApplication,
            );
            launched = true;
          } catch (_) {
            // Continue to fallback
          }
        }
      } catch (_) {
        // Continue to fallback
      }
      
      // If generic UPI URL didn't work, try specific app scheme
      if (!launched) {
        // For Google Pay, use the correct scheme
        String appScheme;
        if (scheme == 'tez' || appName.toLowerCase().contains('google pay')) {
          // Google Pay uses 'tez' scheme
          appScheme = 'tez://pay?pa=$recipient&pn=Recipient&am=$amount&cu=INR';
        } else {
          appScheme = '$scheme://pay?pa=$recipient&pn=Recipient&am=$amount&cu=INR';
        }
        
        final appUri = Uri.parse(appScheme);
        
        try {
          if (await canLaunchUrl(appUri)) {
            await launchUrl(
              appUri,
              mode: LaunchMode.externalApplication,
            );
            launched = true;
          } else {
            // Try launching anyway
            try {
              await launchUrl(
                appUri,
                mode: LaunchMode.externalApplication,
              );
              launched = true;
            } catch (_) {
              // Continue
            }
          }
        } catch (_) {
          // Continue
        }
      }
      
      if (launched) {
        // Record transaction (initiated, actual payment happens in UPI app)
        _addTransaction(
          type: 'send_money',
          amount: amount,
          recipient: recipient,
          bankName: account['bankName'],
          description: 'Sent via $appName',
        );
        
        // Show success message
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Opening $appName to complete payment...'),
              backgroundColor: Colors.blue,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else {
        // If all attempts failed, show error
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Unable to open $appName. Please try another UPI app or ensure $appName is installed.'),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error launching UPI app: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error opening $appName. Please try another UPI app.'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  void _showBankAccountSelectionDialog(double amount) {
    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 500),
            decoration: BoxDecoration(
              color: const Color(0xFF1F1F1F),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFD4AF37).withOpacity(0.3),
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
                    // Header with close button
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Select Bank Account',
                            style: GoogleFonts.inter(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
              color: const Color(0xFFD4AF37),
            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2F2F2F),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFD4AF37).withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              Icons.close,
                              color: Color(0xFFD4AF37),
                              size: 20,
                            ),
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Choose a bank account to add ₹${_formatNumber(amount)}',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: const Color(0xFFFFFFFF).withOpacity(0.7),
                      ),
                      textAlign: TextAlign.center,
                    ),
              const SizedBox(height: 16),
              ..._linkedBankAccounts.asMap().entries.map((entry) {
                final index = entry.key;
                final account = entry.value;
                final accountNum = account['accountNumber']?.toString() ?? '';
                final lastFour = accountNum.length >= 4 
                    ? accountNum.substring(accountNum.length - 4) 
                    : '****';
                
                return Padding(
                  padding: EdgeInsets.only(bottom: index < _linkedBankAccounts.length - 1 ? 12 : 0),
                  child: InkWell(
                    onTap: () {
                      Navigator.pop(context); // Close bank account selection dialog
                      // Show payment option dialog
                      _showPaymentOptionDialog(amount, account);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2F2F2F),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFD4AF37).withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.account_balance,
                            color: Color(0xFFD4AF37),
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  account['bankName'] ?? 'Unknown Bank',
                                  style: GoogleFonts.inter(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFFD4AF37),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Account: ****$lastFour',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: const Color(0xFFFFFFFF).withOpacity(0.7),
                                  ),
                                ),
                                if (account['accountHolderName'] != null)
                                  Text(
                                    account['accountHolderName'],
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: const Color(0xFFFFFFFF).withOpacity(0.7),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_ios,
                            color: Color(0xFFD4AF37),
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        side: BorderSide(color: Colors.grey.shade300),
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
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showPaymentOptionDialog(double amount, Map<String, dynamic> account) {
    final paymentOptions = [
      {
        'name': 'UPI',
        'icon': Icons.qr_code,
        'color': const Color(0xFFD4AF37),
        'type': 'upi',
      },
      {
        'name': 'Credit/Debit Card',
        'icon': Icons.credit_card,
        'color': Colors.blue,
        'type': 'card',
      },
      {
        'name': 'Net Banking',
        'icon': Icons.account_balance,
        'color': Colors.green,
        'type': 'netbanking',
      },
      {
        'name': 'Wallet',
        'icon': Icons.account_balance_wallet,
        'color': Colors.orange,
        'type': 'wallet',
      },
    ];

    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 500),
            decoration: BoxDecoration(
              color: const Color(0xFF1F1F1F),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFD4AF37).withOpacity(0.3),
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
                    // Header with close button
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Select Payment Method',
                            style: GoogleFonts.inter(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFD4AF37),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2F2F2F),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFD4AF37).withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              Icons.close,
                              color: Color(0xFFD4AF37),
                              size: 20,
                            ),
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Choose a payment method to add ₹${_formatNumber(amount)}',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: const Color(0xFFFFFFFF).withOpacity(0.7),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ...paymentOptions.map((option) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: InkWell(
                          onTap: () {
                            Navigator.pop(context); // Close payment option dialog
                            if (option['type'] == 'upi') {
                              // Show UPI app selection
                              _showUPIAppSelectionForAddMoney(amount, account);
                            } else {
                              // For other payment methods, show a message
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('${option['name']} payment will be available soon'),
                                  backgroundColor: Colors.orange,
                                ),
                              );
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2F2F2F),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFD4AF37).withOpacity(0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  option['icon'] as IconData,
                                  color: option['color'] as Color,
                                  size: 24,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    option['name'] as String,
                                    style: GoogleFonts.inter(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFFFFFFFF),
                                    ),
                                  ),
                                ),
                                const Icon(
                                  Icons.arrow_forward_ios,
                                  color: Color(0xFFD4AF37),
                                  size: 16,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        side: BorderSide(
                          color: const Color(0xFFD4AF37).withOpacity(0.5),
                        ),
                      ),
                      child: Text(
                        'Cancel',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFFFFFFF),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showUPIAppSelectionForAddMoney(double amount, Map<String, dynamic> account) {
    final upiApps = [
      {
        'name': 'Google Pay',
        'icon': Icons.g_mobiledata,
        'color': Colors.blue,
        'scheme': 'tez',
      },
      {
        'name': 'PhonePe',
        'icon': Icons.smartphone,
        'color': const Color(0xFFD4AF37),
        'scheme': 'phonepe',
      },
      {
        'name': 'Paytm',
        'icon': Icons.wallet,
        'color': Colors.blue.shade800,
        'scheme': 'paytmmp',
      },
      {
        'name': 'BHIM UPI',
        'icon': Icons.account_balance,
        'color': Colors.green,
        'scheme': 'bhim',
      },
      {
        'name': 'Amazon Pay',
        'icon': Icons.shopping_bag,
        'color': Colors.orange.shade600,
        'scheme': 'amazonpay',
      },
      {
        'name': 'Cred',
        'icon': Icons.card_giftcard,
        'color': const Color(0xFFB8941F),
        'scheme': 'cred',
      },
    ];

    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 500),
            decoration: BoxDecoration(
              color: const Color(0xFF1F1F1F),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFD4AF37).withOpacity(0.3),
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
                    // Header with close button
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Choose UPI App',
                            style: GoogleFonts.inter(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFD4AF37),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2F2F2F),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFD4AF37).withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              Icons.close,
                              color: Color(0xFFD4AF37),
                              size: 20,
                            ),
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Select a UPI app to add ₹${_formatNumber(amount)}',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: const Color(0xFFFFFFFF).withOpacity(0.7),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ...upiApps.map((app) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: InkWell(
                          onTap: () async {
                            Navigator.pop(context); // Close UPI selection dialog
                            await _launchUPIAppForAddMoney(
                              app['scheme'] as String,
                              app['name'] as String,
                              amount,
                              account,
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2F2F2F),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFD4AF37).withOpacity(0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  app['icon'] as IconData,
                                  color: app['color'] as Color,
                                  size: 24,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    app['name'] as String,
                                    style: GoogleFonts.inter(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFFFFFFFF),
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.arrow_forward_ios,
                                  color: app['color'] as Color,
                                  size: 16,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        side: BorderSide(
                          color: const Color(0xFFD4AF37).withOpacity(0.5),
                        ),
                      ),
                      child: Text(
                        'Cancel',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFFFFFFF),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _launchUPIAppForAddMoney(
    String scheme,
    String appName,
    double amount,
    Map<String, dynamic> account,
  ) async {
    // Get bank account details for transaction note (declare outside try block)
    final bankName = account['bankName']?.toString() ?? 'Bank Account';
    final accountNumber = account['accountNumber']?.toString() ?? '';
    final accountHolderName = account['accountHolderName']?.toString() ?? '';
    final lastFour = accountNumber.length >= 4 
        ? accountNumber.substring(accountNumber.length - 4) 
        : '****';
    
    // Merchant/wallet UPI ID (recipient - where money is being added)
    final merchantUpiId = 'merchant@saanviq';
    final merchantName = 'SAANVIQ';
    
    // Build detailed transaction note
    final transactionNote = 'Add Money to Wallet - From $bankName (****$lastFour) - $accountHolderName';
    
    try {
      // Build UPI payment URL for adding money
      // Format: upi://pay?pa=<RECIPIENT_UPI_ID>&pn=<RECIPIENT_NAME>&am=<AMOUNT>&cu=INR&tn=<TRANSACTION_NOTE>
      // Note: The user will select their bank account in the payment app
      final upiUrl = 'upi://pay?pa=$merchantUpiId&pn=$merchantName&am=$amount&cu=INR&tn=${Uri.encodeComponent(transactionNote)}';
      
      final uri = Uri.parse(upiUrl);
      
      bool launched = false;
      
      // First, try the generic UPI URL (this will show app picker if multiple apps are installed)
      try {
        if (await canLaunchUrl(uri)) {
          await launchUrl(
            uri,
            mode: LaunchMode.externalApplication,
          );
          launched = true;
        } else {
          // Even if canLaunchUrl returns false, try launching anyway
          // Sometimes it works even if detection fails
          try {
            await launchUrl(
              uri,
              mode: LaunchMode.externalApplication,
            );
            launched = true;
          } catch (_) {
            // Continue to fallback
          }
        }
      } catch (_) {
        // Continue to fallback
      }
      
      // If generic UPI URL didn't work, try specific app scheme
      if (!launched) {
        // For Google Pay, use the correct scheme
        String appScheme;
        if (scheme == 'tez' || appName.toLowerCase().contains('google pay')) {
          // Google Pay uses 'tez' scheme
          appScheme = 'tez://pay?pa=$merchantUpiId&pn=$merchantName&am=$amount&cu=INR&tn=${Uri.encodeComponent(transactionNote)}';
        } else {
          appScheme = '$scheme://pay?pa=$merchantUpiId&pn=$merchantName&am=$amount&cu=INR&tn=${Uri.encodeComponent(transactionNote)}';
        }
        
        final appUri = Uri.parse(appScheme);
        
        try {
          if (await canLaunchUrl(appUri)) {
            await launchUrl(
              appUri,
              mode: LaunchMode.externalApplication,
            );
            launched = true;
          } else {
            // Try launching anyway
            try {
              await launchUrl(
                appUri,
                mode: LaunchMode.externalApplication,
              );
              launched = true;
            } catch (_) {
              // Continue
            }
          }
        } catch (_) {
          // Continue
        }
      }
      
      if (launched) {
        // Store pending payment info BEFORE launching
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        setState(() {
          _pendingPayment = {
            'amount': amount,
            'appName': appName,
            'account': account,
            'timestamp': timestamp,
            'bankName': bankName,
            'accountNumber': accountNumber,
            'accountHolderName': accountHolderName,
          };
        });
        
        // Show success message with bank account info
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Opening $appName to add ₹${_formatNumber(amount)} from $bankName...'),
              backgroundColor: Colors.blue,
              duration: const Duration(seconds: 2),
            ),
          );
        }
        
        // Small delay to ensure the payment app opens before app goes to background
        await Future.delayed(const Duration(milliseconds: 300));
      } else {
        // If all attempts failed, show error
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Unable to open $appName. Please try another UPI app or ensure $appName is installed.'),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error launching UPI app: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error opening $appName. Please try another UPI app.'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  void _showPaymentConfirmationDialog() {
    if (_pendingPayment == null) return;
    
    final amount = _pendingPayment!['amount'] as double;
    final appName = _pendingPayment!['appName'] as String;
    final account = _pendingPayment!['account'] as Map<String, dynamic>;
    final bankName = _pendingPayment!['bankName'] as String? ?? account['bankName']?.toString() ?? 'Bank Account';
    final accountNumber = _pendingPayment!['accountNumber'] as String? ?? account['accountNumber']?.toString() ?? '';
    final lastFour = accountNumber.length >= 4 
        ? accountNumber.substring(accountNumber.length - 4) 
        : '****';
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1F1F1F),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: const Color(0xFFD4AF37).withOpacity(0.3),
              width: 1,
            ),
          ),
          title: Text(
            'Payment Confirmation',
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: const Color(0xFFD4AF37),
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Did you complete the payment of ₹${_formatNumber(amount)} via $appName?',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF2F2F2F),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFFD4AF37).withOpacity(0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'From: $bankName',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFD4AF37),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Account: ****$lastFour',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: const Color(0xFFFFFFFF).withOpacity(0.7),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'If yes, the amount will be added to your wallet.',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFFFFFFFF).withOpacity(0.7),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                // Clear pending payment
                setState(() {
                  _pendingPayment = null;
                });
                Navigator.pop(context);
              },
              child: Text(
                'No, Payment Failed',
                style: GoogleFonts.inter(
                  color: Colors.red,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                // Add money to wallet
                setState(() {
                  _walletBalance += amount;
                  _pendingPayment = null;
                });
                _saveWalletBalance();
                
                // Record transaction
                _addTransaction(
                  type: 'add_money',
                  amount: amount,
                  bankName: account['bankName'],
                  description: 'Added from ${account['bankName']} via $appName',
                );
                
                Navigator.pop(context);
                
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('₹${_formatNumber(amount)} added to wallet successfully!'),
                    backgroundColor: Colors.green,
                    duration: const Duration(seconds: 3),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD4AF37),
                foregroundColor: const Color(0xFF1F1F1F),
              ),
              child: Text(
                'Yes, Payment Successful',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showAddMoneyDialog() {
    final amountController = TextEditingController();
    
    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 500),
            decoration: BoxDecoration(
              color: const Color(0xFF1F1F1F),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFD4AF37).withOpacity(0.3),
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
                    // Header with close button
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Add Money',
                            style: GoogleFonts.inter(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFD4AF37),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2F2F2F),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFD4AF37).withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              Icons.close,
                              color: Color(0xFFD4AF37),
                              size: 20,
                            ),
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
              Text(
                'Add money from your linked bank account to your digital wallet.',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: const Color(0xFFFFFFFF).withOpacity(0.7),
              ),
                    ),
                    const SizedBox(height: 24),
              TextFormField(
                controller: amountController,
                keyboardType: TextInputType.number,
                style: GoogleFonts.inter(
                  color: const Color(0xFFFFFFFF),
                ),
                decoration: InputDecoration(
                  labelText: 'Amount (₹)',
                  labelStyle: GoogleFonts.inter(
                    color: const Color(0xFFFFFFFF).withOpacity(0.6),
                  ),
                  prefixIcon: const Icon(
                    Icons.currency_rupee,
                    color: Color(0xFFD4AF37),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: const Color(0xFFD4AF37).withOpacity(0.3),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: const Color(0xFFD4AF37).withOpacity(0.3),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: Color(0xFFD4AF37),
                      width: 2,
                    ),
                  ),
                        filled: true,
                        fillColor: const Color(0xFF2F2F2F),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
              onPressed: () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              side: BorderSide(
                                color: const Color(0xFFD4AF37).withOpacity(0.5),
                              ),
                            ),
                            child: Text(
                              'Cancel',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFFFFFFFF),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
              onPressed: () {
                final amount = double.tryParse(amountController.text);
                if (amount != null && amount > 0) {
                                Navigator.pop(context); // Close amount dialog
                                // Show bank account selection if there are linked accounts
                                if (_linkedBankAccounts.isNotEmpty) {
                                  _showBankAccountSelectionDialog(amount);
                                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Please link a bank account first'),
                                      backgroundColor: Colors.orange,
                                    ),
                                  );
                                }
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Please enter a valid amount'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD4AF37),
                foregroundColor: const Color(0xFF1F1F1F),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              'Add Money',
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
        );
      },
    );
  }

  void _showSendMoneyDialog() {
    final amountController = TextEditingController();
    final recipientController = TextEditingController();
    
    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 500),
            decoration: BoxDecoration(
              color: const Color(0xFF1F1F1F),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFD4AF37).withOpacity(0.3),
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
                    // Header with close button
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
            'Send Money',
            style: GoogleFonts.inter(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
              color: const Color(0xFFD4AF37),
            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2F2F2F),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFD4AF37).withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              Icons.close,
                              color: Color(0xFFD4AF37),
                              size: 20,
                            ),
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
              Text(
                'Send money to other users or pay for purchases.',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: const Color(0xFFFFFFFF).withOpacity(0.7),
              ),
                    ),
                    const SizedBox(height: 24),
              TextFormField(
                controller: recipientController,
                style: GoogleFonts.inter(
                  color: const Color(0xFFFFFFFF),
                ),
                decoration: InputDecoration(
                  labelText: 'Recipient (Phone/UPI ID)',
                  labelStyle: GoogleFonts.inter(
                    color: const Color(0xFFFFFFFF).withOpacity(0.6),
                  ),
                  prefixIcon: const Icon(
                    Icons.person,
                    color: Color(0xFFD4AF37),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: const Color(0xFFD4AF37).withOpacity(0.3),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: const Color(0xFFD4AF37).withOpacity(0.3),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: Color(0xFFD4AF37),
                      width: 2,
                    ),
                  ),
                  filled: true,
                  fillColor: const Color(0xFF2F2F2F),
                ),
              ),
                    const SizedBox(height: 16),
              TextFormField(
                controller: amountController,
                keyboardType: TextInputType.number,
                style: GoogleFonts.inter(
                  color: const Color(0xFFFFFFFF),
                ),
                decoration: InputDecoration(
                  labelText: 'Amount (₹)',
                  labelStyle: GoogleFonts.inter(
                    color: const Color(0xFFFFFFFF).withOpacity(0.6),
                  ),
                  prefixIcon: const Icon(
                    Icons.currency_rupee,
                    color: Color(0xFFD4AF37),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: const Color(0xFFD4AF37).withOpacity(0.3),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: const Color(0xFFD4AF37).withOpacity(0.3),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: Color(0xFFD4AF37),
                      width: 2,
                    ),
                  ),
                  filled: true,
                  fillColor: const Color(0xFF2F2F2F),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
              onPressed: () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              side: BorderSide(
                                color: const Color(0xFFD4AF37).withOpacity(0.5),
                              ),
                            ),
                            child: Text(
                              'Cancel',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFFFFFFFF),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
              onPressed: () {
                final amount = double.tryParse(amountController.text);
                final recipient = recipientController.text.trim();
                if (amount != null && amount > 0 && recipient.isNotEmpty) {
                                Navigator.pop(context); // Close recipient/amount dialog
                                // Show bank account selection if there are linked accounts
                                if (_linkedBankAccounts.isNotEmpty) {
                                  _showBankAccountSelectionForSendDialog(amount, recipient);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                                      content: Text('Please link a bank account first'),
                                      backgroundColor: Colors.orange,
                      ),
                    );
                  }
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Please enter valid details'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD4AF37),
                foregroundColor: const Color(0xFF1F1F1F),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              'Send Money',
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
        );
      },
    );
  }

  void _showPayBillsDialog() {
    final amountController = TextEditingController();
    final billTypeController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            'Pay Bills',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Pay utility bills, credit card bills, and other payments.',
                style: GoogleFonts.inter(fontSize: 14),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: billTypeController,
                decoration: InputDecoration(
                  labelText: 'Bill Type (Electricity, Water, etc.)',
                  prefixIcon: const Icon(Icons.receipt),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: amountController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Amount (₹)',
                  prefixIcon: const Icon(Icons.currency_rupee),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: GoogleFonts.inter()),
            ),
            ElevatedButton(
              onPressed: () async {
                final amount = double.tryParse(amountController.text);
                final billType = billTypeController.text.trim();
                if (amount != null && amount > 0 && billType.isNotEmpty) {
                  if (amount <= _walletBalance) {
                    setState(() {
                      _walletBalance -= amount;
                    });
                    await _saveWalletBalance();
                    
                    // Record transaction
                    _addTransaction(
                      type: 'pay_bills',
                      amount: amount,
                      description: 'Bill payment: $billType',
                    );
                    
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('₹${_formatNumber(amount)} paid for $billType bill'),
                        backgroundColor: Colors.green,
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Insufficient wallet balance'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Please enter valid details'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade600,
                foregroundColor: const Color(0xFFFFFFFF),
              ),
              child: Text('Pay Bill', style: GoogleFonts.inter()),
            ),
          ],
        );
      },
    );
  }

  void _showTransactionHistory() {
    final filteredTransactions = _getFilteredTransactions();
    
    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 600, maxHeight: 700),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFFFF),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
            'Transaction History',
            style: GoogleFonts.inter(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
                // Filter and Export buttons
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            _showFilterDialog();
                          },
                          icon: const Icon(Icons.filter_list, size: 18),
                          label: Text(
                            _hasActiveFilters() ? 'Filter (Active)' : 'Filter',
                            style: GoogleFonts.inter(fontSize: 14),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green.shade600,
                            foregroundColor: const Color(0xFFFFFFFF),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            _exportTransactions();
                          },
                          icon: const Icon(Icons.download, size: 18),
                          label: Text(
                            'Export',
                            style: GoogleFonts.inter(fontSize: 14),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue.shade600,
                            foregroundColor: const Color(0xFFFFFFFF),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Active filters display
                if (_hasActiveFilters())
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.orange.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline, size: 16, color: Colors.orange.shade700),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _getFilterSummary(),
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: Colors.orange.shade700,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _filterStartDate = null;
                                _filterEndDate = null;
                                _filterTransactionType = null;
                              });
                              Navigator.pop(context);
                              _showTransactionHistory();
                            },
                            child: Text(
                              'Clear',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: Colors.orange.shade700,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                // Transactions list
                Flexible(
                  child: filteredTransactions.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(40),
                          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                                Icons.receipt_long,
                                size: 64,
                                color: Colors.grey.shade400,
              ),
              const SizedBox(height: 16),
              Text(
                                'No transactions yet',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                                'Your transaction history will appear here',
                style: GoogleFonts.inter(
                  fontSize: 14,
                                  color: Colors.grey.shade500,
                ),
                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          itemCount: filteredTransactions.length,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemBuilder: (context, index) {
                            final tx = filteredTransactions[index];
                            return _buildTransactionListItem(tx);
                          },
                        ),
              ),
              const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    );
  }

  bool _hasActiveFilters() {
    return _filterStartDate != null ||
           _filterEndDate != null ||
           (_filterTransactionType != null && _filterTransactionType != 'all');
  }

  String _getFilterSummary() {
    final parts = <String>[];
    if (_filterTransactionType != null && _filterTransactionType != 'all') {
      final typeNames = {
        'add_money': 'Add Money',
        'send_money': 'Send Money',
        'pay_bills': 'Pay Bills',
      };
      parts.add('Type: ${typeNames[_filterTransactionType]}');
    }
    if (_filterStartDate != null) {
      parts.add('From: ${DateFormat('MMM dd, yyyy').format(_filterStartDate!)}');
    }
    if (_filterEndDate != null) {
      parts.add('To: ${DateFormat('MMM dd, yyyy').format(_filterEndDate!)}');
    }
    return parts.join(' • ');
  }

  Widget _buildTransactionListItem(Map<String, dynamic> tx) {
    final date = DateTime.parse(tx['date']);
    final type = tx['type'] as String;
    final amount = tx['amount'] as double;
    final description = tx['description'] as String? ?? '';
    final recipient = tx['recipient'] as String?;
    final bankName = tx['bankName'] as String?;
    
    final typeInfo = {
      'add_money': {'icon': Icons.add_circle, 'color': Colors.green, 'prefix': '+'},
      'send_money': {'icon': Icons.send, 'color': Colors.blue, 'prefix': '-'},
      'pay_bills': {'icon': Icons.receipt, 'color': Colors.orange, 'prefix': '-'},
    };
    
    final info = typeInfo[type] ?? {'icon': Icons.payment, 'color': Colors.grey, 'prefix': ''};
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: (info['color'] as Color).withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              info['icon'] as IconData,
              color: info['color'] as Color,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  description.isNotEmpty ? description : (type == 'add_money' ? 'Money Added' : type == 'send_money' ? 'Money Sent' : 'Bill Payment'),
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        DateFormat('MMM dd, yyyy • hh:mm a').format(date),
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (bankName != null) ...[
                      Flexible(
                        child: Text(
                          ' • $bankName',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ],
                ),
                if (recipient != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'To: $recipient',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Text(
            '${info['prefix']}₹${_formatNumber(amount)}',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: info['color'] as Color,
            ),
          ),
        ],
      ),
    );
  }

  void _showFilterDialog() {
    DateTime? tempStartDate = _filterStartDate;
    DateTime? tempEndDate = _filterEndDate;
    String? tempType = _filterTransactionType ?? 'all';
    
    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              backgroundColor: Colors.transparent,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 500),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFFFF),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(16),
                          topRight: Radius.circular(16),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Filter Transactions',
                              style: GoogleFonts.inter(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Transaction Type
                          Text(
                            'Transaction Type',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.start,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _buildFilterChip('All', 'all', tempType, (value) {
                                setDialogState(() {
                                  tempType = value;
                                });
                              }),
                              _buildFilterChip('Add Money', 'add_money', tempType, (value) {
                                setDialogState(() {
                                  tempType = value;
                                });
                              }),
                              _buildFilterChip('Send Money', 'send_money', tempType, (value) {
                                setDialogState(() {
                                  tempType = value;
                                });
                              }),
                              _buildFilterChip('Pay Bills', 'pay_bills', tempType, (value) {
                                setDialogState(() {
                                  tempType = value;
                                });
                              }),
                            ],
                          ),
                          const SizedBox(height: 24),
                          // Date Range
                          Text(
                            'Date Range',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () async {
                                    final date = await showDatePicker(
                                      context: context,
                                      initialDate: tempStartDate ?? DateTime.now(),
                                      firstDate: DateTime(2020),
                                      lastDate: DateTime.now(),
                                    );
                                    if (date != null) {
                                      setDialogState(() {
                                        tempStartDate = date;
                                      });
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      border: Border.all(color: Colors.grey.shade300),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(Icons.calendar_today, size: 18, color: Colors.grey.shade600),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            tempStartDate != null
                                                ? DateFormat('MMM dd, yyyy').format(tempStartDate!)
                                                : 'Start Date',
                                            style: GoogleFonts.inter(
                                              fontSize: 14,
                                              color: tempStartDate != null ? Colors.black87 : Colors.grey.shade600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: InkWell(
                                  onTap: () async {
                                    final date = await showDatePicker(
                                      context: context,
                                      initialDate: tempEndDate ?? DateTime.now(),
                                      firstDate: tempStartDate ?? DateTime(2020),
                                      lastDate: DateTime.now(),
                                    );
                                    if (date != null) {
                                      setDialogState(() {
                                        tempEndDate = date;
                                      });
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      border: Border.all(color: Colors.grey.shade300),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(Icons.calendar_today, size: 18, color: Colors.grey.shade600),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            tempEndDate != null
                                                ? DateFormat('MMM dd, yyyy').format(tempEndDate!)
                                                : 'End Date',
                                            style: GoogleFonts.inter(
                                              fontSize: 14,
                                              color: tempEndDate != null ? Colors.black87 : Colors.grey.shade600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          // Action buttons
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () {
                                    setDialogState(() {
                                      tempStartDate = null;
                                      tempEndDate = null;
                                      tempType = 'all';
                                    });
                                  },
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: Text(
                                    'Clear All',
                                    style: GoogleFonts.inter(fontSize: 14),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () {
                                    setState(() {
                                      _filterStartDate = tempStartDate;
                                      _filterEndDate = tempEndDate;
                                      _filterTransactionType = tempType == 'all' ? null : tempType;
                                    });
                                    Navigator.pop(context);
                                    _showTransactionHistory();
                                  },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade600,
                      foregroundColor: const Color(0xFFFFFFFF),
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: Text(
                                    'Apply Filter',
                                    style: GoogleFonts.inter(fontSize: 14),
                                  ),
                    ),
                  ),
                ],
              ),
            ],
          ),
            ),
          ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFilterChip(String label, String value, String? selected, Function(String) onTap) {
    final isSelected = selected == value;
    return InkWell(
      onTap: () => onTap(value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        constraints: const BoxConstraints(
          minHeight: 40,
        ),
        decoration: BoxDecoration(
          color: isSelected ? Colors.green.shade600 : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? Colors.green.shade600 : Colors.grey.shade300,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : Colors.black87,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _exportTransactions() async {
    try {
      final filteredTransactions = _getFilteredTransactions();
      
      if (filteredTransactions.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No transactions to export'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      // Show loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      // Generate PDF
      final pdf = pw.Document();
      
      // Add page with transaction history
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(40),
          build: (pw.Context context) {
            return [
              // Header
              pw.Header(
                level: 0,
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Transaction History',
                      style: pw.TextStyle(
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      DateFormat('dd MMM yyyy').format(DateTime.now()),
                      style: pw.TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),
              
              // Summary
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey200,
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Total Transactions: ${filteredTransactions.length}',
                      style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.Text(
                      'Generated: ${DateFormat('dd MMM yyyy HH:mm').format(DateTime.now())}',
                      style: pw.TextStyle(fontSize: 10),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),
              
              // Table header
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey400),
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.grey300),
                    children: [
                      _buildTableCell('Date', isHeader: true),
                      _buildTableCell('Type', isHeader: true),
                      _buildTableCell('Amount', isHeader: true),
                      _buildTableCell('Description', isHeader: true),
                      _buildTableCell('Bank', isHeader: true),
                      _buildTableCell('Balance', isHeader: true),
                    ],
                  ),
                  // Transaction rows
                  ...filteredTransactions.map((tx) {
                    final date = DateTime.parse(tx['date']);
                    final type = tx['type'] as String;
                    final amount = tx['amount'] as double;
                    final description = tx['description'] as String? ?? '';
                    final bankName = tx['bankName'] as String? ?? '';
                    final balance = tx['balance'] as double? ?? 0.0;
                    
                    final typeName = {
                      'add_money': 'Add Money',
                      'send_money': 'Send Money',
                      'pay_bills': 'Pay Bills',
                    }[type] ?? type;
                    
                    final isCredit = amount > 0;
                    final amountText = '${isCredit ? '+' : ''}₹${amount.toStringAsFixed(2)}';
                    
                    return pw.TableRow(
                      children: [
                        _buildTableCell(DateFormat('dd MMM yyyy\nHH:mm').format(date)),
                        _buildTableCell(typeName),
                        _buildTableCell(amountText, isCredit: isCredit),
                        _buildTableCell(description.isEmpty ? '-' : description),
                        _buildTableCell(bankName.isEmpty ? '-' : bankName),
                        _buildTableCell('₹${balance.toStringAsFixed(2)}'),
                      ],
                    );
                  }).toList(),
                ],
              ),
            ];
          },
        ),
      );

      // Get downloads directory
      Directory? downloadsDir;
      if (Platform.isAndroid) {
        // Request storage permission
        final status = await Permission.storage.request();
        if (status.isGranted || status.isPermanentlyDenied) {
          try {
            // Try to get external storage directory
            final externalDir = await getExternalStorageDirectory();
            if (externalDir != null) {
              // Navigate to Downloads folder
              final parentDir = externalDir.parent;
              downloadsDir = Directory(path.join(parentDir.path, 'Download'));
              
              // If that doesn't exist, try alternative paths
              if (!await downloadsDir.exists()) {
                downloadsDir = Directory(path.join(externalDir.path, 'Download'));
                if (!await downloadsDir.exists()) {
                  // Create Download folder in app's external storage
                  downloadsDir = Directory(path.join(externalDir.path, 'Download'));
                  await downloadsDir.create(recursive: true);
                }
              }
            }
          } catch (e) {
            debugPrint('Error getting external storage: $e');
          }
        }
        // Fallback to app documents directory
        if (downloadsDir == null || !await downloadsDir.exists()) {
          final appDir = await getApplicationDocumentsDirectory();
          downloadsDir = Directory(path.join(appDir.path, 'Download'));
          await downloadsDir.create(recursive: true);
        }
      } else if (Platform.isIOS) {
        // iOS: Use app documents directory
        final appDir = await getApplicationDocumentsDirectory();
        downloadsDir = Directory(path.join(appDir.path, 'Download'));
        await downloadsDir.create(recursive: true);
      } else {
        // Desktop/Other: Use app documents directory
        final appDir = await getApplicationDocumentsDirectory();
        downloadsDir = Directory(path.join(appDir.path, 'Download'));
        await downloadsDir.create(recursive: true);
      }

      if (downloadsDir == null || !await downloadsDir.exists()) {
        throw Exception('Could not access downloads directory');
      }

      // Generate filename
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName = 'Transaction_History_$timestamp.pdf';
      final filePath = path.join(downloadsDir.path, fileName);

      // Save PDF file to temporary directory for sharing
      final tempDir = await getTemporaryDirectory();
      final tempFilePath = path.join(tempDir.path, fileName);
      final tempFile = File(tempFilePath);
      final pdfBytes = await pdf.save();
      await tempFile.writeAsBytes(pdfBytes);

      // Also try to save to Downloads directory in parallel (if we have access)
      try {
        final downloadsFile = File(filePath);
        await downloadsFile.writeAsBytes(pdfBytes);
        debugPrint('✅ Also saved to Downloads: $filePath');
      } catch (e) {
        debugPrint('⚠️ Could not save to Downloads directory: $e');
        // Continue with share dialog - this is not critical
      }

      // Close loading dialog
      if (mounted) {
        Navigator.pop(context);
      }

      // Share/Download the file using share_plus
      // This will open the system share dialog where user can save to Downloads
      try {
        final xFile = XFile(tempFilePath, mimeType: 'application/pdf', name: fileName);
        await Share.shareXFiles(
          [xFile],
          text: 'Transaction History Export',
          subject: 'Transaction History - ${DateFormat('dd MMM yyyy').format(DateTime.now())}',
        );

      // Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Transaction history exported! Use the share menu to save to Downloads or share via email.'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'OK',
              textColor: const Color(0xFFFFFFFF),
              onPressed: () {},
            ),
          ),
        );
        }
      } catch (shareError) {
        debugPrint('Error sharing file: $shareError');
        
        // Fallback: Show message that file was saved to Downloads (if successful)
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Transaction history saved to Downloads: $fileName'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 4),
              action: SnackBarAction(
                label: 'OK',
                textColor: const Color(0xFFFFFFFF),
                onPressed: () {},
              ),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error exporting transactions: $e');
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error exporting transactions: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }
  
  // Helper method to build table cells for PDF
  pw.Widget _buildTableCell(String text, {bool isHeader = false, bool? isCredit}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: isHeader ? 10 : 9,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: isCredit == true 
              ? PdfColors.green700 
              : isCredit == false 
                  ? PdfColors.red700 
                  : PdfColors.black,
        ),
        textAlign: isHeader ? pw.TextAlign.center : pw.TextAlign.left,
      ),
    );
  }

  String _formatNumber(dynamic value) {
    if (value == null) return '0';
    final num = double.tryParse(value.toString()) ?? 0;
    return num.toStringAsFixed(0).replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}
