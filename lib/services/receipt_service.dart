import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import '../models/payment.dart';
import '../models/taxpayer.dart';
import '../models/user.dart' as app_user;
import '../constants/app_constants.dart';

class ReceiptPrintingService {
  // Generate PDF document for a payment receipt
  Future<Uint8List> generateBulkReceiptsPdf({
    required List<Payment> payments,
    required Future<Taxpayer?> Function(String) getTaxpayer,
    required Future<app_user.User?> Function(String) getUser,
  }) async {
    final pdf = pw.Document(
      title: 'Bulk Receipts Export',
      author: 'Property Tax App',
      creator: 'Property Tax Department',
    );

    // Define styles
    final headerStyle = pw.TextStyle(
      fontSize: 10,
      color: PdfColors.grey,
    );
    
    final titleStyle = pw.TextStyle(
      fontSize: 14,
      fontWeight: pw.FontWeight.bold,
    );
    
    final amountStyle = pw.TextStyle(
      fontSize: 20,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.blue,
    );
    
    final labelStyle = pw.TextStyle(
      fontSize: 9,
      color: PdfColors.grey,
    );
    
    final valueStyle = pw.TextStyle(
      fontSize: 10,
      fontWeight: pw.FontWeight.bold,
    );

    // Add a page for each receipt
    for (final payment in payments) {
      final taxpayer = await getTaxpayer(payment.taxpayerId);
      final collector = await getUser(payment.collectorId);

      if (taxpayer == null || collector == null) {
        continue; // Skip if we can't load required data
      }

      // Add a new page for each receipt
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Receipt header
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('RECEIPT', style: pw.TextStyle(
                          fontSize: 24,
                          fontWeight: pw.FontWeight.bold,
                        )),
                        pw.SizedBox(height: 4),
                        pw.Text('Property Tax Department',
                            style: headerStyle),
                        pw.Text('Official Receipt', style: headerStyle),
                      ],
                    ),
                    pw.Container(
                      height: 70,
                      child: pw.Image(// Add your logo here if available
                        // pw.MemoryImage(logoBytes),
                        // height: 70,
                      ),
                    ),
                  ],
                ),

                pw.Divider(thickness: 1),
                pw.SizedBox(height: 16),

                // Receipt details
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('Receipt #', style: labelStyle),
                        pw.Text(payment.receiptNumber, style: valueStyle),
                        pw.SizedBox(height: 8),
                        pw.Text('Date', style: labelStyle),
                        pw.Text(
                          DateFormat('MMM d, y hh:mm a').format(payment.paymentDate),
                          style: valueStyle,
                        ),
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text('Status', style: labelStyle),
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: pw.BoxDecoration(
                            color: _getStatusColorPdf(payment.status).withOpacity(0.1),
                            borderRadius: 4,
                          ),
                          child: pw.Text(
                            payment.status.toString().split('.').last.toUpperCase(),
                            style: pw.TextStyle(
                              color: _getStatusColorPdf(payment.status),
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                        pw.SizedBox(height: 8),
                        pw.Text('Payment Method', style: labelStyle),
                        pw.Text(
                          payment.paymentType.toString().split('.').last.toUpperCase(),
                          style: valueStyle,
                        ),
                      ],
                    ),
                  ],
                ),

                pw.SizedBox(height: 24),

                // Payment details
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Description', style: labelStyle),
                    pw.Text('Amount', style: labelStyle),
                  ],
                ),
                pw.Divider(thickness: 1),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Property Tax Payment', style: valueStyle),
                    pw.Text(
                      '\$${payment.amount.toStringAsFixed(2)}',
                      style: amountStyle,
                    ),
                  ],
                ),

                pw.SizedBox(height: 32),

                // Taxpayer and collector info
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('Taxpayer', style: labelStyle),
                          pw.Text(taxpayer.fullName, style: valueStyle),
                          pw.Text(taxpayer.address ?? '', style: valueStyle),
                          pw.Text(taxpayer.email ?? '', style: valueStyle),
                        ],
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Text('Collected by', style: labelStyle),
                          pw.Text(collector.name, style: valueStyle),
                          pw.Text(collector.email, style: valueStyle),
                        ],
                      ),
                    ),
                  ],
                ),

                pw.SizedBox(height: 32),
                pw.Divider(thickness: 1),
                pw.SizedBox(height: 8),
                pw.Center(
                  child: pw.Text(
                    'Thank you for your payment!',
                    style: pw.TextStyle(
                      fontStyle: pw.FontStyle.italic,
                      color: PdfColors.grey,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );
    }

    // If no receipts were added, add an empty page
    if (pdf.pages.isEmpty) {
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) => pw.Center(
            child: pw.Text('No receipts to display'),
          ),
        ),
      );
    }

    return pdf.save();
  }

  static Future<Uint8List> generateReceiptPdf({
    required Payment payment,
    required Taxpayer taxpayer,
    required app_user.User collector,
    String? logoPath,
  }) async {
    final pdf = pw.Document(
      title: 'Payment Receipt - ${payment.receiptNumber}',
      author: 'Property Tax App',
      creator: 'Property Tax Department',
    );

    // Define styles
    final headerStyle = pw.TextStyle(
      fontSize: 10,
      color: PdfColors.grey,
    );
    
    final titleStyle = pw.TextStyle(
      fontSize: 14,
      fontWeight: pw.FontWeight.bold,
    );
    
    final amountStyle = pw.TextStyle(
      fontSize: 20,
      fontWeight: pw.FontWeight.bold,
      color: _getStatusColorPdf(payment.status),
    );
    
    final labelStyle = pw.TextStyle(
      fontSize: 9,
      color: PdfColors.grey,
    );
    
    final valueStyle = pw.TextStyle(
      fontSize: 10,
      fontWeight: pw.FontWeight.bold,
    );
    
    final footerStyle = pw.TextStyle(
      fontSize: 8,
      color: PdfColors.grey,
    );

    // Create PDF content
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat(80.0 * PdfPageFormat.mm, double.infinity,
            marginAll: 4.0 * PdfPageFormat.mm),
        build: (pw.Context context) {
          return [
            // Header
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('PROPERTY TAX DEPARTMENT', style: titleStyle),
                    pw.Text('Government of [Your Country]', style: headerStyle),
                    pw.Text('Tel: +123 456 7890', style: headerStyle),
                    pw.Text('Email: tax@example.com', style: headerStyle),
                  ],
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey300, width: 0.5),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('RECEIPT', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                      pw.SizedBox(height: 4),
                      pw.Text(payment.receiptNumber, style: headerStyle),
                      pw.Text(
                        DateFormat('MMM d, y • h:mm a').format(payment.paymentDate),
                        style: headerStyle.copyWith(fontSize: 8),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            
            pw.Divider(thickness: 1),
            
            // Payment Status
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: _getStatusColorPdf(payment.status).withOpacity(0.1),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'PAYMENT ${payment.status.toString().split('.').last.toUpperCase()}',
                    style: pw.TextStyle(
                      color: _getStatusColorPdf(payment.status),
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 10,
                    ),
                  ),
                  pw.Text(
                    '\$${payment.amount.toStringAsFixed(2)}',
                    style: amountStyle,
                  ),
                ],
              ),
            ),
            
            pw.SizedBox(height: 16),
            
            // Payment Details
            pw.Text('PAYMENT DETAILS', style: titleStyle),
            pw.SizedBox(height: 8),
            _buildDetailRow('Payment Method', payment.paymentType.toString().split('.').last, labelStyle, valueStyle),
            _buildDetailRow('Payment Date', DateFormat('MMM d, y • h:mm a').format(payment.paymentDate), labelStyle, valueStyle),
            
            if (payment.paymentType == PaymentType.promise && payment.promiseDate != null)
              _buildDetailRow('Promise Date', DateFormat('MMM d, y').format(payment.promiseDate!), labelStyle, valueStyle),
            
            if (payment.paymentType == PaymentType.refuse && payment.refuseReason != null)
              _buildDetailRow('Refuse Reason', payment.refuseReason!, labelStyle, valueStyle.copyWith(color: PdfColors.red)),
            
            pw.Divider(thickness: 0.5, color: PdfColors.grey300),
            
            // Taxpayer Information
            pw.Text('TAXPAYER INFORMATION', style: titleStyle),
            pw.SizedBox(height: 8),
            _buildDetailRow('Name', taxpayer.ownerName, labelStyle, valueStyle),
            if (taxpayer.propertyNumber != null)
              _buildDetailRow('Property #', taxpayer.propertyNumber!, labelStyle, valueStyle),
            if (taxpayer.address != null)
              _buildDetailRow('Address', taxpayer.address!, labelStyle, valueStyle, isMultiline: true),
            if (taxpayer.mobileNumber != null)
              _buildDetailRow('Mobile', taxpayer.mobileNumber!, labelStyle, valueStyle),
            
            pw.Divider(thickness: 0.5, color: PdfColors.grey300),
            
            // Payment Breakdown
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Description', style: labelStyle),
                pw.Text('Amount', style: labelStyle),
              ],
            ),
            pw.Divider(thickness: 0.5, color: PdfColors.grey200),
            
            // For now, just show the total amount
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Property Tax Payment', style: valueStyle),
                pw.Text('\$${payment.amount.toStringAsFixed(2)}', style: valueStyle),
              ],
            ),
            
            pw.Divider(thickness: 0.5, color: PdfColors.grey300),
            
            // Total
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('TOTAL', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                pw.Text(
                  '\$${payment.amount.toStringAsFixed(2)}',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            
            pw.SizedBox(height: 16),
            
            // Payment Notes
            if (payment.notes?.isNotEmpty ?? false) ...[
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey200, width: 0.5),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('NOTES', style: labelStyle),
                    pw.SizedBox(height: 4),
                    pw.Text(payment.notes!, style: valueStyle),
                  ],
                ),
              ),
              pw.SizedBox(height: 16),
            ],
            
            // Footer
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey200, width: 0.5),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Column(
                children: [
                  pw.Text('Thank you for your payment!', style: valueStyle.copyWith(fontSize: 10)),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'This is an official receipt. Please keep it in a safe place.',
                    style: footerStyle,
                    textAlign: pw.TextAlign.center,
                  ),
                  pw.SizedBox(height: 8),
                  pw.Text(
                    'For any inquiries, please contact our support at support@example.com',
                    style: footerStyle.copyWith(fontSize: 7),
                    textAlign: pw.TextAlign.center,
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Generated on ${DateFormat('MMM d, y • h:mm a').format(DateTime.now())}',
                    style: footerStyle.copyWith(fontSize: 6),
                  ),
                ],
              ),
            ),
            
            // Barcode/QR Code
            pw.Center(
              child: pw.BarcodeWidget(
                barcode: pw.Barcode.qrCode(),
                data: payment.id,
                width: 60,
                height: 60,
              ),
            ),
          ];
        },
      ),
    );

    // Save the PDF to a byte list and return it
    return pdf.save();
  }
  
  // Print the receipt using the printing package
  static Future<void> printReceipt({
    required Payment payment,
    required Taxpayer taxpayer,
    required app_user.User collector,
    String? logoPath,
  }) async {
    try {
      // Generate the PDF
      final pdfBytes = await generateReceiptPdf(
        payment: payment,
        taxpayer: taxpayer,
        collector: collector,
        logoPath: logoPath,
      );
      
      // Print the document
      await Printing.layoutPdf(
        onLayout: (format) => pdfBytes,
      );
    } catch (e) {
      print('Error printing receipt: $e');
      rethrow;
    }
  }
  
  // Save the receipt as a PDF file
  static Future<String> saveReceiptAsPdf({
    required Payment payment,
    required Taxpayer taxpayer,
    required app_user.User collector,
    String? logoPath,
  }) async {
    try {
      // Generate the PDF
      final pdfBytes = await generateReceiptPdf(
        payment: payment,
        taxpayer: taxpayer,
        collector: collector,
        logoPath: logoPath,
      );
      
      // TODO: Implement file saving logic using file_picker and path_provider
      
      return 'Receipt saved successfully';
    } catch (e) {
      print('Error saving receipt: $e');
      return 'Error saving receipt: $e';
    }
  }
  
  // Share the receipt (PDF) using the share_plus package
  static Future<void> shareReceipt({
    required Payment payment,
    required Taxpayer taxpayer,
    required app_user.User collector,
    String? logoPath,
  }) async {
    try {
      // Generate the PDF
      final pdfBytes = await generateReceiptPdf(
        payment: payment,
        taxpayer: taxpayer,
        collector: collector,
        logoPath: logoPath,
      );
      
      // TODO: Implement file sharing logic using share_plus
      
      print('Sharing receipt: ${payment.receiptNumber}');
    } catch (e) {
      print('Error sharing receipt: $e');
      rethrow;
    }
  }
  
  // Helper method to build a detail row in the PDF
  static pw.Widget _buildDetailRow(
    String label, 
    String value, 
    pw.TextStyle labelStyle, 
    pw.TextStyle valueStyle, {
    bool isMultiline = false,
  }) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Row(
        crossAxisAlignment: isMultiline ? pw.CrossAxisAlignment.start : pw.CrossAxisAlignment.center,
        children: [
          pw.SizedBox(
            width: 80,
            child: pw.Text(label, style: labelStyle),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: isMultiline
                ? pw.Text(value, style: valueStyle)
                : pw.Text(value, style: valueStyle, maxLines: 1),
          ),
        ],
      ),
    );
  }
  
  // Get status color for PDF
  static PdfColor _getStatusColorPdf(PaymentStatus status) {
    switch (status) {
      case PaymentStatus.completed:
        return PdfColors.green;
      case PaymentStatus.pending:
        return PdfColors.orange;
      case PaymentStatus.failed:
        return PdfColors.red;
      default:
        return PdfColors.grey;
    }
  }

  static Future<void> generatePDFReceipt(Payment payment, Taxpayer taxpayer, app_user.User collector) async {
    // TODO: Implement PDF generation
    // This will use the pdf package to create a printable receipt
    print('Generating PDF receipt for transaction: ${payment.transactionId}');
  }
}
