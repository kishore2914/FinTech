import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'dart:math';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app_state.dart';
import '../../data/supabase_service.dart';
import '../../providers/cart_provider.dart';
import 'package:intl/intl.dart';

class LoanApplicationScreen extends StatefulWidget {
  final Map<String, dynamic>? arguments;
  
  const LoanApplicationScreen({
    super.key,
    this.arguments,
  });

  @override
  State<LoanApplicationScreen> createState() => _LoanApplicationScreenState();
}

class _LoanApplicationScreenState extends State<LoanApplicationScreen> {
  final _formKey = GlobalKey<FormState>();
  final SupabaseService _supabaseService = SupabaseService();
  
  // Controllers for form fields
  final _applicantNameController = TextEditingController();
  final _applicantEmailController = TextEditingController();
  final _applicantPhoneController = TextEditingController();
  final _applicantAddressController = TextEditingController();
  final _panNumberController = TextEditingController();
  final _aadhaarNumberController = TextEditingController();
  final _accountNumberController = TextEditingController();
  final _ifscCodeController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _monthlyIncomeController = TextEditingController();
  final _occupationController = TextEditingController();
  final _otherOccupationController = TextEditingController();
  final _loanAmountController = TextEditingController();
  final _tenureController = TextEditingController();
  final _dateOfBirthController = TextEditingController();
  final _pincodeController = TextEditingController();
  final _alternativePhoneController = TextEditingController();
  final _referralCodeController = TextEditingController();
  
  // Document files
  File? _aadhaarFile;
  File? _panFile;
  File? _salarySlipFile;
  File? _bankStatementFile;
  File? _passportPhotoFile;
  
  // State
  bool _isLoading = false;
  double _calculatedEMI = 0.0;
  bool _emiFromEMIPlan = false; // Flag to track if EMI came from EMI plan
  String _selectedLoanType = 'Gold';
  String _selectedTenure = '12';
  double _interestRate = 12.0;
  int? _selectedDownpayment = 10; // Default to 10%
  double? _downpaymentAmountFromEMI; // Downpayment amount from EMI plan (not calculated)
  double? _principalAmountFromEMI; // Principal amount from EMI plan (Product Price - Downpayment)
  
  // Merchant details
  String? _ownerName;
  String? _merchantBusinessName;
  String? _merchantReferralCode;
  bool _isLoadingMerchantDetails = false; // Flag to prevent infinite reload loop
  bool _hasAttemptedLoadMerchantDetails = false; // Track if we've already tried loading
  
  // Document upload URLs
  String? _aadhaarDocumentUrl;
  String? _panDocumentUrl;
  String? _salarySlipDocumentUrl;
  String? _bankStatementDocumentUrl;
  String? _passportPhotoUrl;
  
  // Date of Birth
  DateTime? _selectedDateOfBirth;
  
  // Occupation dropdown
  String? _selectedOccupation;
  final List<String> _occupationOptions = [
    'Salaried',
    'Self Employed',
    'Entrepreneur',
    'Retail Trader',
    'Others'
  ];

  // Bank name dropdown
  String? _selectedBankName;
  bool _bankNameManuallySelected = false; // Track if user manually selected bank name
  bool _bankNameOtherManuallySelected = false; // Track if user manually selected "Other"
  final List<String> _bankOptions = [
    'State Bank of India',
    'HDFC Bank',
    'ICICI Bank',
    'Axis Bank',
    'Kotak Mahindra Bank',
    'Punjab National Bank',
    'Bank of Baroda',
    'Canara Bank',
    'Union Bank of India',
    'Indian Bank',
    'IndusInd Bank',
    'Yes Bank',
    'IDFC First Bank',
    'Federal Bank',
    'South Indian Bank',
    'Karur Vysya Bank',
    'City Union Bank',
    'DCB Bank',
    'RBL Bank',
    'Bandhan Bank',
    'DBS Bank India',
    'Standard Chartered Bank',
    'HSBC Bank',
    'Citibank',
    'Deutsche Bank',
    'Other'
  ];

  final Map<String, Map<String, dynamic>> _loanTypes = {
    'Gold': {
      'interestRate': 10.0,
      'maxAmount': 500000,
    },
    'Silver': {
      'interestRate': 10.0,
      'maxAmount': 1000000,
    },
    'Diamond': {
      'interestRate': 15.0,
      'maxAmount': 10000000,
    },
    'General': {
      'interestRate': 14.0,
      'maxAmount': 2000000,
    },
  };
  
  bool _isLoanTypeLocked = false; // Lock loan type when coming from credit cards
  bool _isFromBeFinanceReady = false; // Track if coming from "Be Finance Ready" (General loan)

  @override
  void initState() {
    super.initState();
    // Add listener to loan amount controller to ensure it's always rounded
    _loanAmountController.addListener(_roundLoanAmount);
    _initializeData();
  }
  
  void _roundLoanAmount() {
    final text = _loanAmountController.text;
    if (text.isNotEmpty) {
      final parsedValue = double.tryParse(text);
      if (parsedValue != null && parsedValue != parsedValue.roundToDouble()) {
        final roundedValue = parsedValue.round();
        // Remove listener temporarily to avoid infinite loop
        _loanAmountController.removeListener(_roundLoanAmount);
        _loanAmountController.value = TextEditingValue(
          text: roundedValue.toString(),
          selection: TextSelection.collapsed(offset: roundedValue.toString().length),
        );
        // Re-add listener
        _loanAmountController.addListener(_roundLoanAmount);
      }
    }
  }
  
  @override
  void dispose() {
    _loanAmountController.removeListener(_roundLoanAmount);
    _applicantNameController.dispose();
    _applicantEmailController.dispose();
    _applicantPhoneController.dispose();
    _applicantAddressController.dispose();
    _panNumberController.dispose();
    _aadhaarNumberController.dispose();
    _accountNumberController.dispose();
    _ifscCodeController.dispose();
    _bankNameController.dispose();
    _monthlyIncomeController.dispose();
    _occupationController.dispose();
    _loanAmountController.dispose();
    _tenureController.dispose();
    _dateOfBirthController.dispose();
    _pincodeController.dispose();
    _alternativePhoneController.dispose();
    _referralCodeController.dispose();
    _otherOccupationController.dispose();
    super.dispose();
  }

  void _initializeData() async {
    // Check if this is a product purchase or cart checkout first (arguments take precedence)
    final isProductPurchase = widget.arguments?['isProductPurchase'] == true;
    final isCartCheckout = widget.arguments?['isCartCheckout'] == true;
    
    // Get loan type from arguments first to set initial state correctly
    final loanTypeFromArgs = widget.arguments?['loanType'] as String?;
    if (loanTypeFromArgs != null) {
      // Set loan type immediately to prevent showing default 'Gold' first
      setState(() {
        _selectedLoanType = loanTypeFromArgs;
        _interestRate = _loanTypes[loanTypeFromArgs]?['interestRate'] ?? 14.0;
      });
      
      // Check if coming from "Be Finance Ready" (General loan, not product purchase or cart checkout)
      if (loanTypeFromArgs == 'General' && !isProductPurchase && !isCartCheckout) {
        _isFromBeFinanceReady = true;
        _isLoanTypeLocked = true; // Lock to General only
      }
    }
    
    // Load arguments data FIRST (product purchase data) - this is critical and should be immediate
    // This ensures EMI and loan details are shown immediately
    if (widget.arguments != null) {
        final loanType = widget.arguments!['loanType'] ?? 'General';
        final tenure = widget.arguments!['tenure'];
        final productPrice = widget.arguments!['productPrice'];
        final downpaymentPercentage = widget.arguments!['downpaymentPercentage'];
        final downpaymentAmount = widget.arguments!['downpaymentAmount']; // Actual downpayment amount from EMI plan
        final principalAmount = widget.arguments!['principalAmount']; // Principal amount (Product Price - Downpayment)
        final totalAmount = widget.arguments!['totalAmount']; // Total Amount from EMI details (Principal + Interest)
        final interestRateFromArgs = widget.arguments!['interestRate']; // Interest rate from product/EMI plan
        final calculatedEMIFromArgs = widget.arguments!['calculatedEMI']; // Calculated EMI from EMI plan (using total amount as principal)
        
        debugPrint('📦 Initializing loan application with arguments:');
        debugPrint('   Loan Type: $loanType');
        debugPrint('   Tenure: $tenure');
        debugPrint('   Product Price (from EMI plan): $productPrice (type: ${productPrice.runtimeType})');
        debugPrint('   Downpayment Percentage: $downpaymentPercentage');
        debugPrint('   Downpayment Amount (from EMI plan): $downpaymentAmount (type: ${downpaymentAmount?.runtimeType})');
        debugPrint('   Principal Amount (from EMI plan): $principalAmount (type: ${principalAmount?.runtimeType})');
        debugPrint('   Total Amount (from EMI): $totalAmount (type: ${totalAmount?.runtimeType})');
        debugPrint('   Interest Rate (from EMI plan): $interestRateFromArgs (type: ${interestRateFromArgs?.runtimeType})');
        debugPrint('   Calculated EMI (from EMI plan): $calculatedEMIFromArgs (type: ${calculatedEMIFromArgs?.runtimeType})');
      
      // Parse and set loan amount - use principalAmount (Principal Amount from EMI plan)
      // The loan amount should be the Principal Amount, which is Product Price - Downpayment
      // This ensures "Loan Amount" field matches "Loan Amount (Principal)" in the green summary card
      double? parsedLoanAmount;
      
      // Use principalAmount as the loan amount (this is the Principal Amount from EMI plan)
      // Principal Amount = Product Price - Downpayment
      if (principalAmount != null) {
        if (principalAmount is num) {
          parsedLoanAmount = principalAmount.toDouble();
        } else if (principalAmount is String) {
          parsedLoanAmount = double.tryParse(principalAmount);
        } else {
          parsedLoanAmount = double.tryParse(principalAmount.toString());
        }
        
        if (parsedLoanAmount != null && parsedLoanAmount > 0) {
          // Round loan amount to nearest integer (no decimals)
          final roundedAmount = parsedLoanAmount.round();
          _loanAmountController.text = roundedAmount.toString();
          debugPrint('✅ Loan Amount set from Principal Amount (EMI plan): ₹$roundedAmount (rounded from $parsedLoanAmount)');
          debugPrint('   Principal Amount = Product Price - Downpayment');
          debugPrint('   This matches "Loan Amount (Principal)" in the green summary card');
        } else {
          debugPrint('⚠️ Failed to parse principal amount: $principalAmount');
        }
      } else {
        debugPrint('❌ ERROR: Principal Amount is null! Cannot set loan amount.');
      }
      
      // Fallback: Use totalAmount if principalAmount is not available
      if ((parsedLoanAmount == null || parsedLoanAmount <= 0) && totalAmount != null) {
        if (totalAmount is num) {
          parsedLoanAmount = totalAmount.toDouble();
        } else if (totalAmount is String) {
          parsedLoanAmount = double.tryParse(totalAmount);
        } else {
          parsedLoanAmount = double.tryParse(totalAmount.toString());
        }
        
        if (parsedLoanAmount != null && parsedLoanAmount > 0) {
          // Round loan amount to nearest integer (no decimals)
          final roundedAmount = parsedLoanAmount.round();
          _loanAmountController.text = roundedAmount.toString();
          debugPrint('⚠️ Loan Amount set from Total Amount (fallback): ₹$roundedAmount (rounded from $parsedLoanAmount)');
        }
      }
      
      // Final fallback to productPrice if still not set
      if ((parsedLoanAmount == null || parsedLoanAmount <= 0) && productPrice != null) {
        if (productPrice is num) {
          parsedLoanAmount = productPrice.toDouble();
        } else if (productPrice is String) {
          parsedLoanAmount = double.tryParse(productPrice);
        } else {
          parsedLoanAmount = double.tryParse(productPrice.toString());
        }
        
        if (parsedLoanAmount != null && parsedLoanAmount > 0) {
          // Round loan amount to nearest integer (no decimals)
          final roundedAmount = parsedLoanAmount.round();
          _loanAmountController.text = roundedAmount.toString();
          debugPrint('⚠️ Loan Amount set from Product Price (final fallback): ₹$roundedAmount (rounded from $parsedLoanAmount)');
        }
      }
      
      // Check if loan type should be locked (from Silver/Gold Credits cards)
      // Lock it if loanType is 'Silver' or 'Gold' and not from a product purchase
      final shouldLockLoanType = !isProductPurchase && (loanType == 'Silver' || loanType == 'Gold');
      
      // Use interest rate from arguments (EMI plan) if available, otherwise use loan type default
      double interestRateToUse;
      if (interestRateFromArgs != null) {
        if (interestRateFromArgs is num) {
          interestRateToUse = interestRateFromArgs.toDouble();
        } else if (interestRateFromArgs is String) {
          interestRateToUse = double.tryParse(interestRateFromArgs) ?? (_loanTypes[loanType]?['interestRate'] ?? 14.0);
        } else {
          interestRateToUse = double.tryParse(interestRateFromArgs.toString()) ?? (_loanTypes[loanType]?['interestRate'] ?? 14.0);
        }
        debugPrint('✅ Using interest rate from EMI plan: $interestRateToUse%');
      } else {
        interestRateToUse = _loanTypes[loanType]?['interestRate'] ?? 14.0;
        debugPrint('⚠️ No interest rate from EMI plan, using loan type default: $interestRateToUse%');
      }
      
      setState(() {
        _selectedLoanType = loanType;
        _interestRate = interestRateToUse;
        _isLoanTypeLocked = shouldLockLoanType;
        
        // Pre-fill tenure if provided (from product purchase)
        if (tenure != null) {
          _tenureController.text = tenure.toString();
          _selectedTenure = tenure.toString();
        }
        
        // Pre-fill downpayment percentage and amount if provided (from product purchase)
        // Only set downpayment if it should be shown (product purchases or cart checkouts)
        if (_shouldShowDownpayment() && downpaymentPercentage != null) {
          final dpPercentage = downpaymentPercentage is int 
              ? downpaymentPercentage 
              : int.tryParse(downpaymentPercentage.toString());
          if (dpPercentage != null && [10, 20, 30, 40, 50].contains(dpPercentage)) {
            _selectedDownpayment = dpPercentage;
            debugPrint('✅ Downpayment percentage set: $dpPercentage%');
          } else {
            debugPrint('⚠️ Invalid downpayment percentage: $downpaymentPercentage');
          }
        } else if (!_shouldShowDownpayment()) {
          // For General, Gold, Silver loans, set downpayment to 0
          _selectedDownpayment = 0;
          debugPrint('✅ Downpayment set to 0 for ${_selectedLoanType} loan (not a product purchase)');
        }
        
        // Store the actual downpayment amount from EMI plan (not calculated)
        if (downpaymentAmount != null) {
          if (downpaymentAmount is num) {
            _downpaymentAmountFromEMI = downpaymentAmount.toDouble();
          } else if (downpaymentAmount is String) {
            _downpaymentAmountFromEMI = double.tryParse(downpaymentAmount);
          } else {
            _downpaymentAmountFromEMI = double.tryParse(downpaymentAmount.toString());
          }
          
          if (_downpaymentAmountFromEMI != null && _downpaymentAmountFromEMI! > 0) {
            debugPrint('✅ Downpayment amount from EMI plan: ₹${_downpaymentAmountFromEMI!.toStringAsFixed(2)}');
            debugPrint('   This amount will be used directly (not calculated from loan amount)');
          } else {
            debugPrint('⚠️ Failed to parse downpayment amount: $downpaymentAmount');
          }
        }
        
        // Store the principal amount from EMI plan (Product Price - Downpayment)
        // Round to integer (no decimals)
        if (principalAmount != null) {
          double? parsedPrincipal;
          if (principalAmount is num) {
            parsedPrincipal = principalAmount.toDouble();
          } else if (principalAmount is String) {
            parsedPrincipal = double.tryParse(principalAmount);
          } else {
            parsedPrincipal = double.tryParse(principalAmount.toString());
          }
          
          if (parsedPrincipal != null && parsedPrincipal > 0) {
            _principalAmountFromEMI = parsedPrincipal.round().toDouble();
            debugPrint('✅ Principal amount from EMI plan: ₹${_principalAmountFromEMI!.toStringAsFixed(0)} (rounded from $parsedPrincipal)');
            debugPrint('   This will be shown as "Loan Amount (Principal)" in green card');
          } else {
            debugPrint('⚠️ Failed to parse principal amount: $principalAmount');
          }
        }
        
        // Store the calculated EMI from EMI plan (using total amount as principal)
        if (calculatedEMIFromArgs != null) {
          double? parsedEMI;
          if (calculatedEMIFromArgs is num) {
            parsedEMI = calculatedEMIFromArgs.toDouble();
          } else if (calculatedEMIFromArgs is String) {
            parsedEMI = double.tryParse(calculatedEMIFromArgs);
          } else {
            parsedEMI = double.tryParse(calculatedEMIFromArgs.toString());
          }
          
          if (parsedEMI != null && parsedEMI > 0) {
            _calculatedEMI = parsedEMI;
            _emiFromEMIPlan = true; // Mark that EMI came from EMI plan
            debugPrint('✅ EMI from EMI plan: ₹${_calculatedEMI.toStringAsFixed(2)}');
            debugPrint('   This EMI will be displayed in Selected Tenure section');
          } else {
            debugPrint('⚠️ Failed to parse calculated EMI: $calculatedEMIFromArgs');
          }
        }
      });
      
      // Verify loan amount was set correctly and force update if needed
      if (parsedLoanAmount != null && parsedLoanAmount > 0) {
        // Always round to integer (no decimals)
        final roundedAmount = parsedLoanAmount.round();
        final expectedText = roundedAmount.toString();
        
        // Force update if the controller doesn't have the correct value
        if (_loanAmountController.text != expectedText) {
          _loanAmountController.text = expectedText;
          debugPrint('⚠️ Loan amount was incorrect, forced update to: ₹$expectedText (rounded from $parsedLoanAmount)');
        }
        
        debugPrint('✅ Final verification - Loan Amount Controller: ${_loanAmountController.text}');
      }
      
      // Calculate EMI immediately (no delay) - this ensures EMI shows up right away
      if (mounted) {
        setState(() {
          // Force UI update to show EMI immediately
        });
        _calculateEMI();
      }
    } else {
      // If no arguments, calculate EMI for default values
      if (mounted) {
        _calculateEMI();
      }
    }
    
    // Load saved details and merchant details in parallel (non-blocking)
    // This doesn't block the UI from showing EMI and loan details
    final futures = <Future>[_loadSavedApplicationDetails()];
    final merchantId = widget.arguments?['merchantId'];
    if (merchantId != null) {
      final merchantIdStr = merchantId.toString().trim();
      if (merchantIdStr.isNotEmpty) {
        futures.add(_loadMerchantDetails(merchantIdStr).catchError((e) {
          debugPrint('⚠️ Error loading merchant details: $e');
        }));
      }
    }
    Future.wait(futures).catchError((e) {
      debugPrint('⚠️ Error loading background data: $e');
    });
  }

