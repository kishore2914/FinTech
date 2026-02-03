import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../../app_state.dart';
import '../../data/supabase_service.dart';

class LoanApplicationDialog extends StatefulWidget {
  final double? loanAmount;
  final int? tenureMonths;
  final String? productName;
  
  const LoanApplicationDialog({
    Key? key,
    this.loanAmount,
    this.tenureMonths,
    this.productName,
  }) : super(key: key);

  @override
  State<LoanApplicationDialog> createState() => _LoanApplicationDialogState();
}

class _LoanApplicationDialogState extends State<LoanApplicationDialog> {
  final _formKey = GlobalKey<FormState>();
  final _supabaseService = SupabaseService();
  bool _isLoading = false;

  // Controllers for all form fields
  final _applicantNameController = TextEditingController();
  final _applicantEmailController = TextEditingController();
  final _applicantPhoneController = TextEditingController();
  final _applicantAddressController = TextEditingController();
  final _monthlyIncomeController = TextEditingController();
  final _occupationController = TextEditingController();
  final _employmentTypeController = TextEditingController();
  final _loanPurposeController = TextEditingController();
  final _loanAmountController = TextEditingController();
  final _tenureMonthController = TextEditingController();
  final _panNumberController = TextEditingController();
  final _aadhaarNumberController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _accountNumberController = TextEditingController();
  final _ifscCodeController = TextEditingController();
  
  // Document files
  File? _aadhaarFile;
  File? _panFile;
  File? _salarySlipFile;
  File? _bankStatementFile;
  File? _addressProofFile;

  @override
  void initState() {
    super.initState();
    // Pre-populate fields with passed values
    if (widget.loanAmount != null) {
      _loanAmountController.text = widget.loanAmount!.toString();
    }
    if (widget.tenureMonths != null) {
      _tenureMonthController.text = widget.tenureMonths!.toString();
    }
  }

  @override
  void dispose() {
    _applicantNameController.dispose();
    _applicantEmailController.dispose();
    _applicantPhoneController.dispose();
    _applicantAddressController.dispose();
    _monthlyIncomeController.dispose();
    _occupationController.dispose();
    _employmentTypeController.dispose();
    _loanPurposeController.dispose();
    _loanAmountController.dispose();
    _tenureMonthController.dispose();
    _panNumberController.dispose();
    _aadhaarNumberController.dispose();
    _bankNameController.dispose();
    _accountNumberController.dispose();
    _ifscCodeController.dispose();
    super.dispose();
  }

