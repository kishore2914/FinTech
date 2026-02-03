import 'dart:io';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class InvoiceService {
  // Company details - can be configured
  static const String companyName = 'SAANVIQ';
  static const String companyAddress = '118/68, 5th St, Padmanabha Nagar, Adyar, Chennai, Tamil Nadu 600020';
  static const String companyWebsite = 'www.saanviq.com';
  static const String companyMobile = '1800 1234 678';
  static const String companyPhone = '1800 1234 678';
  static const String companyEmail = 'support@saanviq.com';
  static const String companyGSTIN = '33AAAAA0000A1Z5'; // Placeholder - update with actual GSTIN
  static const String companyState = '33-Tamil Nadu';
  
  // Bank details
  static const String bankName = 'AXIS BANK, CHENNAI';
  static const String bankAccountNo = '1234567890123456';
  static const String bankIFSC = 'UTIB0000123';
  static const String bankAccountHolder = 'SAANVIQ';
  
  // HSN/SAC codes
  static const String hsnCode = '7113'; // Gold jewelry HSN code
  static const double gstRate = 3.0; // 3% GST (1.5% CGST + 1.5% SGST)
  
  // Font for PDF (loaded once and cached)
  static pw.Font? _pdfFont;
  
  // Load font for PDF generation
  static Future<pw.Font> _loadFont() async {
    if (_pdfFont != null) {
      return _pdfFont!;
    }
    
    try {
      // Try loading Manrope font first (supports Unicode including rupee symbol)
      final fontData = await rootBundle.load('assets/fonts/Manrope-Regular.ttf');
      _pdfFont = pw.Font.ttf(fontData);
      debugPrint('✅ Loaded Manrope font for PDF generation');
      return _pdfFont!;
    } catch (e) {
      debugPrint('⚠️ Could not load Manrope font: $e');
      // Use default font (may not support rupee symbol, but will prevent errors)
      _pdfFont = pw.Font.courier();
      debugPrint('⚠️ Using default Courier font (rupee symbol may not display correctly)');
      return _pdfFont!;
    }
  }
  
  static Future<String?> generateAndSaveInvoice({
    required Map<String, dynamic> order,
    required String orderId,
    required String productName,
    required double totalAmount,
    String? productImageUrl,
    String? customerName,
    String? customerAddress,
    String? customerPhone,
    String? paymentMethod,
    bool isFinanceOrder = false,
  }) async {
    try {
      // Calculate GST and amounts
      final quantity = (order['quantity'] ?? 1).toDouble();
      final unitPrice = totalAmount / quantity;
      final taxableAmount = totalAmount / (1 + (gstRate / 100));
      final gstAmount = totalAmount - taxableAmount;
      final cgstAmount = gstAmount / 2;
      final sgstAmount = gstAmount / 2;
      final roundedTotal = totalAmount.roundToDouble();
      final roundOff = roundedTotal - totalAmount;
      
      // Load font for PDF
      final font = await _loadFont();
      
      // Create PDF document
      final pdf = pw.Document();
      
      // Add invoice page
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(30),
          theme: pw.ThemeData.withFont(
            base: font,
            bold: font,
            italic: font,
            boldItalic: font,
          ),
          build: (pw.Context context) {
            return [
              // Tax Invoice Title
              _buildTaxInvoiceTitle(),
              pw.SizedBox(height: 16),
              
              // Company Header
              _buildCompanyHeader(),
              pw.SizedBox(height: 16),
              
              // Bill To and Invoice Details
              _buildBillToAndInvoiceDetails(
                customerName: customerName,
                customerAddress: customerAddress,
                customerPhone: customerPhone,
                orderId: orderId,
                date: DateTime.now(),
              ),
              pw.SizedBox(height: 16),
              
              // Item Details Table
              _buildItemDetailsTable(
                productName: productName,
                quantity: quantity,
                unitPrice: unitPrice,
                gstAmount: gstAmount,
                totalAmount: totalAmount,
                isFinanceOrder: isFinanceOrder,
              ),
              pw.SizedBox(height: 16),
              
              // Tax Summary Table
              _buildTaxSummaryTable(
                taxableAmount: taxableAmount,
                cgstAmount: cgstAmount,
                sgstAmount: sgstAmount,
                totalTax: gstAmount,
              ),
              pw.SizedBox(height: 16),
              
              // Summary of Amounts
              _buildSummaryOfAmounts(
                subTotal: totalAmount,
                roundOff: roundOff,
                total: roundedTotal,
              ),
              pw.SizedBox(height: 12),
              
              // Amount in Words
              _buildAmountInWords(roundedTotal),
              pw.SizedBox(height: 12),
              
              // Payment Details
              _buildPaymentDetails(
                paymentMethod: paymentMethod ?? (isFinanceOrder ? 'Finance (Product Loan)' : 'Direct Payment'),
                received: roundedTotal,
                balance: 0.0,
              ),
              pw.SizedBox(height: 12),
              
              // Description
              if (isFinanceOrder)
                _buildDescription('Customer raised a loan and balance paid by ${paymentMethod ?? 'Finance'}.'),
              pw.SizedBox(height: 16),
              
              // Terms & Conditions
              _buildTermsAndConditions(),
              pw.SizedBox(height: 16),
              
              // Bank Details
              _buildBankDetails(),
              pw.SizedBox(height: 16),
              
              // Authorized Signatory
              _buildAuthorizedSignatory(),
              pw.SizedBox(height: 20),
              
              // Acknowledgement
              _buildAcknowledgement(
                orderId: orderId,
                date: DateTime.now(),
                amount: roundedTotal,
                customerName: customerName ?? 'Customer',
              ),
            ];
          },
        ),
      );
      
      // Get directory for saving
      Directory? directory;
      if (Platform.isAndroid) {
        // Request storage permission for Android
        final status = await Permission.storage.request();
        if (status.isGranted || status.isPermanentlyDenied) {
          // Try to get external storage directory
          try {
            directory = await getExternalStorageDirectory();
          } catch (e) {
            debugPrint('Error getting external storage: $e');
          }
        }
        
        // Fallback to application documents directory
        if (directory == null) {
          directory = await getApplicationDocumentsDirectory();
        }
      } else if (Platform.isIOS) {
        directory = await getApplicationDocumentsDirectory();
      } else {
        // For desktop platforms
        directory = await getApplicationDocumentsDirectory();
      }
      
      if (directory == null) {
        throw Exception('Could not access device storage');
      }
      
      // Create invoices folder if it doesn't exist
      final invoicesDir = Directory(path.join(directory.path, 'Invoices'));
      if (!await invoicesDir.exists()) {
        await invoicesDir.create(recursive: true);
      }
      
      // Generate file name
      final fileName = 'Invoice_${orderId}_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final filePath = path.join(invoicesDir.path, fileName);
      
      // Save PDF file
      final file = File(filePath);
      await file.writeAsBytes(await pdf.save());
      
      debugPrint('✅ Invoice saved successfully: $filePath');
      return filePath;
    } catch (e) {
      debugPrint('❌ Error generating invoice: $e');
      return null;
    }
  }
  
  // Format number with Indian numbering system
  static String _formatIndianNumber(double value) {
    final numStr = value.toStringAsFixed(2);
    if (numStr.length <= 3) {
      return numStr;
    }
    
    final parts = numStr.split('.');
    final integerPart = parts[0];
    final decimalPart = parts.length > 1 ? parts[1] : '00';
    
    // Reverse the string to work from right to left
    final reversed = integerPart.split('').reversed.join();
    final formattedParts = <String>[];
    
    // Take first 3 digits from right
    if (reversed.length >= 3) {
      formattedParts.add(reversed.substring(0, 3));
      // Then take every 2 digits
      for (int i = 3; i < reversed.length; i += 2) {
        final end = (i + 2 < reversed.length) ? i + 2 : reversed.length;
        formattedParts.add(reversed.substring(i, end));
      }
    } else {
      formattedParts.add(reversed);
    }
    
    // Reverse each part and then reverse the parts list, join with commas
    final formattedInteger = formattedParts.map((part) => part.split('').reversed.join()).toList().reversed.join(',');
    return '$formattedInteger.$decimalPart';
  }
  
  // Convert number to words (Indian numbering system)
  static String _numberToWords(double amount) {
    final rupees = amount.toInt();
    final paise = ((amount - rupees) * 100).toInt();
    
    String result = _convertToWords(rupees);
    if (paise > 0) {
      result += ' and ${_convertToWords(paise)} Paise';
    }
    result += ' only';
    return result;
  }
  
  static String _convertToWords(int number) {
    if (number == 0) return 'Zero';
    
    final ones = ['', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine', 'Ten',
      'Eleven', 'Twelve', 'Thirteen', 'Fourteen', 'Fifteen', 'Sixteen', 'Seventeen', 'Eighteen', 'Nineteen'];
    final tens = ['', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety'];
    
    if (number < 20) {
      return ones[number];
    }
    
    if (number < 100) {
      return '${tens[number ~/ 10]} ${ones[number % 10]}'.trim();
    }
    
    if (number < 1000) {
      final hundred = number ~/ 100;
      final remainder = number % 100;
      return '${ones[hundred]} Hundred${remainder > 0 ? ' ${_convertToWords(remainder)}' : ''}'.trim();
    }
    
    if (number < 100000) {
      final thousand = number ~/ 1000;
      final remainder = number % 1000;
      return '${_convertToWords(thousand)} Thousand${remainder > 0 ? ' ${_convertToWords(remainder)}' : ''}'.trim();
    }
    
    if (number < 10000000) {
      final lakh = number ~/ 100000;
      final remainder = number % 100000;
      return '${_convertToWords(lakh)} Lakh${remainder > 0 ? ' ${_convertToWords(remainder)}' : ''}'.trim();
    }
    
    final crore = number ~/ 10000000;
    final remainder = number % 10000000;
    return '${_convertToWords(crore)} Crore${remainder > 0 ? ' ${_convertToWords(remainder)}' : ''}'.trim();
  }
  
  static pw.Widget _buildTaxInvoiceTitle() {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          'Tax Invoice',
          style: pw.TextStyle(
            fontSize: 20,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.Text(
          'ORIGINAL FOR RECIPIENT',
          style: pw.TextStyle(
            fontSize: 10,
            color: PdfColors.grey700,
          ),
        ),
      ],
    );
  }
  
  static pw.Widget _buildCompanyHeader() {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        // Logo area (placeholder)
        pw.Container(
          width: 80,
          height: 80,
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey300),
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Center(
            child: pw.Text(
              'LOGO',
              style: pw.TextStyle(
                fontSize: 10,
                color: PdfColors.grey600,
              ),
            ),
          ),
        ),
        pw.SizedBox(width: 16),
        // Company details
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                companyName,
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                companyAddress,
                style: pw.TextStyle(fontSize: 10),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'Website: $companyWebsite',
                style: pw.TextStyle(fontSize: 10),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'Mobile: $companyMobile | Phone: $companyPhone',
                style: pw.TextStyle(fontSize: 10),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'Email: $companyEmail',
                style: pw.TextStyle(fontSize: 10),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'GSTIN: $companyGSTIN',
                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'State: $companyState',
                style: pw.TextStyle(fontSize: 10),
              ),
            ],
          ),
        ),
      ],
    );
  }
  
  static pw.Widget _buildBillToAndInvoiceDetails({
    required String? customerName,
    required String? customerAddress,
    required String? customerPhone,
    required String orderId,
    required DateTime date,
  }) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        // Bill To section
        pw.Expanded(
          child: pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Bill To:',
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 6),
                if (customerName != null)
                  pw.Text(
                    customerName,
                    style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
                  ),
                if (customerAddress != null) ...[
                  pw.SizedBox(height: 2),
                  pw.Text(
                    customerAddress,
                    style: pw.TextStyle(fontSize: 10),
                  ),
                ],
                if (customerPhone != null) ...[
                  pw.SizedBox(height: 2),
                  pw.Text(
                    customerPhone,
                    style: pw.TextStyle(fontSize: 10),
                  ),
                ],
              ],
            ),
          ),
        ),
        pw.SizedBox(width: 16),
        // Invoice details
        pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey300),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Invoice No:',
                style: pw.TextStyle(fontSize: 10),
              ),
              pw.Text(
                orderId,
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 6),
              pw.Text(
                'Date:',
                style: pw.TextStyle(fontSize: 10),
              ),
              pw.Text(
                '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              ),
            ],
          ),
        ),
      ],
    );
  }
  
  static pw.Widget _buildItemDetailsTable({
    required String productName,
    required double quantity,
    required double unitPrice,
    required double gstAmount,
    required double totalAmount,
    required bool isFinanceOrder,
  }) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.black, width: 0.5),
      columnWidths: {
        0: const pw.FlexColumnWidth(0.5),
        1: const pw.FlexColumnWidth(2.5),
        2: const pw.FlexColumnWidth(1.0),
        3: const pw.FlexColumnWidth(0.8),
        4: const pw.FlexColumnWidth(0.5),
        5: const pw.FlexColumnWidth(1.0),
        6: const pw.FlexColumnWidth(1.0),
        7: const pw.FlexColumnWidth(1.2),
      },
      children: [
        // Header row
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey200),
          children: [
            _buildTableCell('#', isHeader: true),
            _buildTableCell('Item name', isHeader: true),
            _buildTableCell('HSN/SAC', isHeader: true),
            _buildTableCell('Quantity', isHeader: true),
            _buildTableCell('Unit', isHeader: true),
            _buildTableCell('Price/Unit(₹)', isHeader: true, alignRight: true),
            _buildTableCell('GST(₹)', isHeader: true, alignRight: true),
            _buildTableCell('Amount(₹)', isHeader: true, alignRight: true),
          ],
        ),
        // Item row
        pw.TableRow(
          children: [
            _buildTableCell('1'),
            _buildTableCell(productName + (isFinanceOrder ? ' (Finance Order)' : '')),
            _buildTableCell(hsnCode),
            _buildTableCell(_formatIndianNumber(quantity)),
            _buildTableCell('Pcs'),
            _buildTableCell(_formatIndianNumber(unitPrice), alignRight: true),
            _buildTableCell(_formatIndianNumber(gstAmount), alignRight: true),
            _buildTableCell(_formatIndianNumber(totalAmount), alignRight: true),
          ],
        ),
        // Total row
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey100),
          children: [
            _buildTableCell(''),
            _buildTableCell('Total', isBold: true),
            _buildTableCell(''),
            _buildTableCell(_formatIndianNumber(quantity), isBold: true),
            _buildTableCell(''),
            _buildTableCell(''),
            _buildTableCell(_formatIndianNumber(gstAmount), isBold: true, alignRight: true),
            _buildTableCell(_formatIndianNumber(totalAmount), isBold: true, alignRight: true),
          ],
        ),
      ],
    );
  }
  
  static pw.Widget _buildTableCell(String text, {bool isHeader = false, bool isBold = false, bool alignRight = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(4),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: isHeader ? 9 : 9,
          fontWeight: (isHeader || isBold) ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
        textAlign: alignRight ? pw.TextAlign.right : pw.TextAlign.left,
      ),
    );
  }
  
  static pw.Widget _buildTaxSummaryTable({
    required double taxableAmount,
    required double cgstAmount,
    required double sgstAmount,
    required double totalTax,
  }) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.black, width: 0.5),
      columnWidths: {
        0: const pw.FlexColumnWidth(1.0),
        1: const pw.FlexColumnWidth(1.5),
        2: const pw.FlexColumnWidth(0.8),
        3: const pw.FlexColumnWidth(1.0),
        4: const pw.FlexColumnWidth(0.8),
        5: const pw.FlexColumnWidth(1.0),
        6: const pw.FlexColumnWidth(1.0),
      },
      children: [
        // Header row
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey200),
          children: [
            _buildTableCell('HSN/SAC', isHeader: true),
            _buildTableCell('Taxable amount (₹)', isHeader: true, alignRight: true),
            _buildTableCell('CGST', isHeader: true),
            _buildTableCell('Rate (%)', isHeader: true, alignRight: true),
            _buildTableCell('Amt (₹)', isHeader: true, alignRight: true),
            _buildTableCell('SGST', isHeader: true),
            _buildTableCell('Rate (%)', isHeader: true, alignRight: true),
            _buildTableCell('Amt (₹)', isHeader: true, alignRight: true),
            _buildTableCell('Total Tax (₹)', isHeader: true, alignRight: true),
          ],
        ),
        // Data row
        pw.TableRow(
          children: [
            _buildTableCell(hsnCode),
            _buildTableCell(_formatIndianNumber(taxableAmount), alignRight: true),
            _buildTableCell('CGST'),
            _buildTableCell('1.5', alignRight: true),
            _buildTableCell(_formatIndianNumber(cgstAmount), alignRight: true),
            _buildTableCell('SGST'),
            _buildTableCell('1.5', alignRight: true),
            _buildTableCell(_formatIndianNumber(sgstAmount), alignRight: true),
            _buildTableCell(_formatIndianNumber(totalTax), alignRight: true),
          ],
        ),
        // Total row
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey100),
          children: [
            _buildTableCell('TOTAL', isBold: true),
            _buildTableCell(_formatIndianNumber(taxableAmount), isBold: true, alignRight: true),
            _buildTableCell(''),
            _buildTableCell(''),
            _buildTableCell(_formatIndianNumber(cgstAmount), isBold: true, alignRight: true),
            _buildTableCell(''),
            _buildTableCell(''),
            _buildTableCell(_formatIndianNumber(sgstAmount), isBold: true, alignRight: true),
            _buildTableCell(_formatIndianNumber(totalTax), isBold: true, alignRight: true),
          ],
        ),
      ],
    );
  }
  
  static pw.Widget _buildSummaryOfAmounts({
    required double subTotal,
    required double roundOff,
    required double total,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black, width: 0.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: [
              pw.Text(
                'Sub Total:',
                style: pw.TextStyle(fontSize: 11),
              ),
              pw.SizedBox(width: 20),
              pw.Text(
                '₹${_formatIndianNumber(subTotal)}',
                style: pw.TextStyle(fontSize: 11),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: [
              pw.Text(
                'Round Off:',
                style: pw.TextStyle(fontSize: 11),
              ),
              pw.SizedBox(width: 20),
              pw.Text(
                '₹${_formatIndianNumber(roundOff)}',
                style: pw.TextStyle(fontSize: 11),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Divider(),
          pw.SizedBox(height: 4),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: [
              pw.Text(
                'Total:',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(width: 20),
              pw.Text(
                '₹${_formatIndianNumber(total)}',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
              ),
            ],
          ),
        ],
      ),
    );
  }
  
  static pw.Widget _buildAmountInWords(double amount) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black, width: 0.5),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Invoice Amount in Words:',
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: pw.Text(
              _numberToWords(amount),
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
  
  static pw.Widget _buildPaymentDetails({
    required String paymentMethod,
    required double received,
    required double balance,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black, width: 0.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Payment Mode:',
                style: pw.TextStyle(fontSize: 10),
              ),
              pw.Text(
                paymentMethod,
                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Received:',
                style: pw.TextStyle(fontSize: 10),
              ),
              pw.Text(
                '₹${_formatIndianNumber(received)}',
                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Balance:',
                style: pw.TextStyle(fontSize: 10),
              ),
              pw.Text(
                '₹${_formatIndianNumber(balance)}',
                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
              ),
            ],
          ),
        ],
      ),
    );
  }
  
  static pw.Widget _buildDescription(String description) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black, width: 0.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Description:',
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            description,
            style: pw.TextStyle(fontSize: 10),
          ),
        ],
      ),
    );
  }
  
  static pw.Widget _buildTermsAndConditions() {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black, width: 0.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Terms & Conditions:',
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            '1. Goods once sold cannot be taken back under any circumstances.',
            style: pw.TextStyle(fontSize: 9),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            '2. No refund or No Exchange allowed.',
            style: pw.TextStyle(fontSize: 9),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            '3. Any disputes, the jurisdiction will be at Chennai.',
            style: pw.TextStyle(fontSize: 9),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            '4. Cheques / DDs will be credited subject to the realization.',
            style: pw.TextStyle(fontSize: 9),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            '5. Advantages: Gold / Silver with UHID – BIS Hall Mark.',
            style: pw.TextStyle(fontSize: 9),
          ),
        ],
      ),
    );
  }
  
  static pw.Widget _buildBankDetails() {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black, width: 0.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Bank Details:',
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Name: $bankName',
            style: pw.TextStyle(fontSize: 9),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Account No.: $bankAccountNo',
            style: pw.TextStyle(fontSize: 9),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'IFSC code: $bankIFSC',
            style: pw.TextStyle(fontSize: 9),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Account holder\'s name: $bankAccountHolder',
            style: pw.TextStyle(fontSize: 9),
          ),
        ],
      ),
    );
  }
  
  static pw.Widget _buildAuthorizedSignatory() {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black, width: 0.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Text(
            'For $companyName:',
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            '________________________',
            style: pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Authorized Signatory',
            style: pw.TextStyle(fontSize: 9),
          ),
        ],
      ),
    );
  }
  
  static pw.Widget _buildAcknowledgement({
    required String orderId,
    required DateTime date,
    required double amount,
    required String customerName,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black, width: 0.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Acknowledgement',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      companyName,
                      style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Phone: $companyPhone',
                      style: pw.TextStyle(fontSize: 8),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Email: $companyEmail',
                      style: pw.TextStyle(fontSize: 8),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'GSTIN: $companyGSTIN',
                      style: pw.TextStyle(fontSize: 8),
                    ),
                  ],
                ),
              ),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Invoice No.: $orderId',
                      style: pw.TextStyle(fontSize: 8),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Invoice date: ${date.day.toString().padLeft(2, '0')}-${date.month.toString().padLeft(2, '0')}-${date.year}',
                      style: pw.TextStyle(fontSize: 8),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Invoice Amount: ₹${_formatIndianNumber(amount)}',
                      style: pw.TextStyle(fontSize: 8),
                    ),
                  ],
                ),
              ),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Party Details:',
                      style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      customerName,
                      style: pw.TextStyle(fontSize: 8),
                    ),
                    pw.SizedBox(height: 8),
                    pw.Text(
                      'Receiver\'s Seal & Sign:',
                      style: pw.TextStyle(fontSize: 8),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