  Future<void> _loadSavedApplicationDetails() async {
    try {
      final appState = Provider.of<AppState>(context, listen: false);
      final userId = appState.currentUser?.id;
      
      if (userId == null) {
        debugPrint('⚠️ No user ID found - cannot load saved application details');
        return;
      }

      debugPrint('📋 Loading saved application details for user: $userId');
      
      // First, try to load from user profile (basic info)
      try {
        final userProfile = await _supabaseService.getUserById(userId);
        if (userProfile != null) {
          debugPrint('📋 Found user profile - loading basic info');
          
          // Pre-fill basic info from user profile
          if (userProfile['full_name'] != null && _applicantNameController.text.isEmpty) {
            _applicantNameController.text = userProfile['full_name'].toString();
          }
          if (userProfile['email'] != null && _applicantEmailController.text.isEmpty) {
            _applicantEmailController.text = userProfile['email'].toString();
          }
          if (userProfile['phone'] != null && _applicantPhoneController.text.isEmpty) {
            _applicantPhoneController.text = userProfile['phone'].toString();
          }
          if (userProfile['address'] != null && _applicantAddressController.text.isEmpty) {
            _applicantAddressController.text = userProfile['address'].toString();
          }
          
          // Pre-fill occupation from user profile if available
          if (userProfile['occupation'] != null && _selectedOccupation == null) {
            final occupationValue = userProfile['occupation'].toString();
            _setOccupationValue(occupationValue);
          }
        }
      } catch (e) {
        debugPrint('⚠️ Error loading user profile: $e');
      }
      
      // Then, try to load from most recent loan application (more detailed info)
      try {
        final recentApplications = await _supabaseService.getUserLoanApplicationsById(userId);
        
        if (recentApplications.isNotEmpty) {
          // Use the most recent application (first in the list since it's sorted by created_at DESC)
          final lastApplication = recentApplications.first;
          debugPrint('✅ Found previous application - pre-filling form with saved details');
          
          // Pre-fill personal details (only if not already filled from user profile)
          if (_applicantNameController.text.isEmpty) {
            if (lastApplication['first_name'] != null || lastApplication['last_name'] != null) {
              final firstName = lastApplication['first_name'] ?? '';
              final lastName = lastApplication['last_name'] ?? '';
              _applicantNameController.text = '$firstName $lastName'.trim();
            } else if (lastApplication['applicant_name'] != null) {
              _applicantNameController.text = lastApplication['applicant_name'].toString();
            }
          }
          
          if (_applicantEmailController.text.isEmpty) {
            if (lastApplication['email_id'] != null) {
              _applicantEmailController.text = lastApplication['email_id'].toString();
            } else if (lastApplication['applicant_email'] != null) {
              _applicantEmailController.text = lastApplication['applicant_email'].toString();
            } else if (lastApplication['email'] != null) {
              _applicantEmailController.text = lastApplication['email'].toString();
            }
          }
          
          if (_applicantPhoneController.text.isEmpty) {
            if (lastApplication['phone_number'] != null) {
              _applicantPhoneController.text = lastApplication['phone_number'].toString();
            } else if (lastApplication['applicant_phone'] != null) {
              _applicantPhoneController.text = lastApplication['applicant_phone'].toString();
            } else if (lastApplication['phone'] != null) {
              _applicantPhoneController.text = lastApplication['phone'].toString();
            }
          }
          
          if (lastApplication['alternative_phone'] != null) {
            _alternativePhoneController.text = lastApplication['alternative_phone'].toString();
          }
          
          if (lastApplication['date_of_birth'] != null && _dateOfBirthController.text.isEmpty) {
            try {
              final dobStr = lastApplication['date_of_birth'].toString();
              if (dobStr.isNotEmpty) {
                _selectedDateOfBirth = DateTime.parse(dobStr);
                _dateOfBirthController.text = DateFormat('dd/MM/yyyy').format(_selectedDateOfBirth!);
              }
            } catch (e) {
              debugPrint('⚠️ Error parsing date of birth: $e');
            }
          }
          
          if (_applicantAddressController.text.isEmpty) {
            if (lastApplication['address'] != null) {
              _applicantAddressController.text = lastApplication['address'].toString();
            } else if (lastApplication['applicant_address'] != null) {
              _applicantAddressController.text = lastApplication['applicant_address'].toString();
            }
          }
          
          if (lastApplication['pincode'] != null) {
            _pincodeController.text = lastApplication['pincode'].toString();
          }
          
          // Pre-fill financial details
          if (lastApplication['monthly_income'] != null) {
            _monthlyIncomeController.text = lastApplication['monthly_income'].toString();
          }
          
          if (lastApplication['occupation'] != null) {
            final occupationValue = lastApplication['occupation'].toString();
            _setOccupationValue(occupationValue);
          }
          
          // Pre-fill identity documents
          if (lastApplication['pan_number'] != null) {
            _panNumberController.text = lastApplication['pan_number'].toString();
          } else if (lastApplication['pan'] != null) {
            _panNumberController.text = lastApplication['pan'].toString();
          }
          
          if (lastApplication['aadhaar_number'] != null) {
            _aadhaarNumberController.text = lastApplication['aadhaar_number'].toString();
          } else if (lastApplication['aadhaar'] != null) {
            _aadhaarNumberController.text = lastApplication['aadhaar'].toString();
          }
          
          // Pre-fill bank details - only if not already manually selected by user
          if (!_bankNameManuallySelected && (_selectedBankName == null || _bankNameController.text.isEmpty)) {
            if (lastApplication['bank_name'] != null) {
              final bankName = lastApplication['bank_name'].toString().trim();
              // Try to find matching bank name (case-insensitive, handle variations)
              String? matchedBank = _findMatchingBankName(bankName);
              if (matchedBank != null) {
                _selectedBankName = matchedBank;
                _bankNameController.text = matchedBank;
                _bankNameOtherManuallySelected = false; // Not manually selected
                debugPrint('📋 Loaded bank name from saved application: $bankName -> matched to: $matchedBank');
              } else {
                // If not in list, don't set to "Other" - just keep the text in controller
                // Only show "Other" if user explicitly selects it
                _selectedBankName = null;
                _bankNameController.text = bankName;
                _bankNameOtherManuallySelected = false; // Not manually selected
                debugPrint('📋 Loaded custom bank name from saved application (not in list): $bankName');
              }
            } else if (lastApplication['bank'] != null) {
              final bankName = lastApplication['bank'].toString().trim();
              // Try to find matching bank name (case-insensitive, handle variations)
              String? matchedBank = _findMatchingBankName(bankName);
              if (matchedBank != null) {
                _selectedBankName = matchedBank;
                _bankNameController.text = matchedBank;
                _bankNameOtherManuallySelected = false; // Not manually selected
                debugPrint('📋 Loaded bank name from saved application (bank field): $bankName -> matched to: $matchedBank');
              } else {
                // If not in list, don't set to "Other" - just keep the text in controller
                _selectedBankName = null;
                _bankNameController.text = bankName;
                _bankNameOtherManuallySelected = false; // Not manually selected
                debugPrint('📋 Loaded custom bank name from saved application (bank field, not in list): $bankName');
              }
            }
          } else if (_bankNameManuallySelected && _selectedBankName != null && _bankNameController.text.isNotEmpty) {
            // User has already manually selected a bank - ensure consistency
            // If selected bank doesn't match controller text, update controller
            final selectedBank = _selectedBankName!; // Non-null assertion since we checked above
            if (selectedBank != 'Other' && _bankNameController.text != selectedBank) {
              _bankNameController.text = selectedBank;
              debugPrint('🔄 Synced bank name controller with selected value: $selectedBank');
            }
            debugPrint('✅ Preserving manually selected bank name: $_selectedBankName');
          }
          
          if (lastApplication['account_number'] != null) {
            _accountNumberController.text = lastApplication['account_number'].toString();
          } else if (lastApplication['account_no'] != null) {
            _accountNumberController.text = lastApplication['account_no'].toString();
          }
          
          if (lastApplication['ifsc_code'] != null) {
            _ifscCodeController.text = lastApplication['ifsc_code'].toString();
          } else if (lastApplication['ifsc'] != null) {
            _ifscCodeController.text = lastApplication['ifsc'].toString();
          }
          
          debugPrint('✅ Form pre-filled with saved application details');
        } else {
          debugPrint('ℹ️ No previous applications found - using basic user profile info only');
        }
      } catch (e) {
        debugPrint('⚠️ Error loading loan applications: $e');
      }
      
      // Ensure UI updates after loading all data
      if (mounted) {
        setState(() {
          // Trigger UI rebuild to show loaded values
        });
        debugPrint('🔄 UI updated after loading saved details');
        if (_selectedOccupation != null) {
          debugPrint('   Occupation is set to: $_selectedOccupation');
        } else {
          debugPrint('   Occupation is not set');
        }
      }
    } catch (e) {
      debugPrint('⚠️ Error loading saved application details: $e');
      // Continue without pre-filling - don't block the form
    }
  }

