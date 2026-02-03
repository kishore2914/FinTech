import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:io';
import '../../data/supabase_service.dart';

class LoanDocumentUploadScreen extends StatefulWidget {
  final Map<String, dynamic> loanApplication;
  final bool viewOnly; // If true, only allow viewing documents, not uploading

  const LoanDocumentUploadScreen({
    super.key,
    required this.loanApplication,
    this.viewOnly = false,
  });

  @override
  State<LoanDocumentUploadScreen> createState() => _LoanDocumentUploadScreenState();
}

class _LoanDocumentUploadScreenState extends State<LoanDocumentUploadScreen> {
  final SupabaseService _supabaseService = SupabaseService();
  final ImagePicker _picker = ImagePicker();
  
  bool _isLoading = true;
  bool _isUploading = false;
  String? _uploadError;
  String? _uploadSuccess;
  
  // Existing documents from database
  Map<String, Map<String, dynamic>> _existingDocuments = {};
  
  // Document files for new uploads (additional documents only)
  File? _appraisalSlipFile;
  File? _utilityBillFile;
  File? _incomeProofFile;
  File? _addressProofFile;
  
  // Upload status for each document
  Map<String, bool> _uploadStatus = {};
  
  // Required document types (these should be fetched from DB, not uploaded here)
  final List<String> _requiredDocumentTypes = [
    'aadhaar',
    'pan',
    'salary_slip',
    'bank_statement',
    'passport_photo',
  ];
  
  @override
  void initState() {
    super.initState();
    _loadExistingDocuments();
  }
  
  // Helper method to get loan amount from multiple possible field names
  double _getLoanAmount() {
    final app = widget.loanApplication;
    
    // Helper to safely convert value to double
    double? tryParseAmount(dynamic value) {
      if (value == null) return null;
      if (value is num) return value.toDouble();
      if (value is String) {
        final parsed = double.tryParse(value);
        return parsed;
      }
      return null;
    }
    
    // Try multiple possible field names in order of preference
    final possibleFields = [
      'loan_amount',
      'amount',
      'principal_amount',
      'principalAmount',
      'total_amount',
      'totalAmount',
    ];
    
    for (final field in possibleFields) {
      final value = app[field];
      final amount = tryParseAmount(value);
      if (amount != null && amount > 0) {
        debugPrint('✅ Found loan amount in field "$field": ₹$amount');
        return amount;
      }
    }
    
    // Debug: Log available keys to help diagnose the issue
    debugPrint('⚠️ Loan amount not found. Available keys: ${app.keys.toList()}');
    for (final field in possibleFields) {
      debugPrint('   $field: ${app[field]} (type: ${app[field]?.runtimeType})');
    }
    
    return 0.0;
  }
  