  Future<void> _pickDocument(String documentType) async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    
    if (image != null) {
      setState(() {
        switch (documentType) {
          case 'aadhaar':
            _aadhaarFile = File(image.path);
            break;
          case 'pan':
            _panFile = File(image.path);
            break;
          case 'salary':
            _salarySlipFile = File(image.path);
            break;
          case 'bank':
            _bankStatementFile = File(image.path);
            break;
          case 'address':
            _addressProofFile = File(image.path);
            break;
        }
      });
    }
  }

  Widget _buildDocumentUpload(String title, String documentType, File? file) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: const Color(0xFFFFFFFF),
            ),
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => _pickDocument(documentType),
            child: Container(
              width: double.infinity,
              height: 60,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(8),
                color: file != null ? Colors.green.withOpacity(0.1) : Colors.grey.withOpacity(0.1),
              ),
              child: Center(
                child: file != null
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.check_circle, color: Colors.green),
                          const SizedBox(width: 8),
                          Text(
                            'Document uploaded',
                            style: TextStyle(color: Colors.green),
                          ),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.upload_file, color: Colors.grey),
                          const SizedBox(width: 8),
                          Text(
                            'Tap to upload $title',
                            style: const TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submitLoanApplication() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final currentUser = context.read<AppState>().currentUser;
      if (currentUser == null) {
        _showError('User not authenticated');
        return;
      }

      final loanData = {
        'id': const Uuid().v4(),
        'user_id': currentUser.id,
        'merchant_id': currentUser.id,
        'name': _applicantNameController.text.trim(),
        'email': _applicantEmailController.text.trim(),
        'phone': _applicantPhoneController.text.trim(),
        'address': _applicantAddressController.text.trim(),
        'monthly_income': double.tryParse(_monthlyIncomeController.text) ?? 0.0,
        'occupation': _occupationController.text.trim(),
        'employment_type': _employmentTypeController.text.trim(),
        'loan_purpose': _loanPurposeController.text.trim(),
        'loan_amount': double.parse(_loanAmountController.text),
        'tenure_months': int.parse(_tenureMonthController.text),
        'pan_number': _panNumberController.text.trim(),
        'aadhaar_number': _aadhaarNumberController.text.trim(),
        'bank_name': _bankNameController.text.trim(),
        'account_number': _accountNumberController.text.trim(),
        'ifsc_code': _ifscCodeController.text.trim(),
        'status': 'pending',
        'application_type': 'referral',
        'who_referred': currentUser.id,
        'product_name': widget.productName ?? 'General Loan',
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      };

      await _supabaseService.createLoanApplication(loanData);
      
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Loan application submitted successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      _showError('Failed to submit loan application: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF0C1620),
      title: const Text(
        'Refer Loan Application',
        style: TextStyle(color: const Color(0xFFFFFFFF), fontSize: 20),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Loan Details Summary
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF16202A),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.cyanAccent.withOpacity(0.3)),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.info_outline, color: Colors.cyanAccent),
                        const SizedBox(width: 8),
                        const Text(
                          'Loan Details',
                          style: TextStyle(
                            color: Colors.cyanAccent,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Product:', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
                        Text(
                          widget.productName ?? 'General Loan',
                          style: const TextStyle(color: const Color(0xFFFFFFFF), fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Loan Amount:', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
                        Text(
                          '₹${widget.loanAmount?.toStringAsFixed(0) ?? '0'}',
                          style: const TextStyle(color: const Color(0xFFFFFFFF), fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Tenure:', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
                        Text(
                          '${widget.tenureMonths ?? 12} months',
                          style: const TextStyle(color: Colors.green, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Applicant Information Section
              const Text(
                'Applicant Information',
                style: TextStyle(
                  color: const Color(0xFFFFFFFF),
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              
              // Applicant Name
              TextFormField(
                controller: _applicantNameController,
                decoration: InputDecoration(
                  labelText: 'Applicant Full Name *',
                  hintText: 'Enter applicant full name',
                  filled: true,
                  fillColor: Color(0xFF16202A),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter applicant name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Applicant Email
              TextFormField(
                controller: _applicantEmailController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: 'Applicant Email *',
                  hintText: 'Enter applicant email',
                  filled: true,
                  fillColor: Color(0xFF16202A),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter applicant email';
                  }
                  final emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+');
                  if (!emailRegex.hasMatch(value.trim())) {
                    return 'Please enter a valid email';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Applicant Phone
              TextFormField(
                controller: _applicantPhoneController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'Applicant Phone *',
                  hintText: 'Enter applicant phone number',
                  filled: true,
                  fillColor: Color(0xFF16202A),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter applicant phone';
                  }
                  if (value.trim().length < 10) {
                    return 'Please enter a valid phone number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // Loan Information Section
              const Text(
                'Loan Information',
                style: TextStyle(
                  color: const Color(0xFFFFFFFF),
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              
              // Loan Amount
              TextFormField(
                controller: _loanAmountController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Loan Amount (₹)',
                  hintText: 'Enter loan amount',
                  filled: true,
                  fillColor: Color(0xFF16202A),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter loan amount';
                  }
                  final amount = double.tryParse(value);
                  if (amount == null || amount <= 0) {
                    return 'Please enter a valid amount';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Tenure in Months
              TextFormField(
                controller: _tenureMonthController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Tenure (Months)',
                  hintText: 'Enter tenure in months',
                  filled: true,
                  fillColor: Color(0xFF16202A),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter tenure';
                  }
                  final tenure = int.tryParse(value);
                  if (tenure == null || tenure <= 0) {
                    return 'Please enter a valid tenure';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // Banking Information Section
              const Text(
                'Banking Information',
                style: TextStyle(
                  color: const Color(0xFFFFFFFF),
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),

              // PAN Number
              TextFormField(
                controller: _panNumberController,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: 'PAN Number',
                  hintText: 'Enter PAN number (e.g., ABCDE1234F)',
                  filled: true,
                  fillColor: Color(0xFF16202A),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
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
              ),
              const SizedBox(height: 16),

              // Aadhaar Number
              TextFormField(
                controller: _aadhaarNumberController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Aadhaar Number',
                  hintText: 'Enter 12-digit Aadhaar number',
                  filled: true,
                  fillColor: Color(0xFF16202A),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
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
              ),
              const SizedBox(height: 16),

              // Bank Name
              TextFormField(
                controller: _bankNameController,
                decoration: InputDecoration(
                  labelText: 'Bank Name',
                  hintText: 'Enter bank name',
                  filled: true,
                  fillColor: Color(0xFF16202A),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter bank name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Account Number
              TextFormField(
                controller: _accountNumberController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Account Number',
                  hintText: 'Enter account number (9-18 digits)',
                  filled: true,
                  fillColor: Color(0xFF16202A),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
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
              ),
              const SizedBox(height: 16),

              // IFSC Code
              TextFormField(
                controller: _ifscCodeController,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: 'IFSC Code',
                  hintText: 'Enter IFSC code (e.g., ABCD0123456)',
                  filled: true,
                  fillColor: Color(0xFF16202A),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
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
              ),
              const SizedBox(height: 24),

              // Additional Information Section
              const Text(
                'Additional Information',
                style: TextStyle(
                  color: const Color(0xFFFFFFFF),
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),

              // Address
              TextFormField(
                controller: _applicantAddressController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Address',
                  hintText: 'Enter complete address',
                  filled: true,
                  fillColor: Color(0xFF16202A),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter address';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Monthly Income
              TextFormField(
                controller: _monthlyIncomeController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Monthly Income (₹)',
                  hintText: 'Enter monthly income',
                  filled: true,
                  fillColor: Color(0xFF16202A),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter monthly income';
                  }
                  final income = double.tryParse(value);
                  if (income == null || income <= 0) {
                    return 'Please enter a valid income';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Occupation
              TextFormField(
                controller: _occupationController,
                decoration: InputDecoration(
                  labelText: 'Occupation',
                  hintText: 'Enter occupation',
                  filled: true,
                  fillColor: Color(0xFF16202A),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter occupation';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Employment Type
              TextFormField(
                controller: _employmentTypeController,
                decoration: InputDecoration(
                  labelText: 'Employment Type',
                  hintText: 'e.g., Salaried, Self-employed, Business',
                  filled: true,
                  fillColor: Color(0xFF16202A),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter employment type';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Loan Purpose
              TextFormField(
                controller: _loanPurposeController,
                decoration: InputDecoration(
                  labelText: 'Loan Purpose',
                  hintText: 'Enter purpose of loan',
                  filled: true,
                  fillColor: Color(0xFF16202A),
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(color: const Color(0xFFFFFFFF)),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter loan purpose';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // Document Upload Section
              const Text(
                'Document Upload',
                style: TextStyle(
                  color: const Color(0xFFFFFFFF),
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),

              // Document uploads
              _buildDocumentUpload('Aadhaar Card', 'aadhaar', _aadhaarFile),
              _buildDocumentUpload('PAN Card', 'pan', _panFile),
              _buildDocumentUpload('Salary Slip', 'salary', _salarySlipFile),
              _buildDocumentUpload('Bank Statement', 'bank', _bankStatementFile),
              _buildDocumentUpload('Address Proof', 'address', _addressProofFile),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          child: Text('Cancel', style: TextStyle(color: Color(0xFFFFFFFF).withOpacity(0.7))),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _submitLoanApplication,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.cyanAccent,
            foregroundColor: Colors.black,
          ),
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Submit Application'),
        ),
      ],
    );
  }
}