  Future<void> _loadMerchantDetails(String merchantId) async {
    try {
      debugPrint('📦 Loading merchant details from merchant_profiles for merchantId: $merchantId');
      debugPrint('   merchantId type: ${merchantId.runtimeType}');
      debugPrint('   merchantId value: "$merchantId"');
      
      final merchantDetails = await _supabaseService.getMerchantDetails(merchantId);

      // Fetch dynamic interest rate (Merchant Override or NBFC)
      try {
        final dynamicRate = await _supabaseService.getNbfcInterestRate(merchantId);
        if (dynamicRate != null) {
          debugPrint('✅ Applying dynamic interest rate: $dynamicRate%');
          if (mounted) {
            setState(() {
              _interestRate = dynamicRate;
              // Force recalculation if rate changed, ignoring previous plan lock
              if (_emiFromEMIPlan) {
                 debugPrint('🔄 Recalculating EMI due to dynamic interest rate update (overriding EMI plan)');
                 _emiFromEMIPlan = false; 
              }
              // Recalculate EMI with new rate
              _calculateEMI();
            });
          }
        }
      } catch (e) {
        debugPrint('⚠️ Error applying dynamic interest rate: $e');
      }
      
      debugPrint('📦 getMerchantDetails returned: ${merchantDetails != null ? "NOT NULL" : "NULL"}');
      if (merchantDetails != null) {
        debugPrint('   merchantDetails keys: ${merchantDetails.keys.toList()}');
        debugPrint('   owner_name: ${merchantDetails['owner_name']}');
        debugPrint('   business_name: ${merchantDetails['business_name']}');
      }
      
      if (merchantDetails != null) {
        final ownerName = merchantDetails['owner_name']?.toString() ?? '';
        final businessName = merchantDetails['business_name']?.toString() ?? '';
        
        debugPrint('📝 Setting state with:');
        debugPrint('   Owner Name: "$ownerName" (length: ${ownerName.length})');
        debugPrint('   Business Name: "$businessName" (length: ${businessName.length})');
        
        if (mounted) {
          setState(() {
            // Fetch owner_name and business_name from merchant_profiles table
            _ownerName = ownerName;
            _merchantBusinessName = businessName;
            // Pre-fill referral code if available, but allow user to edit it
            final referralCode = merchantDetails['referral_code']?.toString() ?? 
                                 merchantDetails['referralCode']?.toString();
            if (referralCode != null && referralCode.isNotEmpty && _referralCodeController.text.isEmpty) {
              _referralCodeController.text = referralCode;
            }
          });
          
          debugPrint('✅ State updated successfully');
          debugPrint('   _ownerName after setState: "$_ownerName"');
          debugPrint('   _merchantBusinessName after setState: "$_merchantBusinessName"');
        } else {
          debugPrint('⚠️ Widget not mounted, cannot update state');
        }
      } else {
        debugPrint('⚠️ No merchant details found for merchantId: $merchantId');
        if (mounted) {
          setState(() {
            _ownerName = 'Not available';
            _merchantBusinessName = 'Not available';
          });
        }
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Error loading merchant details: $e');
      debugPrint('   Stack trace: $stackTrace');
      if (mounted) {
        setState(() {
          _ownerName = 'Error loading';
          _merchantBusinessName = 'Error loading';
        });
      }
    }
  }

  Future<bool> _handleBackButton() async {
    // Check if this is a product purchase or cart checkout - if so, return to show EMI plan
    final isProductPurchase = widget.arguments?['isProductPurchase'] == true;
    final isCartCheckout = widget.arguments?['isCartCheckout'] == true;
    
    if (isProductPurchase || isCartCheckout) {
      // Pop with a result to indicate we should show EMI plan modal
      Navigator.pop(context, {'showEMIPlan': true});
      return false; // Prevent default back behavior
    } else {
      // Normal back navigation
      Navigator.pop(context);
      return false; // Prevent default back behavior
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) async {
        if (!didPop) {
          await _handleBackButton();
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF121212),
        appBar: AppBar(
          backgroundColor: const Color(0xFFD4AF37),
          elevation: 0,
          title: Text(
            'Loan Application',
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: const Color(0xFFFFFFFF),
            ),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: const Color(0xFFFFFFFF)),
            onPressed: _handleBackButton,
          ),
        ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildLoanTypeCard(),
              const SizedBox(height: 20),
              _buildPersonalDetailsCard(),
              const SizedBox(height: 20),
              // Show merchant details only if merchantId is provided
              if (widget.arguments?['merchantId'] != null) ...[
                _buildMerchantDetailsCard(),
                const SizedBox(height: 20),
              ],
              _buildLoanDetailsCard(),
              const SizedBox(height: 20),
              _buildBankDetailsCard(),
              const SizedBox(height: 20),
              _buildDocumentUploadCard(),
              const SizedBox(height: 30),
              _buildSubmitButton(),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildLoanTypeCard() {
    final isPreFilled = widget.arguments?['preFilled'] == true;
    final selectedTenure = widget.arguments?['tenure'];
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF2F2F2F),
          width: 1,
        ),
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
          // Show tenure if pre-filled, otherwise show loan type
          if (isPreFilled && selectedTenure != null) ...[
            Text(
              'Selected Tenure',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFFFFFFF),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1F1F1F),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange.shade300, width: 2),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.schedule,
                    color: Colors.orange.shade300,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$selectedTenure Months',
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFFFFFFF),
                          ),
                        ),
                        Builder(
                          builder: (context) {
                            // Calculate EMI immediately - prefer stored value, otherwise calculate on the fly
                            double emiToShow = _calculatedEMI;
                            if (emiToShow <= 0) {
                              final loanAmount = double.tryParse(_loanAmountController.text) ?? 0;
                              if (loanAmount > 0) {
                                final principal = _principalAmountFromEMI ?? loanAmount;
                                emiToShow = _calculateEMIWithParams(principal, selectedTenure, _interestRate);
                              }
                            }
                            return Text(
                              'EMI: ₹${_formatNumber(emiToShow)}',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                color: const Color(0xFFBDBDBD),
                              ).copyWith(
                                fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.check_circle,
                    color: Colors.green.shade300,
                    size: 24,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.info_outline, color: Color(0xFFFFFFFF).withOpacity(0.7), size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Pre-selected tenure from product purchase',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Color(0xFFFFFFFF).withOpacity(0.7),
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            Text(
              'Loan Type',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFFFFFFF),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _selectedLoanType,
              decoration: InputDecoration(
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
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              // If loan type is locked (from Silver/Gold Credits or Be Finance Ready), only show that option
              // If from Be Finance Ready, show only General
              // Otherwise, show all options except Diamond and Platinum (if they exist)
              items: _isLoanTypeLocked
                  ? [
                      DropdownMenuItem<String>(
                        value: _selectedLoanType,
                        child: Text(
                          _selectedLoanType,
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            color: const Color(0xFFFFFFFF),
                          ),
                        ),
                      ),
                    ]
                  : _isFromBeFinanceReady
                      ? [
                          DropdownMenuItem<String>(
                            value: 'General',
                            child: Text(
                              'General',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                color: const Color(0xFFFFFFFF),
                              ),
                            ),
                          ),
                        ]
                      : _loanTypes.keys
                          .where((String type) => type != 'Diamond' && type != 'Platinum')
                          .map((String type) {
                            return DropdownMenuItem<String>(
                              value: type,
                              child: Text(
                                type,
                                style: GoogleFonts.inter(
                                  fontSize: 16,
                                  color: const Color(0xFFFFFFFF),
                                ),
                              ),
                            );
                          }).toList(),
              dropdownColor: const Color(0xFF1F1F1F),
              style: const TextStyle(color: Color(0xFFFFFFFF)),
              icon: const Icon(
                Icons.arrow_drop_down,
                color: Color(0xFFBDBDBD),
              ),
              onChanged: (_isLoanTypeLocked || _isFromBeFinanceReady)
                  ? null // Disable dropdown when locked or from Be Finance Ready
                  : (String? newValue) {
                      if (newValue != null) {
                        setState(() {
                          _selectedLoanType = newValue;
                          _interestRate = _loanTypes[newValue]?['interestRate'] ?? 14.0;
                          _calculateEMI();
                        });
                        // Re-validate loan amount when loan type changes
                        _formKey.currentState?.validate();
                      }
                    },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.info_outline, color: Color(0xFFFFFFFF).withOpacity(0.7), size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Interest Rate: ${_interestRate}% | Max Amount: ₹${NumberFormat('#,##,###').format(_loanTypes[_selectedLoanType]?['maxAmount'] ?? 2000000)}',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Color(0xFFFFFFFF).withOpacity(0.7),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPersonalDetailsCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF2F2F2F),
          width: 1,
        ),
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
            'Personal Details',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: const Color(0xFFFFFFFF),
            ),
          ),
          const SizedBox(height: 16),
          _buildTextField('Full Name', _applicantNameController, Icons.person),
          const SizedBox(height: 12),
          _buildTextField('Email', _applicantEmailController, Icons.email),
          const SizedBox(height: 12),
          _buildTextField('Phone Number', _applicantPhoneController, Icons.phone),
          const SizedBox(height: 12),
          _buildDateOfBirthField(),
          const SizedBox(height: 12),
          _buildTextField('Alternative Phone Number', _alternativePhoneController, Icons.phone_android, required: false),
          const SizedBox(height: 12),
          _buildTextField('Address', _applicantAddressController, Icons.location_on),
          const SizedBox(height: 12),
          _buildTextField('Pincode', _pincodeController, Icons.pin_drop),
          const SizedBox(height: 12),
          _buildPassportPhotoField(),
          const SizedBox(height: 12),
          _buildPANField(),
          const SizedBox(height: 12),
          _buildAadhaarField(),
          const SizedBox(height: 12),
          _buildOccupationField(),
          const SizedBox(height: 12),
          _buildTextField('Monthly Income', _monthlyIncomeController, Icons.attach_money),
        ],
      ),
    );
  }

  // Check if downpayment should be shown
  // Hide downpayment for: General, Gold, Silver loans (from Apply Now or Credit Cards)
  // Show downpayment for: Product purchases and cart checkouts
  bool _shouldShowDownpayment() {
    final isProductPurchase = widget.arguments?['isProductPurchase'] == true;
    final isCartCheckout = widget.arguments?['isCartCheckout'] == true;
    final loanType = widget.arguments?['loanType'] as String? ?? _selectedLoanType;
    
    // Show downpayment only for product purchases and cart checkouts
    // Hide for General, Gold, Silver loans from Apply Now or Credit Cards
    return isProductPurchase || isCartCheckout;
  }

  Widget _buildLoanDetailsCard() {
    final showDownpayment = _shouldShowDownpayment();
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF2F2F2F),
          width: 1,
        ),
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
            'Loan Details',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: const Color(0xFFFFFFFF),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _loanAmountController,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
            ],
            onChanged: (value) {
              // Round loan amount to integer when user types
              if (value.isNotEmpty) {
                final parsedValue = int.tryParse(value);
                if (parsedValue != null) {
                  // Value is already an integer, just calculate EMI
                  _calculateEMI();
                }
              } else {
                _calculateEMI();
              }
            },
            decoration: InputDecoration(
              labelText: 'Loan Amount *',
              labelStyle: const TextStyle(color: Color(0xFFBDBDBD)),
              prefixIcon: const Icon(Icons.money, color: Color(0xFFBDBDBD)),
              fillColor: const Color(0xFF2F2F2F),
              filled: true,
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
            ),
            style: const TextStyle(color: Color(0xFFFFFFFF)),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Please enter loan amount';
              }
              final amount = int.tryParse(value);
              if (amount == null || amount <= 0) {
                return 'Please enter a valid loan amount';
              }
              
              // Validate loan amount limits based on loan type
              if (_selectedLoanType == 'Gold' && amount > 500000) {
                return 'Gold loan amount cannot exceed ₹5,00,000';
              }
              
              if (_selectedLoanType == 'Silver' && amount > 1000000) {
                return 'Silver loan amount cannot exceed ₹10,00,000';
              }
              
              return null;
            },
          ),
          const SizedBox(height: 12),
          // Display selected downpayment (read-only) if available
          if (showDownpayment && _selectedDownpayment != null && _selectedDownpayment! > 0) ...[
            Builder(
              builder: (context) {
                final loanAmount = double.tryParse(_loanAmountController.text) ?? 0;
                // Use downpayment amount from EMI plan if available (exact amount from product purchase)
                // Otherwise, calculate from loan amount and percentage
                final downpaymentAmount = _downpaymentAmountFromEMI ?? 
                    (loanAmount > 0 ? (loanAmount * _selectedDownpayment! / 100) : 0.0);
                
                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.green.withOpacity(0.5)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Downpayment',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: Colors.green.shade300,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${_selectedDownpayment}% - ₹${NumberFormat('#,##,###').format(downpaymentAmount.round())}',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.green.shade300,
                              ).copyWith(
                                fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
          ],
          // Interest Rate field (fetched automatically from selected EMI plan)
          Builder(
            builder: (context) {
              return TextFormField(
                readOnly: true,
                controller: TextEditingController(text: '${_interestRate.toStringAsFixed(1)}% p.a.'),
                decoration: InputDecoration(
                  labelText: 'Interest Rate',
                  labelStyle: const TextStyle(color: Color(0xFFBDBDBD)),
                  prefixIcon: const Icon(Icons.percent, color: Color(0xFFBDBDBD)),
                  fillColor: const Color(0xFF2F2F2F),
                  filled: true,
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
                ),
                style: const TextStyle(color: Color(0xFFFFFFFF)),
              );
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _selectedTenure,
            decoration: InputDecoration(
              labelText: 'Tenure (Months)',
              labelStyle: const TextStyle(color: Color(0xFFBDBDBD)),
              prefixIcon: const Icon(Icons.calendar_today, color: Color(0xFFBDBDBD)),
              fillColor: const Color(0xFF2F2F2F),
              filled: true,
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
            ),
            dropdownColor: const Color(0xFF1F1F1F),
            style: const TextStyle(color: Color(0xFFFFFFFF)),
            icon: const Icon(
              Icons.arrow_drop_down,
              color: Color(0xFFBDBDBD),
            ),
            borderRadius: BorderRadius.circular(12),
            elevation: 8,
            menuMaxHeight: 300,
            items: ['6', '12', '18', '24', '30', '36'].map((String tenure) {
              return DropdownMenuItem<String>(
                value: tenure,
                child: Text('$tenure months', style: const TextStyle(color: Color(0xFFFFFFFF))),
              );
            }).toList(),
            onChanged: (String? newValue) {
              if (newValue != null) {
                setState(() {
                  _selectedTenure = newValue;
                  _calculateEMI();
                });
              }
            },
          ),
          const SizedBox(height: 16),
          if (_calculatedEMI > 0) _buildEMICard(),
        ],
      ),
    );
  }

  Widget _buildEMICard() {
    // Round loan amount to integer for display and calculations
    final loanAmountRaw = double.tryParse(_loanAmountController.text) ?? 0;
    final loanAmount = loanAmountRaw.round();
    // Use downpayment amount from EMI plan if available, otherwise calculate from loan amount
    final downpaymentAmount = _downpaymentAmountFromEMI ?? 
        (_selectedDownpayment != null ? (loanAmount * _selectedDownpayment! / 100) : 0.0);
    
    // Use principal amount from EMI plan if available
    // Principal (P) = Product Price - Downpayment (from EMI plan)
    double principalAmount = _principalAmountFromEMI ?? loanAmount.toDouble();
    
    // If EMI came from EMI plan, use it directly
    // Otherwise, calculate EMI using the formula: E = P ⋅ r ⋅ ( (1 + r)^n / ((1 + r)^n - 1) )
    double monthlyEMI;
    if (_emiFromEMIPlan && _calculatedEMI > 0) {
      // Use EMI from EMI plan (already calculated using Principal)
      monthlyEMI = _calculatedEMI;
    } else {
      // Calculate EMI using Principal
      monthlyEMI = _calculateEMIWithParams(principalAmount, int.parse(_selectedTenure), _interestRate);
    }
    
    // Calculate Total EMI Amount = EMI × Tenure
    final totalEMIAmount = monthlyEMI * int.parse(_selectedTenure);
    
    // Calculate Interest Amount = Total EMI Amount - Principal
    final interestAmount = totalEMIAmount - principalAmount;
    
    // Total Amount = Principal + Interest
    final totalAmount = principalAmount + interestAmount;
    
    // Total Amount to be paid = Principal + Interest + Downpayment
    final totalAmountToPay = principalAmount + interestAmount + downpaymentAmount;
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.withOpacity(0.5)),
      ),
      child: Column(
        children: [
          // Downpayment row (if downpayment is selected and should be shown)
          if (_shouldShowDownpayment() && _selectedDownpayment != null && _selectedDownpayment! > 0) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Downpayment:',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: Colors.green.shade300,
                    ),
                  ),
                ),
                Text(
                  '₹${NumberFormat('#,##,###').format(downpaymentAmount.round())}',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.green.shade300,
                  ).copyWith(
                    fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          // Loan Amount (Principal) - show the principal amount from EMI plan
          Row(
            children: [
              Expanded(
                child: Text(
                  'Loan Amount (Principal)',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: Colors.green.shade300,
                  ),
                ),
              ),
              Text(
                '₹${NumberFormat('#,##,###').format(principalAmount.round())}',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.green.shade300,
                ).copyWith(
                  fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Monthly EMI
          Row(
            children: [
              Expanded(
                child: Text(
                  'Monthly EMI',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: Colors.green.shade300,
                  ),
                ),
              ),
              Text(
                '₹${NumberFormat('#,##,###').format(monthlyEMI.round())}',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.green.shade300,
                ).copyWith(
                  fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Total Interest
          Row(
            children: [
              Expanded(
                child: Text(
                  'Total Interest',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: Colors.green.shade300,
                  ),
                ),
              ),
              Text(
                '₹${NumberFormat('#,##,###').format(interestAmount.round())}',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.green.shade300,
                ).copyWith(
                  fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(color: Colors.green.shade300),
          const SizedBox(height: 8),
          // Total Amount = Principal + Interest (matching EMI plan dialog)
          Row(
            children: [
              Expanded(
                child: Text(
                  'Total Amount',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.green.shade300,
                  ),
                ),
              ),
              Text(
                '₹${NumberFormat('#,##,###').format(totalAmount.round())}',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.green.shade300,
                ).copyWith(
                  fontFamilyFallback: const ['Noto Sans', 'Roboto', 'Arial'],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMerchantDetailsCard() {
    // Debug: Check current state
    final merchantId = widget.arguments?['merchantId'];
    debugPrint('🔍 _buildMerchantDetailsCard called:');
    debugPrint('   merchantId from arguments: $merchantId');
    debugPrint('   _ownerName: "$_ownerName"');
    debugPrint('   _merchantBusinessName: "$_merchantBusinessName"');
    
    // Prevent infinite reload loop - only reload once if data is missing and we haven't tried yet
    if ((_ownerName == null || _ownerName!.isEmpty || _ownerName == 'Loading...') && 
        merchantId != null && merchantId.toString().trim().isNotEmpty &&
        !_isLoadingMerchantDetails && !_hasAttemptedLoadMerchantDetails) {
      debugPrint('⚠️ Merchant details missing, triggering one-time load...');
      _isLoadingMerchantDetails = true;
      _hasAttemptedLoadMerchantDetails = true; // Mark that we've attempted loading
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _loadMerchantDetails(merchantId.toString().trim()).then((_) {
            _isLoadingMerchantDetails = false; // Reset flag after loading
          });
        }
      });
    }
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF2F2F2F),
          width: 1,
        ),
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
            'Merchant Details',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: const Color(0xFFFFFFFF),
            ),
          ),
          if (merchantId == null)
            Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: Text(
                '⚠️ No merchantId provided',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: Colors.orange.shade300,
                ),
              ),
            ),
          const SizedBox(height: 16),
          // Owner Name (read-only, auto-fetched)
          _buildReadOnlyField(
            'Owner Name',
            _getDisplayValue(_ownerName),
            Icons.person,
          ),
          const SizedBox(height: 12),
          // Business Name (read-only, auto-fetched)
          _buildReadOnlyField(
            'Business Name',
            _getDisplayValue(_merchantBusinessName),
            Icons.business,
          ),
          const SizedBox(height: 12),
          // Referral Code (editable)
          _buildTextField('Referral Code', _referralCodeController, Icons.qr_code, required: false),
        ],
      ),
    );
  }

  String _getDisplayValue(String? value) {
    if (value == null || value.isEmpty) {
      return 'Not available';
    }
    return value;
  }

  Widget _buildReadOnlyField(String label, String value, IconData icon) {
    // Debug: Log what value is being displayed
    debugPrint('🔍 _buildReadOnlyField called for "$label" with value: "$value"');
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 20, color: const Color(0xFFBDBDBD)),
            const SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: const Color(0xFFBDBDBD),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFF2F2F2F),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF2F2F2F)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  value.isEmpty ? 'Not available' : value,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    color: value == 'Loading...' || value.isEmpty 
                        ? const Color(0xFFBDBDBD)
                        : const Color(0xFFFFFFFF),
                  ),
                ),
              ),
              if (value == 'Loading...')
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(const Color(0xFFD4AF37)),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBankDetailsCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF2F2F2F),
          width: 1,
        ),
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
            'Bank Details',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: const Color(0xFFFFFFFF),
            ),
          ),
          const SizedBox(height: 16),
          _buildAccountNumberField(),
          const SizedBox(height: 12),
          _buildIFSCField(),
          const SizedBox(height: 12),
          _buildBankNameField(),
        ],
      ),
    );
  }

  // Helper method to check which documents are missing
  List<String> _getMissingDocuments() {
    final missingDocs = <String>[];
    if (_aadhaarFile == null && (_aadhaarDocumentUrl == null || _aadhaarDocumentUrl!.isEmpty)) {
      missingDocs.add('Aadhaar Card');
    }
    if (_panFile == null && (_panDocumentUrl == null || _panDocumentUrl!.isEmpty)) {
      missingDocs.add('PAN Card');
    }
    if (_salarySlipFile == null && (_salarySlipDocumentUrl == null || _salarySlipDocumentUrl!.isEmpty)) {
      missingDocs.add('Salary Slip');
    }
    if (_bankStatementFile == null && (_bankStatementDocumentUrl == null || _bankStatementDocumentUrl!.isEmpty)) {
      missingDocs.add('Bank Statement');
    }
    if (_passportPhotoFile == null && (_passportPhotoUrl == null || _passportPhotoUrl!.isEmpty)) {
      missingDocs.add('Passport Photo');
    }
    return missingDocs;
  }

  Widget _buildDocumentUploadCard() {
    final missingDocs = _getMissingDocuments();
    final hasMissingDocs = missingDocs.isNotEmpty;
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF2F2F2F),
          width: 1,
        ),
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
            children: [
              Text(
                'Document Upload',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
              if (hasMissingDocs) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red.shade300, width: 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.error_outline, size: 16, color: Colors.red.shade300),
                      const SizedBox(width: 4),
                      Text(
                        '${missingDocs.length} missing',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.red.shade300,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          if (hasMissingDocs) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.shade300, width: 1),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Colors.red.shade300, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Missing documents: ${missingDocs.join(", ")}',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: Colors.red.shade300,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          _buildDocumentUpload(
            'Aadhaar Card', 
            _aadhaarFile, 
            _aadhaarDocumentUrl,
            () => _pickDocument('aadhaar'),
            () => _viewOrChangeDocument('Aadhaar Card', _aadhaarFile, _aadhaarDocumentUrl, 'aadhaar'),
            isMissing: _aadhaarFile == null && (_aadhaarDocumentUrl == null || _aadhaarDocumentUrl!.isEmpty),
          ),
          const SizedBox(height: 12),
          _buildDocumentUpload(
            'PAN Card', 
            _panFile, 
            _panDocumentUrl,
            () => _pickDocument('pan'),
            () => _viewOrChangeDocument('PAN Card', _panFile, _panDocumentUrl, 'pan'),
            isMissing: _panFile == null && (_panDocumentUrl == null || _panDocumentUrl!.isEmpty),
          ),
          const SizedBox(height: 12),
          _buildDocumentUpload(
            'Salary Slip', 
            _salarySlipFile, 
            _salarySlipDocumentUrl,
            () => _pickDocument('salary'),
            () => _viewOrChangeDocument('Salary Slip', _salarySlipFile, _salarySlipDocumentUrl, 'salary'),
            isMissing: _salarySlipFile == null && (_salarySlipDocumentUrl == null || _salarySlipDocumentUrl!.isEmpty),
          ),
          const SizedBox(height: 12),
          _buildDocumentUpload(
            'Bank Statement', 
            _bankStatementFile, 
            _bankStatementDocumentUrl,
            () => _pickDocument('bank'),
            () => _viewOrChangeDocument('Bank Statement', _bankStatementFile, _bankStatementDocumentUrl, 'bank'),
            isMissing: _bankStatementFile == null && (_bankStatementDocumentUrl == null || _bankStatementDocumentUrl!.isEmpty),
          ),
        ],
      ),
    );
  }

  Widget _buildDocumentUpload(
    String title, 
    File? file, 
    String? documentUrl,
    VoidCallback onUploadTap,
    VoidCallback onViewOrChangeTap, {
    bool isMissing = false,
  }) {
    final isUploaded = file != null || (documentUrl != null && documentUrl.isNotEmpty);
    
    return InkWell(
      onTap: isUploaded ? onViewOrChangeTap : onUploadTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isUploaded 
              ? Colors.green.withOpacity(0.2)
              : isMissing 
                  ? Colors.red.withOpacity(0.2)
                  : const Color(0xFF2F2F2F),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isUploaded 
                ? Colors.green.shade300 
                : isMissing 
                    ? Colors.red.shade300 
                    : const Color(0xFF2F2F2F),
            width: isUploaded || isMissing ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isUploaded 
                  ? Icons.description 
                  : isMissing 
                      ? Icons.error_outline 
                      : Icons.upload_file, 
              color: isUploaded 
                  ? Colors.green.shade300 
                  : isMissing 
                      ? Colors.red.shade300 
                      : const Color(0xFFBDBDBD),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: isUploaded 
                                ? Colors.green.shade300 
                                : isMissing 
                                    ? Colors.red.shade300 
                                    : const Color(0xFFFFFFFF),
                          ),
                        ),
                      ),
                      if (isMissing)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.red.withOpacity(0.3),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Required',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Colors.red.shade300,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (isUploaded && file != null)
                    Text(
                      'Tap to view or change',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: const Color(0xFFBDBDBD),
                      ),
                    )
                  else if (isUploaded)
                    Text(
                      'Tap to view or change',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: const Color(0xFFBDBDBD),
                      ),
                    )
                  else if (isMissing)
                    Text(
                      'Please upload this document',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: Colors.red.shade300,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                ],
              ),
            ),
            Icon(
              isUploaded 
                  ? Icons.visibility 
                  : isMissing 
                      ? Icons.arrow_forward_ios 
                      : Icons.arrow_forward_ios,
              color: isUploaded 
                  ? Colors.green.shade700 
                  : isMissing 
                      ? Colors.red.shade400 
                      : Colors.grey.shade400,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(String label, TextEditingController controller, IconData icon, {Function(String)? onChanged, bool required = true}) {
    return TextFormField(
      controller: controller,
      onChanged: onChanged,
      keyboardType: label.toLowerCase().contains('pincode') || label.toLowerCase().contains('phone') 
          ? TextInputType.phone 
          : label.toLowerCase().contains('email') 
              ? TextInputType.emailAddress 
              : label.toLowerCase().contains('income')
                  ? TextInputType.number
                  : TextInputType.text,
      style: const TextStyle(color: Color(0xFFFFFFFF)),
      decoration: InputDecoration(
        labelText: label + (required ? ' *' : ''),
        labelStyle: const TextStyle(color: Color(0xFFBDBDBD)),
        hintStyle: const TextStyle(color: Color(0xFFBDBDBD)),
        prefixIcon: label.toLowerCase().contains('income') 
            ? Container(
                alignment: Alignment.center,
                width: 48,
                child: Text(
                  '₹',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFBDBDBD),
                  ),
                  textAlign: TextAlign.center,
                ),
              )
            : Icon(icon, color: const Color(0xFFBDBDBD)),
        prefixIconConstraints: label.toLowerCase().contains('income')
            ? const BoxConstraints(minWidth: 48, minHeight: 48)
            : const BoxConstraints(minWidth: 48, minHeight: 48),
        fillColor: const Color(0xFF2F2F2F),
        filled: true,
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
      ),
      validator: required ? (value) {
        if (value == null || value.isEmpty) {
          return 'Please enter $label';
        }
        if (label.toLowerCase().contains('pincode') && value.length != 6) {
          return 'Pincode must be 6 digits';
        }
        if (label.toLowerCase().contains('phone') && !RegExp(r'^[0-9]{10}$').hasMatch(value.replaceAll(RegExp(r'[^0-9]'), ''))) {
          return 'Please enter a valid 10-digit phone number';
        }
        return null;
      } : null,
    );
  }

  Widget _buildPANField() {
    return TextFormField(
      controller: _panNumberController,
      textCapitalization: TextCapitalization.characters,
      style: const TextStyle(color: Color(0xFFFFFFFF)),
      decoration: InputDecoration(
        labelText: 'PAN Number *',
        labelStyle: const TextStyle(color: Color(0xFFBDBDBD)),
        hintText: 'Enter PAN number (e.g., ABCDE1234F)',
        hintStyle: const TextStyle(color: Color(0xFFBDBDBD)),
        prefixIcon: const Icon(Icons.credit_card, color: Color(0xFFBDBDBD)),
        fillColor: const Color(0xFF2F2F2F),
        filled: true,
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
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Please enter PAN number';
        }
        final pan = value.trim().toUpperCase();
        if (!RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]{1}$').hasMatch(pan)) {
          return 'Invalid PAN format. Must be like ABCDE1234F (5 letters, 4 digits, 1 letter)';
        }
        return null;
      },
    );
  }

  Widget _buildAadhaarField() {
    return TextFormField(
      controller: _aadhaarNumberController,
      keyboardType: TextInputType.number,
      style: const TextStyle(color: Color(0xFFFFFFFF)),
      decoration: InputDecoration(
        labelText: 'Aadhaar Number *',
        labelStyle: const TextStyle(color: Color(0xFFBDBDBD)),
        hintText: 'Enter 12-digit Aadhaar number',
        hintStyle: const TextStyle(color: Color(0xFFBDBDBD)),
        prefixIcon: const Icon(Icons.badge, color: Color(0xFFBDBDBD)),
        fillColor: const Color(0xFF2F2F2F),
        filled: true,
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
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Please enter Aadhaar number';
        }
        final aadhaar = value.trim();
        if (!RegExp(r'^[0-9]{12}$').hasMatch(aadhaar)) {
          return 'Aadhaar number must be exactly 12 digits';
        }
        return null;
      },
    );
  }

  Widget _buildAccountNumberField() {
    return TextFormField(
      controller: _accountNumberController,
      keyboardType: TextInputType.number,
      style: const TextStyle(color: Color(0xFFFFFFFF)),
      decoration: InputDecoration(
        labelText: 'Account Number *',
        labelStyle: const TextStyle(color: Color(0xFFBDBDBD)),
        hintText: 'Enter account number (9-18 digits)',
        hintStyle: const TextStyle(color: Color(0xFFBDBDBD)),
        prefixIcon: const Icon(Icons.account_balance, color: Color(0xFFBDBDBD)),
        fillColor: const Color(0xFF2F2F2F),
        filled: true,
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
      style: const TextStyle(color: Color(0xFFFFFFFF)),
      decoration: InputDecoration(
        labelText: 'IFSC Code *',
        labelStyle: const TextStyle(color: Color(0xFFBDBDBD)),
        hintText: 'Enter IFSC code (e.g., ABCD0123456)',
        hintStyle: const TextStyle(color: Color(0xFFBDBDBD)),
        prefixIcon: const Icon(Icons.code, color: Color(0xFFBDBDBD)),
        fillColor: const Color(0xFF2F2F2F),
        filled: true,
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
  
  // Helper method to set occupation value (handles dropdown options and "Others")
  void _setOccupationValue(String occupationValue) {
    if (occupationValue.isEmpty) {
      if (mounted) {
        setState(() {
          _selectedOccupation = null;
          _occupationController.clear();
          _otherOccupationController.clear();
        });
      }
      debugPrint('🔄 Cleared occupation');
      return;
    }
    
    // Check if the value matches one of the dropdown options
    final normalizedValue = occupationValue.trim();
    debugPrint('🔍 Setting occupation: "$normalizedValue"');
    debugPrint('   Available options: $_occupationOptions');
    debugPrint('   Matches option: ${_occupationOptions.contains(normalizedValue)}');
    
    if (_occupationOptions.contains(normalizedValue)) {
      // It's one of the standard options
      if (mounted) {
        setState(() {
          _selectedOccupation = normalizedValue;
          _occupationController.text = normalizedValue;
          _otherOccupationController.clear();
        });
      }
      debugPrint('✅ Set occupation to dropdown option: "$normalizedValue"');
      debugPrint('   _selectedOccupation is now: $_selectedOccupation');
    } else {
      // It's a custom value, use "Others"
      if (mounted) {
        setState(() {
          _selectedOccupation = 'Others';
          _occupationController.text = normalizedValue;
          _otherOccupationController.text = normalizedValue;
        });
      }
      debugPrint('✅ Set occupation to "Others" with custom value: "$normalizedValue"');
      debugPrint('   _selectedOccupation is now: $_selectedOccupation');
    }
  }

  Widget _buildOccupationField() {
    // Debug: Log current state
    debugPrint('🎨 Building occupation field - _selectedOccupation: $_selectedOccupation');
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey('occupation_$_selectedOccupation'), // Force rebuild when value changes
          value: _selectedOccupation,
          decoration: InputDecoration(
            labelText: 'Occupation *',
            labelStyle: const TextStyle(color: Color(0xFFBDBDBD)),
            hintText: _selectedOccupation == null ? 'Select Occupation' : null,
            hintStyle: const TextStyle(color: Color(0xFFBDBDBD)),
            prefixIcon: const Icon(Icons.work, color: Color(0xFFBDBDBD)),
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
            filled: true,
            fillColor: const Color(0xFF2F2F2F),
          ),
          dropdownColor: const Color(0xFF1F1F1F),
          style: const TextStyle(
            fontSize: 16,
            color: Color(0xFFFFFFFF),
            fontWeight: FontWeight.normal,
          ),
          icon: const Icon(
            Icons.arrow_drop_down,
            color: Color(0xFFBDBDBD),
          ),
          borderRadius: BorderRadius.circular(12),
          elevation: 8,
          menuMaxHeight: 300,
          selectedItemBuilder: (BuildContext context) {
            // This builder is used to display the selected item in the dropdown button
            return _occupationOptions.map((String occupation) {
              final isSelected = occupation == _selectedOccupation;
              return Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  occupation,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    color: const Color(0xFFFFFFFF),
                    fontWeight: FontWeight.normal,
                  ),
                ),
              );
            }).toList();
          },
          items: _occupationOptions.map((String occupation) {
            final isSelected = _selectedOccupation == occupation;
            return DropdownMenuItem<String>(
              value: occupation,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF2F2F2F) : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  occupation,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    color: const Color(0xFFFFFFFF),
                    fontWeight: FontWeight.normal,
                  ),
                ),
              ),
            );
          }).toList(),
          onChanged: (String? newValue) {
            if (newValue != null) {
              _setOccupationValue(newValue);
            } else {
              setState(() {
                _selectedOccupation = null;
                _occupationController.clear();
                _otherOccupationController.clear();
              });
            }
          },
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please select Occupation';
            }
            if (value == 'Others' && _otherOccupationController.text.isEmpty) {
              return 'Please specify your occupation';
            }
            return null;
          },
        ),
        if (_selectedOccupation == 'Others') ...[
          const SizedBox(height: 12),
          TextFormField(
            controller: _otherOccupationController,
            style: const TextStyle(color: Color(0xFFFFFFFF)),
            decoration: InputDecoration(
              labelText: 'Specify Occupation *',
              labelStyle: const TextStyle(color: Color(0xFFBDBDBD)),
              prefixIcon: const Icon(Icons.edit, color: Color(0xFFBDBDBD)),
              fillColor: const Color(0xFF2F2F2F),
              filled: true,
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
            ),
            onChanged: (value) {
              _occupationController.text = value;
            },
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Please specify your occupation';
              }
              return null;
            },
          ),
        ],
      ],
    );
  }

  // Helper method to find matching bank name (case-insensitive, handle variations)
  String? _findMatchingBankName(String bankName) {
    final normalizedInput = bankName.toLowerCase().trim();
    
    // First, try exact match (case-insensitive)
    for (final bank in _bankOptions) {
      if (bank.toLowerCase() == normalizedInput) {
        return bank;
      }
    }
    
    // Then, try partial matching for common variations
    // Remove common suffixes like "LTD", "LIMITED", "BANK", etc.
    final cleanedInput = normalizedInput
        .replaceAll(RegExp(r'\s+(ltd|limited|bank|ltd\.|limited\.|bank\.)$', caseSensitive: false), '')
        .trim();
    
    for (final bank in _bankOptions) {
      final cleanedBank = bank.toLowerCase()
          .replaceAll(RegExp(r'\s+(ltd|limited|bank|ltd\.|limited\.|bank\.)$', caseSensitive: false), '')
          .trim();
      
      // Check if cleaned input matches cleaned bank name
      if (cleanedBank == cleanedInput || cleanedInput.contains(cleanedBank) || cleanedBank.contains(cleanedInput)) {
        return bank;
      }
      
      // Check for key words (e.g., "kotak" should match "Kotak Mahindra Bank")
      final inputWords = cleanedInput.split(RegExp(r'[\s\-_]+'));
      final bankWords = cleanedBank.split(RegExp(r'[\s\-_]+'));
      
      // If all input words are found in bank name, it's a match
      if (inputWords.isNotEmpty && inputWords.every((word) => bankWords.any((bw) => bw.contains(word) || word.contains(bw)))) {
        return bank;
      }
    }
    
    return null;
  }

  // Helper function to get bank logo URL
  String? _getBankLogoUrl(String bankName) {
    final logoMap = {
      'State Bank of India': 'https://upload.wikimedia.org/wikipedia/commons/thumb/c/cc/SBI-logo.svg/200px-SBI-logo.svg.png',
      'HDFC Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/2/28/HDFC_Bank_Logo.svg/200px-HDFC_Bank_Logo.svg.png',
      'ICICI Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/1/12/ICICI_Bank_Logo.svg/200px-ICICI_Bank_Logo.svg.png',
      'Axis Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/f/f6/Axis_Bank_logo.svg/200px-Axis_Bank_logo.svg.png',
      'Kotak Mahindra Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/5/5e/Kotak_Mahindra_Bank_logo.svg/200px-Kotak_Mahindra_Bank_logo.svg.png',
      'Punjab National Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/6/6a/Punjab_National_Bank_logo.svg/200px-Punjab_National_Bank_logo.svg.png',
      'Bank of Baroda': 'https://upload.wikimedia.org/wikipedia/commons/thumb/7/7c/Bank_of_Baroda_Logo.svg/200px-Bank_of_Baroda_Logo.svg.png',
      'Canara Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/4/4c/Canara_Bank_logo.svg/200px-Canara_Bank_logo.svg.png',
      'Union Bank of India': 'https://upload.wikimedia.org/wikipedia/commons/thumb/8/8a/Union_Bank_of_India_logo.svg/200px-Union_Bank_of_India_logo.svg.png',
      'Indian Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/9/9a/Indian_Bank_logo.svg/200px-Indian_Bank_logo.svg.png',
      'IndusInd Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/8/8a/IndusInd_Bank_logo.svg/200px-IndusInd_Bank_logo.svg.png',
      'Yes Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/9/9a/Yes_Bank_logo.svg/200px-Yes_Bank_logo.svg.png',
      'IDFC First Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/4/4a/IDFC_First_Bank_logo.svg/200px-IDFC_First_Bank_logo.svg.png',
      'Federal Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/5/5a/Federal_Bank_logo.svg/200px-Federal_Bank_logo.svg.png',
      'South Indian Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/7/7a/South_Indian_Bank_logo.svg/200px-South_Indian_Bank_logo.svg.png',
      'Karur Vysya Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/6/6a/Karur_Vysya_Bank_logo.svg/200px-Karur_Vysya_Bank_logo.svg.png',
      'City Union Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/4/4a/City_Union_Bank_logo.svg/200px-City_Union_Bank_logo.svg.png',
      'DCB Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/8/8a/DCB_Bank_logo.svg/200px-DCB_Bank_logo.svg.png',
      'RBL Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/5/5a/RBL_Bank_logo.svg/200px-RBL_Bank_logo.svg.png',
      'Bandhan Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/6/6a/Bandhan_Bank_logo.svg/200px-Bandhan_Bank_logo.svg.png',
      'DBS Bank India': 'https://upload.wikimedia.org/wikipedia/commons/thumb/4/4a/DBS_Bank_logo.svg/200px-DBS_Bank_logo.svg.png',
      'Standard Chartered Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/7/7a/Standard_Chartered_logo.svg/200px-Standard_Chartered_logo.svg.png',
      'HSBC Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/a/aa/HSBC_logo.svg/200px-HSBC_logo.svg.png',
      'Citibank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/0/0f/Citibank.svg/200px-Citibank.svg.png',
      'Deutsche Bank': 'https://upload.wikimedia.org/wikipedia/commons/thumb/5/5a/Deutsche_Bank_logo.svg/200px-Deutsche_Bank_logo.svg.png',
    };
    return logoMap[bankName];
  }

  Widget _buildBankNameField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Bank Name *',
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: const Color(0xFFBDBDBD),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          height: 200, // Fixed height for scrollable list
          decoration: BoxDecoration(
            color: const Color(0xFF1F1F1F),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _selectedBankName == null 
                  ? Colors.red.withOpacity(0.5) 
                  : const Color(0xFF2F2F2F),
              width: _selectedBankName == null ? 1.5 : 1,
            ),
          ),
          child: Scrollbar(
            thumbVisibility: true,
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: _bankOptions.length,
              itemBuilder: (context, index) {
                final bank = _bankOptions[index];
                final isSelected = _selectedBankName == bank;
                final logoUrl = _getBankLogoUrl(bank);
                return InkWell(
                  onTap: () {
                    setState(() {
                      _selectedBankName = bank;
                      _bankNameManuallySelected = true;
                      if (bank == 'Other') {
                        _bankNameController.clear();
                        _bankNameOtherManuallySelected = true;
                      } else {
                        _bankNameController.text = bank;
                        _bankNameOtherManuallySelected = false;
                      }
                    });
                    debugPrint('✅ Bank name manually selected: $_selectedBankName');
                  },
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                    decoration: BoxDecoration(
                      color: isSelected 
                          ? const Color(0xFF2F2F2F) 
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        // Bank Logo
                        if (logoUrl != null && bank != 'Other')
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: const EdgeInsets.all(4),
                            child: Image.network(
                              logoUrl,
                              width: 32,
                              height: 32,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade300,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Icon(
                                    Icons.account_balance,
                                    color: Colors.grey,
                                    size: 20,
                                  ),
                                );
                              },
                              loadingBuilder: (context, child, loadingProgress) {
                                if (loadingProgress == null) return child;
                                return Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade200,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Center(
                                    child: SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          )
                        else
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade800,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.account_balance,
                              color: Colors.grey,
                              size: 24,
                            ),
                          ),
                        const SizedBox(width: 12),
                        // Bank Name
                        Expanded(
                          child: Text(
                            bank,
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              color: const Color(0xFFFFFFFF),
                              fontWeight: isSelected 
                                  ? FontWeight.w500 
                                  : FontWeight.normal,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        if (_selectedBankName == null)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 4),
            child: Text(
              'Please select Bank Name',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: Colors.red.shade300,
              ),
            ),
          ),
        if (_selectedBankName == 'Other' && _bankNameOtherManuallySelected) ...[
          const SizedBox(height: 12),
          TextFormField(
            controller: _bankNameController,
            style: const TextStyle(color: Color(0xFFFFFFFF)),
            decoration: InputDecoration(
              labelText: 'Specify Bank Name *',
              labelStyle: const TextStyle(color: Color(0xFFBDBDBD)),
              prefixIcon: const Icon(Icons.edit, color: Color(0xFFBDBDBD)),
              fillColor: const Color(0xFF2F2F2F),
              filled: true,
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
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Please specify bank name';
              }
              return null;
            },
          ),
        ],
      ],
    );
  }
  
  Widget _buildDateOfBirthField() {
    return TextFormField(
      controller: _dateOfBirthController,
      readOnly: true,
      style: const TextStyle(color: Color(0xFFFFFFFF)),
      decoration: InputDecoration(
        labelText: 'Date of Birth *',
        labelStyle: const TextStyle(color: Color(0xFFBDBDBD)),
        prefixIcon: const Icon(Icons.calendar_today, color: Color(0xFFBDBDBD)),
        fillColor: const Color(0xFF2F2F2F),
        filled: true,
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
      ),
      onTap: () async {
        final DateTime? picked = await showDatePicker(
          context: context,
          initialDate: DateTime.now().subtract(const Duration(days: 6570)), // 18 years ago
          firstDate: DateTime(1950),
          lastDate: DateTime.now().subtract(const Duration(days: 6570)), // Must be at least 18
          builder: (context, child) {
            return Theme(
              data: Theme.of(context).copyWith(
                colorScheme: ColorScheme.light(
                  primary: const Color(0xFFD4AF37),
                  onPrimary: Colors.white,
                  onSurface: Colors.black87,
                ),
              ),
              child: child!,
            );
          },
        );
        if (picked != null) {
          setState(() {
            _selectedDateOfBirth = picked;
            _dateOfBirthController.text = DateFormat('dd-MM-yyyy').format(picked);
          });
        }
      },
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Please select Date of Birth';
        }
        return null;
      },
    );
  }
  
  Widget _buildPassportPhotoField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Passport Size Photo *',
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: const Color(0xFFFFFFFF),
          ),
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: () => _pickPassportPhoto(),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF2F2F2F),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _passportPhotoFile != null ? Colors.green.shade300 : const Color(0xFF2F2F2F),
                width: _passportPhotoFile != null ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.camera_alt,
                  color: _passportPhotoFile != null ? Colors.green.shade300 : const Color(0xFFBDBDBD),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _passportPhotoFile != null 
                            ? _passportPhotoFile!.path.split(Platform.pathSeparator).last
                            : 'Tap to select passport size photo',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: _passportPhotoFile != null 
                              ? Colors.green.shade300 
                              : const Color(0xFFBDBDBD),
                        ),
                      ),
                      if (_passportPhotoFile != null) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            _passportPhotoFile!,
                            width: 60,
                            height: 80,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(
                  _passportPhotoFile != null ? Icons.check_circle : Icons.arrow_forward_ios,
                  color: _passportPhotoFile != null ? Colors.green.shade300 : const Color(0xFFBDBDBD),
                  size: 20,
                ),
              ],
            ),
          ),
        ),
        // View and Remove buttons (only show when image is uploaded)
        if (_passportPhotoFile != null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _viewPassportPhoto(),
                  icon: const Icon(Icons.visibility, size: 18),
                  label: const Text('View Image'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.blue.shade700,
                    side: BorderSide(color: Colors.blue.shade300),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _removePassportPhoto(),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Remove Image'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                    side: BorderSide(color: Colors.red.shade300),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: _isLoading ? null : _submitApplication,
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
                'Submit Application',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }

  /// Calculate EMI using the standard formula:
  /// E = P ⋅ r ⋅ ( (1 + r)^n / ( (1 + r)^n - 1 ) )
  /// 
  /// Where:
  /// - E = EMI (Equated Monthly Installment)
  /// - P = Principal Loan Amount (Loan Amount - Downpayment)
  /// - r = Monthly interest rate (Annual Rate / 12 / 100)
  /// - n = Loan tenure in months
  /// 
  /// [principal] - Principal loan amount (Loan Amount - Downpayment Amount)
  /// [tenureMonths] - Loan tenure in number of months
  /// [annualRate] - Annual interest rate as a percentage (e.g., 10.5 for 10.5%)
  /// Returns the calculated EMI amount
  double _calculateEMIWithParams(double principal, int tenureMonths, double annualRate) {
    if (principal <= 0 || tenureMonths <= 0 || annualRate <= 0) return 0;
    
    // Calculate monthly interest rate: r = Annual Rate / 12 / 100
    // Example: If annual rate is 10.5%, then r = 10.5 / 12 / 100 = 0.00875
    final r = annualRate / 12 / 100;
    
    // Calculate (1 + r)^n
    final onePlusRToN = pow(1 + r, tenureMonths);
    
    // Apply the formula: E = P ⋅ r ⋅ ( (1 + r)^n / ( (1 + r)^n - 1 ) )
    final emi = principal * r * (onePlusRToN / (onePlusRToN - 1));
    
    return emi;
  }

  void _calculateEMI() {
    // If EMI came from EMI plan, don't recalculate unless user manually changes loan amount
    // This preserves the EMI value from the Select EMI Plan dialog
    if (_emiFromEMIPlan) {
      // Only recalculate if user manually edits the loan amount field
      // The EMI from EMI plan should be preserved
      return;
    }
    
    final loanAmount = double.tryParse(_loanAmountController.text) ?? 0;
    if (loanAmount > 0) {
      // The loan amount field now contains the principal amount (Product Price - Downpayment)
      // So we can use it directly as the principal for EMI calculation
      double principal;
      
      if (_principalAmountFromEMI != null && _principalAmountFromEMI! > 0) {
        // Use Principal from EMI plan (Product Price - Downpayment)
        principal = _principalAmountFromEMI!;
      } else {
        // Loan amount field contains the principal amount, so use it directly
        principal = loanAmount;
      }
      
      if (principal > 0) {
        final tenure = int.parse(_selectedTenure);
        
        // Use the standard EMI formula: E = P ⋅ r ⋅ ( (1 + r)^n / ( (1 + r)^n - 1 ) )
        // Where P = Principal (Product Price - Downpayment)
        final calculatedEMI = _calculateEMIWithParams(principal, tenure, _interestRate);
        
        setState(() {
          _calculatedEMI = calculatedEMI;
        });
      } else {
        setState(() {
          _calculatedEMI = 0;
        });
      }
    }
  }

  Future<void> _pickDocument(String type) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    
    if (pickedFile != null) {
      setState(() {
        switch (type) {
          case 'aadhaar':
            _aadhaarFile = File(pickedFile.path);
            _aadhaarDocumentUrl = null; // Clear old URL when new file is selected
            break;
          case 'pan':
            _panFile = File(pickedFile.path);
            _panDocumentUrl = null; // Clear old URL when new file is selected
            break;
          case 'salary':
            _salarySlipFile = File(pickedFile.path);
            _salarySlipDocumentUrl = null; // Clear old URL when new file is selected
            break;
          case 'bank':
            _bankStatementFile = File(pickedFile.path);
            _bankStatementDocumentUrl = null; // Clear old URL when new file is selected
            break;
        }
      });
    }
  }

  Future<void> _viewOrChangeDocument(
    String documentName,
    File? file,
    String? documentUrl,
    String documentType,
  ) async {
    // Show dialog with options to view or change
    if (!mounted) return;
    
    final hasLocalFile = file != null;
    final hasUploadedUrl = documentUrl != null && documentUrl.isNotEmpty;
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            documentName,
            style: GoogleFonts.inter(
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasLocalFile || hasUploadedUrl) ...[
                ListTile(
                  leading: const Icon(Icons.visibility, color: Colors.blue),
                  title: const Text('View Document'),
                  onTap: () {
                    Navigator.pop(context);
                    _viewDocument(file, documentUrl, documentName);
                  },
                ),
                const Divider(),
              ],
              ListTile(
                leading: const Icon(Icons.edit, color: Colors.orange),
                title: const Text('Change Document'),
                onTap: () {
                  Navigator.pop(context);
                  _pickDocument(documentType);
                },
              ),
              if (hasLocalFile || hasUploadedUrl) ...[
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.delete, color: Colors.red),
                  title: const Text('Remove Document'),
                  onTap: () {
                    Navigator.pop(context);
                    setState(() {
                      switch (documentType) {
                        case 'aadhaar':
                          _aadhaarFile = null;
                          _aadhaarDocumentUrl = null;
                          break;
                        case 'pan':
                          _panFile = null;
                          _panDocumentUrl = null;
                          break;
                        case 'salary':
                          _salarySlipFile = null;
                          _salarySlipDocumentUrl = null;
                          break;
                        case 'bank':
                          _bankStatementFile = null;
                          _bankStatementDocumentUrl = null;
                          break;
                      }
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('$documentName removed'),
                        backgroundColor: Colors.orange,
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _viewDocument(File? file, String? documentUrl, String documentName) async {
    try {
      String? urlToOpen;
      
      // Priority: Use local file if available, otherwise use uploaded URL
      if (file != null && file.existsSync()) {
        // For local files, we can show in a dialog or use a file viewer
        if (!mounted) return;
        showDialog(
          context: context,
          builder: (BuildContext context) {
            return Dialog(
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.8,
                  maxWidth: MediaQuery.of(context).size.width * 0.9,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppBar(
                      title: Text(documentName),
                      actions: [
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    Expanded(
                      child: Image.file(
                        file,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
        return;
      } else if (documentUrl != null && documentUrl.isNotEmpty) {
        urlToOpen = documentUrl;
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Document not available'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
      
      // Open URL in browser
      final uri = Uri.parse(urlToOpen);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open document: $urlToOpen'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ Error viewing document: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error viewing document: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
  
  Future<void> _pickPassportPhoto() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    
    if (pickedFile != null) {
      setState(() {
        _passportPhotoFile = File(pickedFile.path);
      });
    }
  }

  Future<void> _viewPassportPhoto() async {
    if (_passportPhotoFile == null || !_passportPhotoFile!.existsSync()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Photo file not found'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(16),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.9,
              maxWidth: MediaQuery.of(context).size.width * 0.95,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFFFF),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F1F1F),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.photo,
                        color: const Color(0xFFE5C158),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Passport Size Photo',
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFE5C158),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(context),
                        color: Colors.grey.shade700,
                      ),
                    ],
                  ),
                ),
                // Image
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        _passportPhotoFile!,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            height: 200,
                            color: Colors.grey.shade200,
                            child: Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.error_outline,
                                    size: 48,
                                    color: Colors.grey.shade400,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Failed to load image',
                                    style: GoogleFonts.inter(
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _removePassportPhoto() {
    if (_passportPhotoFile == null) return;

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            'Remove Photo?',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.w600,
            ),
          ),
          content: Text(
            'Are you sure you want to remove this passport photo? You will need to upload it again.',
            style: GoogleFonts.inter(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: GoogleFonts.inter(
                  color: Colors.grey.shade700,
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                setState(() {
                  _passportPhotoFile = null;
                });
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Photo removed'),
                    backgroundColor: Colors.green,
                    duration: Duration(seconds: 2),
                  ),
                );
              },
              child: Text(
                'Remove',
                style: GoogleFonts.inter(
                  color: Colors.red.shade700,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // Helper method to collect all validation errors
  List<String> _collectValidationErrors() {
    final List<String> errors = [];
    
    // Validate personal details
    if (_applicantNameController.text.trim().isEmpty) {
      errors.add('Full Name is required');
    }
    
    if (_applicantEmailController.text.trim().isEmpty) {
      errors.add('Email is required');
    } else {
      final emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+');
      if (!emailRegex.hasMatch(_applicantEmailController.text.trim())) {
        errors.add('Please enter a valid email address');
      }
    }
    
    if (_applicantPhoneController.text.trim().isEmpty) {
      errors.add('Phone Number is required');
    } else {
      final phoneDigits = _applicantPhoneController.text.replaceAll(RegExp(r'\D'), '');
      if (phoneDigits.length < 10) {
        errors.add('Phone Number must be at least 10 digits');
      }
    }
    
    if (_applicantAddressController.text.trim().isEmpty) {
      errors.add('Address is required');
    }
    
    if (_pincodeController.text.trim().isEmpty) {
      errors.add('Pincode is required');
    } else if (_pincodeController.text.trim().length != 6) {
      errors.add('Pincode must be 6 digits');
    }
    
    // Validate PAN
    if (_panNumberController.text.trim().isEmpty) {
      errors.add('PAN Number is required');
    } else {
      final pan = _panNumberController.text.trim().toUpperCase();
      if (!RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]{1}$').hasMatch(pan)) {
        errors.add('Invalid PAN format. Must be like ABCDE1234F');
      }
    }
    
    // Validate Aadhaar
    if (_aadhaarNumberController.text.trim().isEmpty) {
      errors.add('Aadhaar Number is required');
    } else {
      final aadhaar = _aadhaarNumberController.text.trim();
      if (!RegExp(r'^[0-9]{12}$').hasMatch(aadhaar)) {
        errors.add('Aadhaar Number must be exactly 12 digits');
      }
    }
    
    // Validate Occupation
    if (_selectedOccupation == null || _selectedOccupation!.isEmpty) {
      errors.add('Occupation is required');
    } else if (_selectedOccupation == 'Others' && _otherOccupationController.text.trim().isEmpty) {
      errors.add('Please specify your occupation');
    }
    
    // Validate Monthly Income
    if (_monthlyIncomeController.text.trim().isEmpty) {
      errors.add('Monthly Income is required');
    } else {
      final income = double.tryParse(_monthlyIncomeController.text.trim());
      if (income == null || income <= 0) {
        errors.add('Please enter a valid monthly income');
      }
    }
    
    // Validate Loan Amount
    if (_loanAmountController.text.trim().isEmpty) {
      errors.add('Loan Amount is required');
    } else {
      final amount = int.tryParse(_loanAmountController.text.trim());
      if (amount == null || amount <= 0) {
        errors.add('Please enter a valid loan amount');
      } else {
        if (_selectedLoanType == 'Gold' && amount > 500000) {
          errors.add('Gold loan amount cannot exceed ₹5,00,000');
        }
        if (_selectedLoanType == 'Silver' && amount > 1000000) {
          errors.add('Silver loan amount cannot exceed ₹10,00,000');
        }
      }
    }
    
    // Validate Tenure
    if (_selectedTenure == null || _selectedTenure!.isEmpty) {
      errors.add('Tenure (Months) is required');
    }
    
    // Validate Bank Details
    if (_accountNumberController.text.trim().isEmpty) {
      errors.add('Account Number is required');
    } else {
      final accountNo = _accountNumberController.text.trim();
      if (!RegExp(r'^[0-9]{9,18}$').hasMatch(accountNo)) {
        errors.add('Account Number must be 9-18 digits');
      }
    }
    
    if (_ifscCodeController.text.trim().isEmpty) {
      errors.add('IFSC Code is required');
    } else {
      final ifsc = _ifscCodeController.text.trim().toUpperCase();
      if (!RegExp(r'^[A-Z]{4}0[0-9]{6}$').hasMatch(ifsc)) {
        errors.add('Invalid IFSC format. Must be like ABCD0123456');
      }
    }
    
    if (_selectedBankName == null || _selectedBankName!.isEmpty) {
      errors.add('Bank Name is required');
    }
    
    // Validate Date of Birth
    if (_selectedDateOfBirth == null) {
      errors.add('Date of Birth is required');
    }
    
    // Validate Passport Photo
    if (_passportPhotoFile == null) {
      errors.add('Please upload passport size photo');
    }
    
    return errors;
  }

  Future<void> _submitApplication() async {
    // First, validate the form to show field-level errors
    final isFormValid = _formKey.currentState!.validate();
    
    // Collect all validation errors
    final validationErrors = _collectValidationErrors();
    
    // If there are any errors, show them in a dialog
    if (!isFormValid || validationErrors.isNotEmpty) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  Icon(Icons.error_outline, color: Colors.red.shade700, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Validation Errors',
                      style: GoogleFonts.inter(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.red.shade700,
                      ),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Please fix the following errors before submitting:',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ...validationErrors.map((error) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.circle, size: 8, color: Colors.red.shade700),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              error,
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )),
                    if (validationErrors.isEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Please check all form fields marked with red errors and fix them.',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'OK',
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
      return;
    }
    
    // Validate loan amount limits based on loan type
    final loanAmountRaw = double.tryParse(_loanAmountController.text) ?? 0;
    final loanAmount = loanAmountRaw.round();
    
    if (_selectedLoanType == 'Gold' && loanAmount > 500000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gold loan amount cannot exceed ₹5,00,000. Please reduce the loan amount.'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 4),
        ),
      );
      return;
    }
    
    if (_selectedLoanType == 'Silver' && loanAmount > 1000000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silver loan amount cannot exceed ₹10,00,000. Please reduce the loan amount.'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 4),
        ),
      );
      return;
    }
    
    setState(() {
      _isLoading = true;
    });

    try {
      final appState = Provider.of<AppState>(context, listen: false);
      final userId = appState.currentUser?.id;
      
      if (userId == null) {
        throw Exception('User not logged in');
      }

      // Validate referral code if provided
      final referralCode = _referralCodeController.text.trim();
      final args = widget.arguments;
      final merchantId = args?['merchantId']?.toString();
      
      if (referralCode.isNotEmpty && merchantId != null && merchantId.isNotEmpty) {
        debugPrint('🔍 Validating referral code: "$referralCode" for merchant: $merchantId');
        final isValid = await _supabaseService.validateReferralCode(referralCode, merchantId);
        
        if (!isValid) {
          setState(() {
            _isLoading = false;
          });
          
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Invalid referral code. Please enter a valid referral code for this merchant.'),
                backgroundColor: Colors.red,
                duration: const Duration(seconds: 4),
              ),
            );
          }
          return;
        }
        
        debugPrint('✅ Referral code validated successfully');
      } else if (referralCode.isNotEmpty && merchantId == null) {
        // Referral code provided but no merchant ID - show error
        setState(() {
          _isLoading = false;
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Unable to validate referral code. Please try again.'),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 3),
            ),
          );
        }
        return;
      }

      // Check for missing documents BEFORE starting uploads
      final preCheckMissingDocs = <String>[];
      if (_aadhaarFile == null && (_aadhaarDocumentUrl == null || _aadhaarDocumentUrl!.isEmpty)) {
        preCheckMissingDocs.add('Aadhaar Card');
      }
      if (_panFile == null && (_panDocumentUrl == null || _panDocumentUrl!.isEmpty)) {
        preCheckMissingDocs.add('PAN Card');
      }
      if (_salarySlipFile == null && (_salarySlipDocumentUrl == null || _salarySlipDocumentUrl!.isEmpty)) {
        preCheckMissingDocs.add('Salary Slip');
      }
      if (_bankStatementFile == null && (_bankStatementDocumentUrl == null || _bankStatementDocumentUrl!.isEmpty)) {
        preCheckMissingDocs.add('Bank Statement');
      }
      if (_passportPhotoFile == null && (_passportPhotoUrl == null || _passportPhotoUrl!.isEmpty)) {
        preCheckMissingDocs.add('Passport Photo');
      }
      
      if (preCheckMissingDocs.isNotEmpty) {
        setState(() {
          _isLoading = false;
        });
        
        // Show popup dialog with missing documents
        if (mounted) {
          showDialog(
            context: context,
            builder: (BuildContext context) {
              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                title: Row(
                  children: [
                    Icon(Icons.error_outline, color: Colors.red.shade700, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Missing Documents',
                        style: GoogleFonts.inter(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.red.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Please upload the following required documents before submitting:',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ...preCheckMissingDocs.map((doc) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Icon(Icons.circle, size: 8, color: Colors.red.shade700),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              doc,
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'OK',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFE5C158),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        }
        return;
      }

      // Upload all documents first - CRITICAL: All required documents must be uploaded
      debugPrint('📤 Uploading required documents...');
      
      // Track upload failures
      final List<String> uploadErrors = [];
      
      // Upload Aadhaar document (REQUIRED)
      // CRITICAL: All documents stored in loan_documents/{userName}_{userId}/ folder
      if (_aadhaarFile != null) {
        try {
          // Get user name from application form
          final userName = _applicantNameController.text.trim();
          // File name format: {documentType}_{userId}_{timestamp}.jpg
          // This will be stored at: loan_documents/{userName}_{userId}/{fileName}
          final fileName = 'aadhaar_${userId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
          _aadhaarDocumentUrl = await _supabaseService.uploadDocument(_aadhaarFile!, fileName, userId, userName: userName);
          if (_aadhaarDocumentUrl == null || _aadhaarDocumentUrl!.isEmpty) {
            uploadErrors.add('Aadhaar document upload failed - no URL returned');
            debugPrint('❌ Aadhaar document upload failed - no URL returned');
          } else {
            debugPrint('✅ Aadhaar document uploaded: ${_aadhaarDocumentUrl!.substring(0, 50)}...');
          }
        } catch (e) {
          uploadErrors.add('Aadhaar document: $e');
          debugPrint('❌ Error uploading Aadhaar document: $e');
        }
      } else {
        uploadErrors.add('Aadhaar document file is missing');
        debugPrint('❌ Aadhaar document file is missing');
      }
      
      // Upload PAN document (REQUIRED)
      if (_panFile != null) {
        try {
          final userName = _applicantNameController.text.trim();
          final fileName = 'pan_${userId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
          _panDocumentUrl = await _supabaseService.uploadDocument(_panFile!, fileName, userId, userName: userName);
          if (_panDocumentUrl == null || _panDocumentUrl!.isEmpty) {
            uploadErrors.add('PAN document upload failed - no URL returned');
            debugPrint('❌ PAN document upload failed - no URL returned');
          } else {
            debugPrint('✅ PAN document uploaded: ${_panDocumentUrl!.substring(0, 50)}...');
          }
        } catch (e) {
          uploadErrors.add('PAN document: $e');
          debugPrint('❌ Error uploading PAN document: $e');
        }
      } else {
        uploadErrors.add('PAN document file is missing');
        debugPrint('❌ PAN document file is missing');
      }
      
      // Upload Salary Slip document (REQUIRED)
      if (_salarySlipFile != null) {
        try {
          final userName = _applicantNameController.text.trim();
          final fileName = 'salary_slip_${userId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
          _salarySlipDocumentUrl = await _supabaseService.uploadDocument(_salarySlipFile!, fileName, userId, userName: userName);
          if (_salarySlipDocumentUrl == null || _salarySlipDocumentUrl!.isEmpty) {
            uploadErrors.add('Salary slip upload failed - no URL returned');
            debugPrint('❌ Salary slip upload failed - no URL returned');
          } else {
            debugPrint('✅ Salary slip uploaded: ${_salarySlipDocumentUrl!.substring(0, 50)}...');
          }
        } catch (e) {
          uploadErrors.add('Salary slip: $e');
          debugPrint('❌ Error uploading salary slip: $e');
        }
      } else {
        uploadErrors.add('Salary slip file is missing');
        debugPrint('❌ Salary slip file is missing');
      }
      
      // Upload Bank Statement document (REQUIRED)
      if (_bankStatementFile != null) {
        try {
          final userName = _applicantNameController.text.trim();
          final fileName = 'bank_statement_${userId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
          _bankStatementDocumentUrl = await _supabaseService.uploadDocument(_bankStatementFile!, fileName, userId, userName: userName);
          if (_bankStatementDocumentUrl == null || _bankStatementDocumentUrl!.isEmpty) {
            uploadErrors.add('Bank statement upload failed - no URL returned');
            debugPrint('❌ Bank statement upload failed - no URL returned');
          } else {
            debugPrint('✅ Bank statement uploaded: ${_bankStatementDocumentUrl!.substring(0, 50)}...');
          }
        } catch (e) {
          uploadErrors.add('Bank statement: $e');
          debugPrint('❌ Error uploading bank statement: $e');
        }
      } else {
        uploadErrors.add('Bank statement file is missing');
        debugPrint('❌ Bank statement file is missing');
      }
      
      // Upload Passport Photo (REQUIRED)
      if (_passportPhotoFile != null) {
        try {
          final userName = _applicantNameController.text.trim();
          final fileName = 'passport_photo_${userId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
          _passportPhotoUrl = await _supabaseService.uploadDocument(_passportPhotoFile!, fileName, userId, userName: userName);
          if (_passportPhotoUrl == null || _passportPhotoUrl!.isEmpty) {
            uploadErrors.add('Passport photo upload failed - no URL returned');
            debugPrint('❌ Passport photo upload failed - no URL returned');
          } else {
            debugPrint('✅ Passport photo uploaded: ${_passportPhotoUrl!.substring(0, 50)}...');
          }
        } catch (e) {
          uploadErrors.add('Passport photo: $e');
          debugPrint('❌ Error uploading passport photo: $e');
        }
      } else {
        uploadErrors.add('Passport photo file is missing');
        debugPrint('❌ Passport photo file is missing');
      }
      
      // CRITICAL: Validate all required documents are uploaded before proceeding
      final requiredDocs = [
        _aadhaarDocumentUrl,
        _panDocumentUrl,
        _salarySlipDocumentUrl,
        _bankStatementDocumentUrl,
        _passportPhotoUrl,
      ];
      
      final missingDocs = <String>[];
      if (_aadhaarDocumentUrl == null || _aadhaarDocumentUrl!.isEmpty) missingDocs.add('Aadhaar Card');
      if (_panDocumentUrl == null || _panDocumentUrl!.isEmpty) missingDocs.add('PAN Card');
      if (_salarySlipDocumentUrl == null || _salarySlipDocumentUrl!.isEmpty) missingDocs.add('Salary Slip');
      if (_bankStatementDocumentUrl == null || _bankStatementDocumentUrl!.isEmpty) missingDocs.add('Bank Statement');
      if (_passportPhotoUrl == null || _passportPhotoUrl!.isEmpty) missingDocs.add('Passport Photo');
      
      if (missingDocs.isNotEmpty) {
        setState(() {
          _isLoading = false;
        });
        
        final errorMessage = 'Cannot submit application. Missing required documents: ${missingDocs.join(", ")}. Please upload all required documents.';
        debugPrint('❌ $errorMessage');
        debugPrint('   Upload errors: $uploadErrors');
        
        // Show popup dialog with missing documents
        if (mounted) {
          showDialog(
            context: context,
            builder: (BuildContext context) {
              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                title: Row(
                  children: [
                    Icon(Icons.error_outline, color: Colors.red.shade700, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Missing Documents',
                        style: GoogleFonts.inter(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.red.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Please upload the following required documents before submitting:',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ...missingDocs.map((doc) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Icon(Icons.circle, size: 8, color: Colors.red.shade700),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              doc,
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'OK',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFE5C158),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        }
        
        return;
      }
      
      debugPrint('✅ All 5 required documents uploaded successfully');

      // Build application data with uploaded document URLs
      final applicationData = _buildApplicationData();
      await _supabaseService.submitLoanApplication(applicationData);
      
      // Note: Application details are automatically saved in the loans/product_loans table
      // The _loadSavedApplicationDetails() method will retrieve them from there
      debugPrint('✅ Application submitted - details will be available for future forms');
      
      // Clear cart if this was a cart checkout
      final isCartCheckout = widget.arguments?['isCartCheckout'] == true;
      if (isCartCheckout) {
        try {
          await _supabaseService.clearCart();
          debugPrint('✅ Cart cleared after successful loan application submission');
          
          // Also update CartProvider if available
          try {
            final cartProvider = Provider.of<CartProvider>(context, listen: false);
            cartProvider.clearCart();
            await cartProvider.loadCartItems();
          } catch (e) {
            debugPrint('⚠️ CartProvider not available or error: $e');
          }
        } catch (e) {
          debugPrint('⚠️ Error clearing cart after loan submission: $e');
          // Don't throw - application was submitted successfully, cart clearing is secondary
        }
      }
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Application submitted successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        final errorMessage = e.toString();
        final isRLSError = errorMessage.toLowerCase().contains('rls') || 
                          errorMessage.toLowerCase().contains('row-level security') ||
                          errorMessage.toLowerCase().contains('42501');
        
        if (isRLSError) {
          // Show detailed dialog for RLS errors
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(
                'Setup Required',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: SingleChildScrollView(
                child: Text(
                  'To fix this issue:\n\n'
                  '1. Open Supabase Dashboard\n'
                  '2. Go to SQL Editor\n'
                  '3. Run the script: FIX_PRODUCT_LOANS_RLS.sql\n'
                  '4. This will allow loan applications to be submitted\n'
                  '5. Try submitting your application again\n\n'
                  'Error details:\n$errorMessage',
                  style: GoogleFonts.inter(),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'OK',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          );
        } else {
          // Show snackbar for other errors
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error submitting application: $e'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 5),
            ),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Map<String, dynamic> _buildApplicationData() {
    final args = widget.arguments;
    final isProductPurchase = args?['isProductPurchase'] == true;
    
    // Calculate downpayment details
    final loanAmountRaw = double.tryParse(_loanAmountController.text) ?? 0;
    // Round loan amount to nearest integer (no decimals) before storing
    final loanAmount = loanAmountRaw.round();
    // For General, Gold, Silver loans (from Apply Now or Credit Cards), set downpayment to 0
    final downpaymentPercentage = _shouldShowDownpayment() ? (_selectedDownpayment ?? 0) : 0;
    final downpaymentAmount = _shouldShowDownpayment() 
        ? (loanAmount * downpaymentPercentage / 100).round()
        : 0;
    
    final applicationData = {
      'user_id': Provider.of<AppState>(context, listen: false).currentUser?.id,
      'loan_type': _selectedLoanType,
      'applicant_name': _applicantNameController.text,
      'applicant_email': _applicantEmailController.text,
      'applicant_phone': _applicantPhoneController.text,
      'alternative_phone': _alternativePhoneController.text.isNotEmpty 
          ? _alternativePhoneController.text 
          : null,
      'date_of_birth': _selectedDateOfBirth?.toIso8601String(),
      'applicant_address': _applicantAddressController.text,
      'pincode': _pincodeController.text,
      'monthly_income': double.tryParse(_monthlyIncomeController.text) ?? 0,
      'occupation': _occupationController.text,
      'employment_type': 'Salaried', // Default for user applications
      'loan_purpose': 'Personal Finance',
      'loan_amount': loanAmount, // Already rounded to integer
      'tenure_months': int.parse(_selectedTenure),
      'interest_rate': _interestRate, // Interest rate from EMI plan (fetched from product table)
      'pan_number': _panNumberController.text,
      'aadhaar_number': _aadhaarNumberController.text,
      'bank_name': _bankNameController.text,
      'account_number': _accountNumberController.text,
      'ifsc_code': _ifscCodeController.text,
      'product_name': isProductPurchase 
          ? (args?['productName'] ?? 'Product')
          : '$_selectedLoanType Loan',
      // Downpayment details
      'downpayment_percentage': downpaymentPercentage,
      'downpayment_amount': downpaymentAmount,
      'aadhaar_document_url': _aadhaarDocumentUrl,
      'pan_document_url': _panDocumentUrl,
      'salary_slip_document_url': _salarySlipDocumentUrl,
      'bank_statement_document_url': _bankStatementDocumentUrl,
      'passport_photo_url': _passportPhotoUrl,
      'created_at': DateTime.now().toIso8601String(),
    };
    
    // Add referral code if provided
    if (_referralCodeController.text.isNotEmpty) {
      final referralCode = _referralCodeController.text.trim();
      applicationData['referral_code'] = referralCode;
      debugPrint('📋 _buildApplicationData - Added referral_code: "$referralCode"');
    } else {
      debugPrint('📋 _buildApplicationData - No referral code provided (field is empty)');
    }
    
    // Add product-specific data if this is a product purchase via finance (including cart checkout)
    final isCartCheckout = args?['isCartCheckout'] == true;
    if (isProductPurchase || isCartCheckout) {
      applicationData['isProductPurchase'] = true; // Mark as product purchase to save to product_loans table
      applicationData['isCartCheckout'] = isCartCheckout; // Track if it's from cart checkout
      
      if (isCartCheckout) {
        // For cart checkout, use cart-specific data
        final cartItems = args?['cartItems'] as List?;
        applicationData['cartItems'] = cartItems; // Store cart items for reference
        
        // Use product details from args (already extracted in cart screen)
        applicationData['productName'] = args?['productName'] ?? 'Cart Purchase';
        applicationData['productPrice'] = args?['productPrice'];
        applicationData['productImageUrl'] = args?['productImageUrl'] ?? '';
        applicationData['productCategory'] = args?['productCategory'] ?? 'Cart Purchase';
        applicationData['merchantId'] = args?['merchantId'];
        applicationData['productId'] = args?['productId']; // Use product ID from args (first product)
        
        // Fallback: Extract from cart items if not in args
        if ((applicationData['productImageUrl'] == null || applicationData['productImageUrl'].toString().isEmpty) ||
            applicationData['productId'] == null) {
          if (cartItems != null && cartItems.isNotEmpty) {
            final firstItem = cartItems.first;
            var product = firstItem['products'];
            if (product is List && product.isNotEmpty) {
              product = product.first;
            }
            if (product is Map) {
              final productMap = product as Map<String, dynamic>;
              if (applicationData['productId'] == null) {
                applicationData['productId'] = productMap['id']?.toString();
              }
              if (applicationData['productImageUrl'] == null || applicationData['productImageUrl'].toString().isEmpty) {
                applicationData['productImageUrl'] = productMap['image_url']?.toString() ?? 
                                                   productMap['image']?.toString() ?? '';
              }
            }
          }
        }
      } else {
        // For single product purchase
        applicationData['productId'] = args?['productId'];
        applicationData['productName'] = args?['productName'] ?? 'Product';
        applicationData['productPrice'] = args?['productPrice'];
        applicationData['productImageUrl'] = args?['productImageUrl'] ?? '';
        applicationData['productCategory'] = args?['productCategory'];
        applicationData['merchantId'] = args?['merchantId'];
        applicationData['quantity'] = args?['quantity'] ?? 1; // Pass quantity for stock decrease
      }
      // Add merchant details
      if (_ownerName != null && _ownerName!.isNotEmpty) {
        applicationData['owner_name'] = _ownerName;
      }
      if (_merchantBusinessName != null && _merchantBusinessName!.isNotEmpty) {
        applicationData['merchant_business_name'] = _merchantBusinessName;
      }
    }
    
    return applicationData;
  }

  String _formatNumber(dynamic value) {
    if (value == null) return '0';
    final num = double.tryParse(value.toString()) ?? 0;
    return num.toStringAsFixed(0).replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
  }

  Future<void> _showSavedDetailsPopup() async {
    try {
      final appState = Provider.of<AppState>(context, listen: false);
      final userId = appState.currentUser?.id;
      
      if (userId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please log in to view saved details'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      // Directly fill the form with saved details without showing dialog
      await _loadSavedApplicationDetails();
      
      // Trigger UI update after loading saved details
      if (mounted) {
        setState(() {
          // State variables are already updated in _loadSavedApplicationDetails
          // This setState ensures the UI reflects the changes
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Form filled with saved details'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error showing saved details: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading saved details: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildDetailSection(String title, IconData icon, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: const Color(0xFFD4AF37), size: 20),
            const SizedBox(width: 8),
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            children: children,
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              '$label:',
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value.isEmpty ? 'Not available' : value,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: value.isEmpty ? Colors.grey.shade500 : Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getFieldValue(
    Map<String, dynamic>? lastApplication,
    Map<String, dynamic>? userProfile,
    List<String> applicationFields,
    List<String> profileFields, {
    bool combineFirstLast = false,
    bool formatNumber = false,
  }) {
    // Try to get from last application first
    if (lastApplication != null) {
      for (var field in applicationFields) {
        if (lastApplication[field] != null) {
          final value = lastApplication[field].toString();
          if (value.isNotEmpty) {
            if (combineFirstLast && field == 'first_name') {
              final lastName = lastApplication['last_name']?.toString() ?? '';
              return '$value $lastName'.trim();
            }
            if (formatNumber && value.contains('.')) {
              final num = double.tryParse(value);
              if (num != null) {
                return NumberFormat('#,##,###').format(num);
              }
            }
            return value;
          }
        }
      }
    }
    
    // Fallback to user profile
    if (userProfile != null) {
      for (var field in profileFields) {
        if (userProfile[field] != null) {
          final value = userProfile[field].toString();
          if (value.isNotEmpty) {
            return value;
          }
        }
      }
    }
    
    return '';
  }

  String _formatDate(String dateStr) {
    if (dateStr.isEmpty) return '';
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat('dd/MM/yyyy').format(date);
    } catch (e) {
      return dateStr;
    }
  }
}