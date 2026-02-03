import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../app_state.dart';
import '../../data/supabase_service.dart';
import 'package:intl/intl.dart'; // For currency formatting

class ReferralLoanApplicationScreen extends StatefulWidget {
  final Map<String, dynamic>? arguments;
  
  const ReferralLoanApplicationScreen({
    super.key,
    this.arguments,
  });

  @override
  State<ReferralLoanApplicationScreen> createState() => _ReferralLoanApplicationScreenState();
}

class _ReferralLoanApplicationScreenState extends State<ReferralLoanApplicationScreen> {
  final _formKey = GlobalKey<FormState>();
  final SupabaseService _supabaseService = SupabaseService();
  
  // Controllers for the exact fields you specified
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
  final _loanAmountController = TextEditingController();
  final _tenureController = TextEditingController();
  
  // Document files
  File? _aadhaarFile;
  File? _panFile;
  File? _salarySlipFile;
  File? _bankStatementFile;
  
  // State
  bool _isLoading = false;
  double _calculatedEMI = 0.0;
  
  @override
  void initState() {
    super.initState();
    _initializeData();
  }
  
  void _initializeData() {
    final args = widget.arguments ?? ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    if (args != null) {
      _loanAmountController.text = (args['loanAmount'] ?? 0).toString();
      _tenureController.text = (args['tenureMonths'] ?? 12).toString();
      _calculateEMI();
    }
  }
  
  void _calculateEMI() {
    final loanAmount = double.tryParse(_loanAmountController.text) ?? 0;
    final tenure = int.tryParse(_tenureController.text) ?? 12;
    
    if (loanAmount > 0 && tenure > 0) {
      // Simple EMI calculation: Principal / Tenure (0% interest for referrals)
      setState(() {
        _calculatedEMI = loanAmount / tenure;
      });
    }
  }
  