  Future<void> _loadExistingDocuments() async {
    setState(() {
      _isLoading = true;
    });
    
    try {
      // Get loan ID - handle both direct ID and nested structures
      final loanId = widget.loanApplication['id']?.toString() ?? 
                    widget.loanApplication['loan_id']?.toString() ?? '';
      
      debugPrint('🔍 Loading documents for loan');
      debugPrint('   Loan application data keys: ${widget.loanApplication.keys.toList()}');
      debugPrint('   Loan ID: $loanId');
      debugPrint('   Loan ID type: ${widget.loanApplication['id']?.runtimeType}');
      
      if (loanId.isEmpty) {
        debugPrint('❌ No loan ID found in loan application data');
        setState(() {
          _isLoading = false;
        });
        return;
      }
      
      final documents = await _supabaseService.getLoanDocuments(loanId);
      debugPrint('📄 Found ${documents.length} documents for loan ID: $loanId');
      
      // Debug: Log all document details
      if (documents.isEmpty) {
        debugPrint('⚠️ NO DOCUMENTS FOUND!');
        debugPrint('   Loan ID searched: $loanId');
        debugPrint('   Loan ID type: ${loanId.runtimeType}');
        debugPrint('   Loan type from application: ${widget.loanApplication['loan_type']}');
      } else {
        debugPrint('📋 All documents found:');
        for (var doc in documents) {
          debugPrint('   - Document Type: ${doc['document_type']}');
          debugPrint('     Loan ID in doc: ${doc['loan_id']} (type: ${doc['loan_id'].runtimeType})');
          debugPrint('     File Path: ${doc['file_path']?.toString().substring(0, 60) ?? "MISSING"}...');
          debugPrint('     Loan Type: ${doc['loan_type']}');
        }
      }
      
      // Organize documents by type
      final Map<String, Map<String, dynamic>> existingDocs = {};
      for (var doc in documents) {
        final docType = doc['document_type']?.toString().toLowerCase().trim() ?? '';
        final filePath = doc['file_path']?.toString() ?? '';
        final fileUrl = doc['file_url']?.toString() ?? '';
        
        // Use file_path if available, otherwise use file_url
        final documentUrl = filePath.isNotEmpty ? filePath : fileUrl;
        
        debugPrint('📋 Processing document: $docType - URL: ${documentUrl.isNotEmpty ? "Found" : "Missing"}');
        
        if (docType.isNotEmpty) {
          // Ensure we have the URL in file_path field for consistency
          if (documentUrl.isNotEmpty && filePath.isEmpty) {
            doc['file_path'] = documentUrl;
          }
          existingDocs[docType] = doc;
          debugPrint('   ✅ Added to existingDocs: $docType');
        } else {
          debugPrint('   ⚠️ Skipped document with empty type');
        }
      }
      
      debugPrint('✅ Organized ${existingDocs.length} documents by type');
      debugPrint('📝 Document types found: ${existingDocs.keys.toList()}');
      debugPrint('📝 Required document types: $_requiredDocumentTypes');
      
      // Check which required documents are missing
      for (var requiredType in _requiredDocumentTypes) {
        if (!existingDocs.containsKey(requiredType)) {
          debugPrint('   ❌ Missing required document: $requiredType');
        } else {
          debugPrint('   ✅ Found required document: $requiredType');
        }
      }
      
      setState(() {
        _existingDocuments = existingDocs;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('❌ Error loading existing documents: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }
  
  @override
  Widget build(BuildContext context) {
    final loanId = widget.loanApplication['id'];
    final loanType = widget.loanApplication['loan_type'] ?? 'general';
    final loanName = widget.loanApplication['product_name'] ?? 'Loan Application';
    
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        title: Text(
          'Upload Documents',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.bold,
            color: const Color(0xFFFFFFFF),
          ),
        ),
        backgroundColor: const Color(0xFF1F1F1F),
        foregroundColor: const Color(0xFFFFFFFF),
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Loan Info Card
                  Container(
                    padding: const EdgeInsets.all(16),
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          loanName,
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFFFFFFF),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(Icons.money, size: 16, color: const Color(0xFFD4AF37)),
                            const SizedBox(width: 8),
                            Text(
                              'Amount: ₹${_formatNumber(_getLoanAmount())}',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                color: const Color(0xFFBDBDBD),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Icons.info_outline, size: 16, color: const Color(0xFFD4AF37)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Required documents are already uploaded. You can upload additional documents below.',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: const Color(0xFFBDBDBD),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  // Error/Success Messages
                  if (_uploadError != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.red.shade900.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red.shade400),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline, color: Colors.red.shade400),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _uploadError!,
                              style: GoogleFonts.inter(
                                color: Colors.red.shade400,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  
                  if (_uploadSuccess != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.green.shade900.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.green.shade400),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle_outline, color: Colors.green.shade400),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _uploadSuccess!,
                              style: GoogleFonts.inter(
                                color: Colors.green.shade400,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  
                  // Additional Documents Section (Shown FIRST)
                  Text(
                    'Additional Documents',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFFFFFFFF),
                    ),
                  ),
                  const SizedBox(height: 12),
                  
                  _buildDocumentUploadCard(
                    'Appraisal Slip',
                    'appraisal_slip',
                    _appraisalSlipFile,
                    Icons.receipt_long,
                    Colors.amber,
                    isOptional: false,
                  ),
                  const SizedBox(height: 12),
                  
                  _buildDocumentUploadCard(
                    'Utility Bill',
                    'utility_bill',
                    _utilityBillFile,
                    Icons.receipt,
                    Colors.cyan,
                    isOptional: false,
                  ),
                  const SizedBox(height: 12),
                  
                  _buildDocumentUploadCard(
                    'Income Proof',
                    'income_proof',
                    _incomeProofFile,
                    Icons.account_balance_wallet,
                    Colors.deepOrange,
                    isOptional: false,
                  ),
                  const SizedBox(height: 12),
                  
                  _buildDocumentUploadCard(
                    'Address Proof',
                    'address_proof',
                    _addressProofFile,
                    Icons.home,
                    Colors.indigo,
                    isOptional: false,
                  ),
                  const SizedBox(height: 24),
                  
                  // Required Documents Section (Shown BELOW Additional Documents)
                  Text(
                    'Required Documents',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFFFFFFFF),
                    ),
                  ),
                  const SizedBox(height: 12),
                  
                  _buildExistingDocumentCard('Aadhaar Card', 'aadhaar', Icons.credit_card, Colors.blue),
                  const SizedBox(height: 12),
                  _buildExistingDocumentCard('PAN Card', 'pan', Icons.badge, Colors.orange),
                  const SizedBox(height: 12),
                  _buildExistingDocumentCard('Salary Slip', 'salary_slip', Icons.description, Colors.green),
                  const SizedBox(height: 12),
                  _buildExistingDocumentCard('Bank Statement', 'bank_statement', Icons.account_balance, const Color(0xFFD4AF37)),
                  const SizedBox(height: 12),
                  _buildExistingDocumentCard('Passport Photo', 'passport_photo', Icons.photo_camera, Colors.teal),
                  const SizedBox(height: 24),
                  
                  // Upload All Button
                  if (_isUploading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else
                    // Only show upload button if not in view-only mode
                    if (!widget.viewOnly)
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _hasAnyDocument() ? _uploadAllDocuments : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFD4AF37),
                            foregroundColor: const Color(0xFFFFFFFF),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 2,
                          ),
                          child: Text(
                            'Upload Additional Documents',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      )
                    else
                      // In view-only mode, show a message that all documents are uploaded
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.green.shade900.withOpacity(0.3),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.green.shade400),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.check_circle, color: Colors.green.shade400),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'All documents have been uploaded. You can view them above.',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  color: Colors.green.shade400,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
    );
  }
  
  Widget _buildExistingDocumentCard(
    String title,
    String documentType,
    IconData icon,
    Color color,
  ) {
    final existingDoc = _existingDocuments[documentType];
    final isUploaded = existingDoc != null;
    // Check both file_path and file_url fields
    final filePath = existingDoc?['file_path']?.toString() ?? 
                     existingDoc?['file_url']?.toString() ?? '';
    final hasValidUrl = filePath.isNotEmpty;
    
    return InkWell(
      onTap: isUploaded && hasValidUrl
          ? () {
              debugPrint('👆 Clicked to view document: $title');
              debugPrint('📄 Document URL: $filePath');
              _viewDocument(filePath, title);
            }
          : null,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF1F1F1F),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isUploaded ? Colors.green.shade400 : const Color(0xFF2F2F2F),
            width: isUploaded ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 24),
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
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFFFFFFF),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (isUploaded)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle, size: 14, color: Colors.green.shade400),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Already Uploaded',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: Colors.green.shade400,
                                fontWeight: FontWeight.w500,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (existingDoc?['uploaded_at'] != null) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '• ${_formatDate(existingDoc!['uploaded_at'])}',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  color: const Color(0xFFBDBDBD),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Not uploaded yet',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: Colors.orange.shade400,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  if (isUploaded && hasValidUrl)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          Icon(Icons.touch_app, size: 12, color: const Color(0xFFD4AF37)),
                          const SizedBox(width: 4),
                          Text(
                            'Tap to view document',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: const Color(0xFFD4AF37),
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            if (isUploaded)
              Icon(Icons.check_circle, color: Colors.green.shade400, size: 24),
          ],
        ),
      ),
    );
  }
  
  Widget _buildDocumentUploadCard(
    String title,
    String documentType,
    File? file,
    IconData icon,
    Color color, {
    bool isOptional = false,
  }) {
    final isUploaded = _uploadStatus[documentType] ?? false;
    final existingDoc = _existingDocuments[documentType];
    final hasExistingDoc = existingDoc != null;
    final filePath = existingDoc?['file_path']?.toString() ?? '';
    final fileName = existingDoc?['file_name']?.toString() ?? '';
    // Use file_name if available, otherwise extract from file_path, or use file name from selected file
    final displayName = fileName.isNotEmpty 
        ? fileName 
        : (filePath.isNotEmpty 
            ? (filePath.contains('/') ? filePath.split('/').last : filePath.split('\\').last)
            : (file != null ? file.path.split('/').last.split('\\').last : ''));
    
    final isViewOnly = widget.viewOnly;
    
    return InkWell(
      onTap: hasExistingDoc && filePath.isNotEmpty
          ? () => _viewDocument(filePath, title)
          : null,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF1F1F1F),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isUploaded ? Colors.green.shade400 : const Color(0xFF2F2F2F),
            width: isUploaded ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFFFFFFF),
                      ),
                    ),
                    if (isUploaded)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          children: [
                            Icon(Icons.check_circle, size: 14, color: Colors.green.shade400),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Uploaded',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: Colors.green.shade400,
                                  fontWeight: FontWeight.w500,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (hasExistingDoc && filePath.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.check_circle, size: 14, color: Colors.green.shade400),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    'Already Uploaded',
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: Colors.green.shade400,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    'Tap to view',
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      color: const Color(0xFFD4AF37),
                                      fontStyle: FontStyle.italic,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            if (displayName.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2F2F2F),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.insert_drive_file, size: 16, color: const Color(0xFFBDBDBD)),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        displayName,
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          color: const Color(0xFFBDBDBD),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              if (file != null && !isUploaded)
                IconButton(
                  icon: Icon(Icons.close, color: Colors.red.shade400),
                  onPressed: () {
                    setState(() {
                      switch (documentType) {
                        case 'appraisal_slip':
                          _appraisalSlipFile = null;
                          break;
                        case 'utility_bill':
                          _utilityBillFile = null;
                          break;
                        case 'income_proof':
                          _incomeProofFile = null;
                          break;
                        case 'address_proof':
                          _addressProofFile = null;
                          break;
                      }
                    });
                  },
                ),
            ],
          ),
          if (file != null && !isUploaded) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF2F2F2F),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.insert_drive_file, color: const Color(0xFFBDBDBD)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      file.path.split('/').last.split('\\').last,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: const Color(0xFFBDBDBD),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          // Show action buttons based on document state
          if (hasExistingDoc && filePath.isNotEmpty && !widget.viewOnly) ...[
            // Document already uploaded - show View and Change buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _viewDocument(filePath, title),
                    icon: const Icon(Icons.visibility, size: 18),
                    label: const Text('View Document'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: color,
                      side: BorderSide(color: color),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickDocument(documentType),
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Change'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: color,
                      side: BorderSide(color: color),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ] else if (file != null && !isUploaded && !widget.viewOnly) ...[
            // File selected but not uploaded yet - show View and Change buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _viewLocalFile(file!, title),
                    icon: const Icon(Icons.visibility, size: 18),
                    label: const Text('View Document'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: color,
                      side: BorderSide(color: color),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickDocument(documentType),
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Change'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: color,
                      side: BorderSide(color: color),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            // No document selected - show Select button
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: widget.viewOnly ? null : () => _pickDocument(documentType),
                icon: Icon(
                  widget.viewOnly 
                      ? Icons.visibility
                      : Icons.upload_file,
                  size: 18,
                ),
                label: Text(
                  widget.viewOnly
                      ? 'View Only (All Documents Uploaded)'
                      : 'Select Document',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: color,
                  side: BorderSide(color: color),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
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
  
  Future<void> _pickDocument(String documentType) async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      
      if (pickedFile != null) {
        setState(() {
          _uploadError = null;
          _uploadSuccess = null;
          
          switch (documentType) {
            case 'appraisal_slip':
              _appraisalSlipFile = File(pickedFile.path);
              break;
            case 'utility_bill':
              _utilityBillFile = File(pickedFile.path);
              break;
            case 'income_proof':
              _incomeProofFile = File(pickedFile.path);
              break;
            case 'address_proof':
              _addressProofFile = File(pickedFile.path);
              break;
          }
        });
      }
    } catch (e) {
      setState(() {
        _uploadError = 'Failed to pick document: $e';
      });
    }
  }
  
  bool _hasAnyDocument() {
    return _appraisalSlipFile != null ||
        _utilityBillFile != null ||
        _incomeProofFile != null ||
        _addressProofFile != null;
  }
  
  Future<void> _uploadAllDocuments() async {
    if (!_hasAnyDocument()) {
      setState(() {
        _uploadError = 'Please select at least one document to upload.';
      });
      return;
    }
    
    setState(() {
      _isUploading = true;
      _uploadError = null;
      _uploadSuccess = null;
      _uploadStatus.clear();
    });
    
    try {
      // Get loan ID - ensure we use the correct one
      final loanId = widget.loanApplication['id']?.toString() ?? 
                    widget.loanApplication['loan_id']?.toString() ?? '';
      final loanType = widget.loanApplication['loan_type'] ?? 'general';
      final userId = widget.loanApplication['user_id']?.toString() ?? '';
      
      // Validate loan ID exists
      if (loanId.isEmpty) {
        throw Exception('Loan ID is missing. Cannot upload documents without a valid loan ID.');
      }
      
      debugPrint('📤 Uploading additional documents');
      debugPrint('   Loan ID: $loanId');
      debugPrint('   Loan Type: $loanType');
      debugPrint('   User ID: $userId');
      debugPrint('   Ensuring all documents use the SAME loan_id: $loanId');
      
      int successCount = 0;
      int failCount = 0;
      
      // Upload each document
      if (_appraisalSlipFile != null) {
        try {
          await _uploadSingleDocument(
            _appraisalSlipFile!,
            'appraisal_slip',
            loanId,
            loanType,
            userId,
          );
          successCount++;
        } catch (e) {
          failCount++;
          debugPrint('Failed to upload Appraisal Slip: $e');
        }
      }
      
      if (_utilityBillFile != null) {
        try {
          await _uploadSingleDocument(
            _utilityBillFile!,
            'utility_bill',
            loanId,
            loanType,
            userId,
          );
          successCount++;
        } catch (e) {
          failCount++;
          debugPrint('Failed to upload Utility Bill: $e');
        }
      }
      
      if (_incomeProofFile != null) {
        try {
          await _uploadSingleDocument(
            _incomeProofFile!,
            'income_proof',
            loanId,
            loanType,
            userId,
          );
          successCount++;
        } catch (e) {
          failCount++;
          debugPrint('Failed to upload Income Proof: $e');
        }
      }
      
      if (_addressProofFile != null) {
        try {
          await _uploadSingleDocument(
            _addressProofFile!,
            'address_proof',
            loanId,
            loanType,
            userId,
          );
          successCount++;
        } catch (e) {
          failCount++;
          debugPrint('Failed to upload Address Proof: $e');
        }
      }
      
      setState(() {
        _isUploading = false;
        if (failCount == 0) {
          _uploadSuccess = 'All documents uploaded successfully!';
          // Clear all files after successful upload
          _appraisalSlipFile = null;
          _utilityBillFile = null;
          _incomeProofFile = null;
          _addressProofFile = null;
          // Reload existing documents to show newly uploaded ones
          _loadExistingDocuments();
        } else if (successCount > 0) {
          _uploadSuccess = '$successCount document(s) uploaded successfully. $failCount failed.';
        } else {
          _uploadError = 'Failed to upload documents. Please try again.';
        }
      });
      
      // Show success message and navigate back after a delay
      if (failCount == 0 && successCount > 0) {
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) {
            Navigator.pop(context, true); // Return true to indicate success
          }
        });
      }
    } catch (e) {
      setState(() {
        _isUploading = false;
        _uploadError = 'Error uploading documents: $e';
      });
    }
  }
  
  Future<void> _uploadSingleDocument(
    File file,
    String documentType,
    String loanId,
    String loanType,
    String userId,
  ) async {
    // Validate loan ID
    if (loanId.isEmpty) {
      throw Exception('Loan ID is required to upload documents');
    }
    
    debugPrint('📄 Uploading document: $documentType');
    debugPrint('   Loan ID: $loanId (ensuring all documents use this same ID)');
    debugPrint('   Loan Type: $loanType');
    debugPrint('   User ID: $userId');
    
    // Check if document already exists for this loan and document type
    final existingDoc = _existingDocuments[documentType];
    final hasExistingDoc = existingDoc != null;
    
    // Verify existing document belongs to the same loan
    if (hasExistingDoc) {
      final existingLoanId = existingDoc['loan_id']?.toString() ?? '';
      if (existingLoanId.isNotEmpty && existingLoanId != loanId) {
        debugPrint('⚠️ WARNING: Existing document has different loan_id!');
        debugPrint('   Existing loan_id: $existingLoanId');
        debugPrint('   Current loan_id: $loanId');
        debugPrint('   This should not happen - all documents should use the same loan_id');
      }
    }
    
    // If document exists, delete old file from storage
    if (hasExistingDoc) {
      final oldFilePath = existingDoc['file_path']?.toString() ?? '';
      final oldFileName = existingDoc['file_name']?.toString() ?? '';
      
      if (oldFilePath.isNotEmpty) {
        try {
          debugPrint('🗑️ Deleting old document: $oldFileName');
          await _supabaseService.deleteDocumentFromStorage(oldFilePath, userId);
          debugPrint('✅ Old document deleted from storage');
        } catch (e) {
          debugPrint('⚠️ Warning: Could not delete old document from storage: $e');
          // Continue with upload even if deletion fails
        }
      }
    }
    
    // Generate unique file name
    // CRITICAL: All documents stored in loan_documents/{userId}/ folder
    // File name includes document type and timestamp for uniqueness
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final fileName = '${documentType}_${loanId}_$timestamp.jpg';
    
    // Get user name from loan application data
    final userName = widget.loanApplication['applicant_name']?.toString() ?? 
                    widget.loanApplication['first_name']?.toString() ?? 
                    widget.loanApplication['full_name']?.toString() ?? '';
    
    debugPrint('📁 Document storage structure:');
    debugPrint('   Bucket: loan_documents');
    debugPrint('   User Name: $userName');
    debugPrint('   User ID: $userId');
    debugPrint('   Folder: {userName}_{userId}');
    debugPrint('   File name: $fileName');
    debugPrint('   Full path: loan_documents/{userName}_{userId}/$fileName');
    
    // Upload new file to storage
    // CRITICAL: userName and userId are used to create folder path
    // This ensures all documents for a user are stored in loan_documents/{userName}_{userId}/ folder
    final fileUrl = await _supabaseService.uploadDocument(
      file,
      fileName,
      userId,
      userName: userName.isNotEmpty ? userName : null,  // Pass user name if available
    );
    
    if (fileUrl == null || fileUrl.isEmpty) {
      throw Exception('Failed to upload file to storage');
    }
    
    // Prepare document data - ENSURE loan_id is consistent
    final documentData = {
      'loan_id': loanId,  // Always use the same loan_id
      'loan_type': loanType,  // Always use the same loan_type
      'document_type': documentType,
      'file_name': fileName,
      'file_path': fileUrl,
      'file_size': await file.length(),
      'uploaded_at': DateTime.now().toIso8601String(),
    };
    
    debugPrint('💾 Saving document to database');
    debugPrint('   Document data: loan_id=$loanId, loan_type=$loanType, document_type=$documentType');
    
    // Update existing document or create new one
    if (hasExistingDoc) {
      final existingDocId = existingDoc['id']?.toString();
      if (existingDocId != null && existingDocId.isNotEmpty) {
        debugPrint('🔄 Updating existing document: $documentType (ID: $existingDocId)');
        // Ensure we're updating with the correct loan_id
        documentData['loan_id'] = loanId;  // Re-confirm loan_id
        await _supabaseService.updateLoanDocument(existingDocId, documentData);
        debugPrint('✅ Document updated successfully with loan_id: $loanId');
      } else {
        // If no ID, insert as new (shouldn't happen, but handle it)
        debugPrint('⚠️ No document ID found, inserting as new');
        documentData['loan_id'] = loanId;  // Ensure loan_id is set
        await _supabaseService.saveLoanDocument(documentData);
        debugPrint('✅ Document created successfully with loan_id: $loanId');
      }
    } else {
      debugPrint('➕ Creating new document: $documentType');
      documentData['loan_id'] = loanId;  // Ensure loan_id is set
      await _supabaseService.saveLoanDocument(documentData);
      debugPrint('✅ Document created successfully with loan_id: $loanId');
    }
    
    // Verify the document was saved with correct loan_id
    try {
      final verifyDoc = await _supabaseService.getLoanDocuments(loanId);
      final savedDoc = verifyDoc.firstWhere(
        (doc) => doc['document_type'] == documentType,
        orElse: () => {},
      );
      if (savedDoc.isNotEmpty) {
        final savedLoanId = savedDoc['loan_id']?.toString() ?? '';
        if (savedLoanId == loanId) {
          debugPrint('✅ Verified: Document saved with correct loan_id: $loanId');
        } else {
          debugPrint('❌ ERROR: Document saved with WRONG loan_id!');
          debugPrint('   Expected: $loanId');
          debugPrint('   Got: $savedLoanId');
        }
      }
    } catch (e) {
      debugPrint('⚠️ Could not verify document: $e');
    }
    
    // Mark as uploaded
    setState(() {
      _uploadStatus[documentType] = true;
    });
  }
  
  String _formatNumber(dynamic value) {
    if (value == null) return '0';
    final num = double.tryParse(value.toString()) ?? 0;
    final numberStr = num.toStringAsFixed(0);
    
    // Indian numbering system: comma after first 3 digits from right, then every 2 digits
    if (numberStr.length <= 3) {
      return numberStr;
    }
    
    // Reverse the string to work from right to left
    final reversed = numberStr.split('').reversed.join();
    final parts = <String>[];
    
    // Take first 3 digits from right
    if (reversed.length >= 3) {
      parts.add(reversed.substring(0, 3));
      // Then take every 2 digits
      for (int i = 3; i < reversed.length; i += 2) {
        final end = (i + 2 < reversed.length) ? i + 2 : reversed.length;
        parts.add(reversed.substring(i, end));
      }
    } else {
      return numberStr;
    }
    
    // Reverse each part and then reverse the parts list, join with commas
    final formattedParts = parts.map((part) => part.split('').reversed.join()).toList();
    return formattedParts.reversed.join(',');
  }
  
  String _formatDate(dynamic dateString) {
    if (dateString == null) return 'Unknown';
    try {
      final date = DateTime.parse(dateString.toString());
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return 'Unknown';
    }
  }
  
  Future<void> _viewDocument(String documentUrl, String documentName) async {
    if (documentUrl.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Document URL is not available'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }
    
    try {
      final uri = Uri.parse(documentUrl);
      
      // Show a dialog with options to view or copy URL
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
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
                Text(
                  'Choose an action:',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: const Color(0xFFBDBDBD),
                  ),
                ),
                const SizedBox(height: 16),
                // View in browser button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      Navigator.pop(context);
                      if (await canLaunchUrl(uri)) {
                        await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                      } else {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text('Could not open document'),
                              backgroundColor: Colors.red.shade900,
                            ),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.open_in_browser),
                    label: const Text('View in Browser'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD4AF37),
                      foregroundColor: const Color(0xFFFFFFFF),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                // Copy URL button
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.pop(context);
                      // Copy URL to clipboard
                      await Clipboard.setData(ClipboardData(text: documentUrl));
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('URL copied to clipboard'),
                            backgroundColor: Colors.green.shade900,
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy URL'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFD4AF37),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'Cancel',
                  style: GoogleFonts.inter(
                    color: const Color(0xFFBDBDBD),
                  ),
                ),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      debugPrint('Error viewing document: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error opening document: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
  
  Future<void> _viewLocalFile(File file, String documentName) async {
    if (!await file.exists()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('File not found'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }
    
    try {
      // Convert local file path to file:// URI
      final uri = Uri.file(file.path);
      
      // Show a dialog with options to view or copy URL
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: const Color(0xFF1F1F1F),
            title: Text(
              documentName,
              style: GoogleFonts.inter(
                fontWeight: FontWeight.bold,
                color: const Color(0xFFFFFFFF),
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Choose an action:',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: const Color(0xFFBDBDBD),
                  ),
                ),
                const SizedBox(height: 16),
                // View in browser button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      Navigator.pop(context);
                      if (await canLaunchUrl(uri)) {
                        await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                      } else {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text('Could not open document'),
                              backgroundColor: Colors.red.shade900,
                            ),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.open_in_browser),
                    label: const Text('View in Browser'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD4AF37),
                      foregroundColor: const Color(0xFFFFFFFF),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                // Show file path button
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      // Show the file path
                      showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          backgroundColor: const Color(0xFF1F1F1F),
                          title: Text(
                            'File Path',
                            style: GoogleFonts.inter(
                              color: const Color(0xFFFFFFFF),
                            ),
                          ),
                          content: SelectableText(
                            file.path,
                            style: GoogleFonts.inter(
                              color: const Color(0xFFBDBDBD),
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: Text(
                                'Close',
                                style: GoogleFonts.inter(
                                  color: const Color(0xFFBDBDBD),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                    icon: const Icon(Icons.info_outline),
                    label: const Text('Show File Path'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFD4AF37),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'Cancel',
                  style: GoogleFonts.inter(
                    color: const Color(0xFFBDBDBD),
                  ),
                ),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      debugPrint('Error viewing document: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error opening document: $e'),
            backgroundColor: Colors.red.shade900,
          ),
        );
      }
    }
  }
}
