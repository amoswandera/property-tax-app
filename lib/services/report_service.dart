import 'dart:io';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import 'package:property_tax_app/models/payment.dart';

class ReportService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<Map<String, dynamic>> generateReport({
    required DateTime startDate,
    required DateTime endDate,
    required String reportType,
    String? userId,
    String? userRole,
  }) async {
    try {
      // Base query with date range
      Query query = _firestore
          .collection('payments')
          .where('paymentDate', isGreaterThanOrEqualTo: startDate)
          .where('paymentDate', isLessThanOrEqualTo: endDate)
          .orderBy('paymentDate', descending: true);

      // Apply role-based filtering
      if (userRole == 'collector' && userId != null) {
        query = query.where('collectedBy', isEqualTo: userId);
      }

      final snapshot = await query.get();
      final payments = snapshot.docs
          .map((doc) => Payment.fromMap(doc.data() as Map<String, dynamic>..['id'] = doc.id))
          .toList();

      // Generate summary statistics
      final completedPayments = payments.where((p) => p.status == PaymentStatus.completed).toList();
      final totalRevenue = completedPayments.fold(0.0, (sum, p) => sum + p.amount);
      final totalPayments = payments.length;
      final avgPayment = completedPayments.isNotEmpty ? totalRevenue / completedPayments.length : 0;

      // Prepare chart data (group by date)
      final chartData = _prepareChartData(completedPayments);

      return {
        'summary': {
          'totalRevenue': totalRevenue,
          'totalPayments': totalPayments,
          'completedPayments': completedPayments.length,
          'pendingPayments': payments.where((p) => p.status == PaymentStatus.pending).length,
          'avgPayment': avgPayment,
          'startDate': startDate,
          'endDate': endDate,
        },
        'chartData': chartData,
        'payments': payments,
      };
    } catch (e) {
      throw Exception('Failed to generate report: $e');
    }
  }

  List<Map<String, dynamic>> _prepareChartData(List<Payment> payments) {
    final Map<String, double> dailyTotals = {};
    final dateFormat = DateFormat('MMM dd');

    for (var payment in payments) {
      final date = dateFormat.format(payment.paymentDate);
      dailyTotals.update(
        date,
        (value) => value + payment.amount,
        ifAbsent: () => payment.amount,
      );
    }

    return dailyTotals.entries
        .map((e) => {'date': e.key, 'amount': e.value})
        .toList()
      ..sort((a, b) => a['date'].compareTo(b['date']));
  }

  Future<String> exportReport({
    required Map<String, dynamic> reportData,
    required String reportType,
    String format = 'pdf',
  }) async {
    if (format == 'pdf') {
      return await _exportToPdf(reportData, reportType);
    } else {
      return await _exportToExcel(reportData, reportType);
    }
  }

  Future<String> _exportToPdf(
      Map<String, dynamic> reportData, String reportType) async {
    final pdf = pw.Document();
    final theme = pw.ThemeData.withFont(
      base: await PdfGoogleFonts.openSansRegular(),
      bold: await PdfGoogleFonts.openSansBold(),
    );

    pdf.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text('Payment Report - ${_formatDate(DateTime.now())}'),
          ),
          pw.SizedBox(height: 20),
          _buildPdfSummary(reportData['summary'], context),
          pw.SizedBox(height: 20),
          _buildPdfPaymentsTable(reportData['payments'], context),
        ],
      ),
    );

    // Save the PDF file
    final output = await getTemporaryDirectory();
    final file = File('${output.path}/payment_report_${DateTime.now().millisecondsSinceEpoch}.pdf');
    await file.writeAsBytes(await pdf.save());

    return file.path;
  }

  pw.Widget _buildPdfSummary(
      Map<String, dynamic> summary, pw.Context context) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(15),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: pw.BorderRadius.circular(5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Summary',
            style: pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _buildPdfSummaryItem('Total Revenue',
                  '\$${summary['totalRevenue']?.toStringAsFixed(2) ?? '0.00'}'),
              _buildPdfSummaryItem('Total Payments',
                  '${summary['totalPayments'] ?? 0}'),
              _buildPdfSummaryItem('Avg. Payment',
                  '\$${summary['avgPayment']?.toStringAsFixed(2) ?? '0.00'}'),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _buildPdfSummaryItem(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(
            fontSize: 10,
            color: PdfColors.grey600,
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          value,
          style: const pw.TextStyle(fontSize: 14),
        ),
      ],
    );
  }

  pw.Widget _buildPdfPaymentsTable(
      List<dynamic> payments, pw.Context context) {
    final headers = ['Date', 'Receipt #', 'Taxpayer', 'Amount', 'Status'];
    
    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: payments.map((p) => [
            _formatDate(p.paymentDate),
            p.receiptNumber,
            p.taxpayerName ?? 'N/A',
            '\$${p.amount.toStringAsFixed(2)}',
            p.status.toString().split('.').last,
          ]).toList(),
      border: pw.TableBorder.all(color: PdfColors.grey300),
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
      cellHeight: 30,
      cellStyle: const pw.TextStyle(fontSize: 10),
      cellAlignments: {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.center,
        2: pw.Alignment.centerLeft,
        3: pw.Alignment.centerRight,
        4: pw.Alignment.center,
      },
    );
  }

  Future<String> _exportToExcel(
      Map<String, dynamic> reportData, String reportType) async {
    final excel = Excel.createExcel();
    final sheet = excel['Payments'];

    // Add headers
    sheet.appendRow([
      'Date',
      'Receipt #',
      'Taxpayer',
      'Amount',
      'Status',
      'Payment Type',
      'Collected By'
    ]);

    // Style headers
    final headerStyle = CellStyle(
      backgroundColorHex: "#E0E0E0",
      bold: true,
    );
    
    for (var i = 0; i < 7; i++) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0))
          .cellStyle = headerStyle;
    }

    // Add data rows
    for (var i = 0; i < reportData['payments'].length; i++) {
      final payment = reportData['payments'][i];
      sheet.appendRow([
        _formatDate(payment.paymentDate),
        payment.receiptNumber,
        payment.taxpayerName ?? 'N/A',
        payment.amount,
        payment.status.toString().split('.').last,
        payment.paymentType.toString().split('.').last,
        payment.collectedBy ?? 'N/A',
      ]);
    }

    // Auto-size columns
    for (var i = 0; i < 7; i++) {
      sheet.setColAutoFit(i);
    }

    // Save the Excel file
    final output = await getTemporaryDirectory();
    final filePath =
        '${output.path}/payment_report_${DateTime.now().millisecondsSinceEpoch}.xlsx';
    final file = File(filePath);
    await file.writeAsBytes(excel.encode()!);

    return filePath;
  }

  String _formatDate(DateTime date) {
    return DateFormat('yyyy-MM-dd').format(date);
  }
}