  Future<void> _pickDocument(String documentType) async {
    try {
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
            case 'salary_slip':
              _salarySlipFile = File(image.path);
              break;
            case 'bank_statement':
              _bankStatementFile = File(image.path);
              break;
          }
        });
      }
    } catch (e) {
      debugPrint('Error picking document: $e');
    }
  }
  
  Future<String?> _uploadDocument(File file, String documentType) async {
    try {
      final userId = await _supabaseService.getCurrentUserId();
      if (userId == null) return null;
      
      final String fileName = '${userId}_${documentType}_${DateTime.now().millisecondsSinceEpoch}.${file.path.split('.').last}';
      return await _supabaseService.uploadDocument(file, fileName, userId);
    } catch (e) {
      debugPrint('Error uploading $documentType: $e');
      return null;
    }
  }
  
  Future<void> _submitReferralLoan() async {
    if (!_formKey.currentState!.validate()) return;
    
    // Validate documents
    if (_aadhaarFile == null || _panFile == null || _salarySlipFile == null || _bankStatementFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please upload all required documents'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    
    setState(() {
      _isLoading = true;
    });
    
    try {
      // Upload documents
      final aadhaarUrl = await _uploadDocument(_aadhaarFile!, 'aadhaar');
      final panUrl = await _uploadDocument(_panFile!, 'pan');
      final salarySlipUrl = await _uploadDocument(_salarySlipFile!, 'salary_slip');
      final bankStatementUrl = await _uploadDocument(_bankStatementFile!, 'bank_statement');
      
      if (aadhaarUrl == null || panUrl == null || salarySlipUrl == null || bankStatementUrl == null) {
        throw Exception('Failed to upload documents');
      }
      
      // Prepare referral loan data with exact fields you specified
      final referralData = {
        'merchant_id': _supabaseService.getCurrentUserId(),
        'applicant_name': _applicantNameController.text,
        'applicant_email': _applicantEmailController.text,
        'applicant_phone': _applicantPhoneController.text,
        'applicant_address': _applicantAddressController.text,
        'pan_number': _panNumberController.text,
        'aadhaar_number': _aadhaarNumberController.text,
        'account_number': _accountNumberController.text,
        'ifsc_code': _ifscCodeController.text,
        'bank_name': _bankNameController.text,
        'monthly_income': double.tryParse(_monthlyIncomeController.text),
        'occupation': _occupationController.text,
        'requested_loan_amount': double.tryParse(_loanAmountController.text),
        'tenure_months': int.tryParse(_tenureController.text),
        'calculated_emi': _calculatedEMI,
        'interest_rate': 0.0, // 0% APR for referrals
        'aadhaar_document_url': aadhaarUrl,
        'pan_document_url': panUrl,
        'salary_slip_document_url': salarySlipUrl,
        'bank_statement_document_url': bankStatementUrl,
        'status': 'pending',
      };
      
      // Submit to Supabase
      await _supabaseService.createReferralLoan(referralData);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Referral loan application submitted successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      debugPrint('Error submitting referral loan: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error submitting application: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
  
  @override
  void dispose() {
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
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F1724),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F1724),
        title: const Text(
          'Referral Loan Application',
          style: TextStyle(color: const Color(0xFFFFFFFF)),
        ),
        iconTheme: IconThemeData(color: const Color(0xFFFFFFFF)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Loan Details Summary
              _buildLoanDetailsCard(),
              const SizedBox(height: 20),
              
              // Applicant Information
              _buildSectionCard(
                'Applicant Information',
                [
                  _buildTextField('Applicant Name *', _applicantNameController, required: true),
                  _buildTextField('Email Address *', _applicantEmailController, required: true, keyboardType: TextInputType.emailAddress),
                  _buildTextField('Phone Number *', _applicantPhoneController, required: true, keyboardType: TextInputType.phone),
                  _buildTextField('Address', _applicantAddressController, maxLines: 3),
                ],
              ),
              const SizedBox(height: 20),
              
              // Financial Information
              _buildSectionCard(
                'Financial Information',
                [
                  _buildTextField('Monthly Income', _monthlyIncomeController, keyboardType: TextInputType.number),
                  _buildTextField('Occupation', _occupationController),
                  _buildTextField('PAN Number', _panNumberController, textCapitalization: TextCapitalization.characters),
                  _buildTextField('Aadhaar Number', _aadhaarNumberController, keyboardType: TextInputType.number),
                ],
              ),
              const SizedBox(height: 20),
              
              // Banking Information
              _buildSectionCard(
                'Banking Information',
                [
                  _buildTextField('Bank Name', _bankNameController),
                  _buildTextField('Account Number', _accountNumberController, keyboardType: TextInputType.number),
                  _buildTextField('IFSC Code', _ifscCodeController, textCapitalization: TextCapitalization.characters),
                ],
              ),
              const SizedBox(height: 20),
              
              // Document Upload
              _buildSectionCard(
                'Document Upload',
                [
                  _buildDocumentUpload('Aadhaar Card', _aadhaarFile, 'aadhaar'),
                  _buildDocumentUpload('PAN Card', _panFile, 'pan'),
                  _buildDocumentUpload('Salary Slip', _salarySlipFile, 'salary_slip'),
                  _buildDocumentUpload('Bank Statement', _bankStatementFile, 'bank_statement'),
                ],
              ),
              const SizedBox(height: 30),
              
              // Submit Button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _submitReferralLoan,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.cyanAccent,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.black)
                      : const Text(
                          'Submit Referral Application',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  Widget _buildLoanDetailsCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Referral Loan Details (0% APR)',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 15),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Requested Amount:'),
              Text(
                '₹${_loanAmountController.text}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Tenure:'),
              Text(
                '${_tenureController.text} months',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Monthly EMI:'),
              Text(
                '₹${_calculatedEMI.toStringAsFixed(0)}',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Interest Rate:'),
              Text(
                '0% APR',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
              ),
            ],
          ),
        ],
      ),
    );
  }
  
  Widget _buildSectionCard(String title, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 15),
          ...children,
        ],
      ),
    );
  }
  
  Widget _buildTextField(String label, TextEditingController controller, {
    bool required = false,
    TextInputType? keyboardType,
    int maxLines = 1,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        textCapitalization: textCapitalization,
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Colors.cyanAccent),
          ),
        ),
        validator: required ? (value) {
          if (value == null || value.isEmpty) {
            return 'This field is required';
          }
          // PAN Number validation
          if (label.contains('PAN Number')) {
            final pan = value.trim().toUpperCase();
            if (!RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]{1}$').hasMatch(pan)) {
              return 'Invalid PAN format. Must be like ABCDE1234F (5 letters, 4 digits, 1 letter)';
            }
          }
          // Aadhaar Number validation
          if (label.contains('Aadhaar Number')) {
            final aadhaar = value.trim();
            if (!RegExp(r'^[0-9]{12}$').hasMatch(aadhaar)) {
              return 'Aadhaar number must be exactly 12 digits';
            }
          }
          // Account Number validation
          if (label.contains('Account Number')) {
            final accountNo = value.trim();
            if (!RegExp(r'^[0-9]{9,18}$').hasMatch(accountNo)) {
              return 'Account number must be 9-18 digits';
            }
          }
          // IFSC Code validation
          if (label.contains('IFSC Code')) {
            final ifsc = value.trim().toUpperCase();
            if (!RegExp(r'^[A-Z]{4}0[0-9]{6}$').hasMatch(ifsc)) {
              return 'Invalid IFSC format. Must be like ABCD0123456 (4 letters, 0, 6 digits)';
            }
          }
          return null;
        } : null,
        onChanged: (value) {
          if (label.contains('Loan Amount') || label.contains('Tenure')) {
            _calculateEMI();
          }
        },
      ),
    );
  }
  
  Widget _buildDocumentUpload(String title, File? file, String documentType) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$title *',
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => _pickDocument(documentType),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    file != null ? Icons.check_circle : Icons.upload_file,
                    color: file != null ? Colors.green : Colors.grey,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      file != null ? file.path.split('/').last : 'Tap to upload $title',
                      style: TextStyle(
                        color: file != null ? Colors.black : Colors.grey,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}


















