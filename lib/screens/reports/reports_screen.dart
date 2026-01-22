import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:property_tax_app/providers/auth_provider.dart';
import 'package:property_tax_app/services/report_service.dart';
import 'package:property_tax_app/models/payment.dart';
import 'package:property_tax_app/constants/app_colors.dart';

class ReportsScreen extends StatefulWidget {
  static const String routeName = '/reports';

  const ReportsScreen({Key? key}) : super(key: key);

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final ReportService _reportService = ReportService();
  bool _isLoading = true;
  DateTimeRange? _dateRange;
  String _selectedReportType = 'summary';
  List<Payment> _payments = [];
  Map<String, dynamic> _reportData = {};

  @override
  void initState() {
    super.initState();
    // Set default date range to last 30 days
    final now = DateTime.now();
    _dateRange = DateTimeRange(
      start: now.subtract(const Duration(days: 30)),
      end: now,
    );
    _loadReportData();
  }

  Future<void> _loadReportData() async {
    if (_dateRange == null) return;

    setState(() => _isLoading = true);
    
    try {
      final user = Provider.of<AuthProvider>(context, listen: false).user;
      final reportData = await _reportService.generateReport(
        startDate: _dateRange!.start,
        endDate: _dateRange!.end,
        reportType: _selectedReportType,
        userId: user?.id,
        userRole: user?.role,
      );
      
      setState(() {
        _reportData = reportData;
        _payments = reportData['payments'] ?? [];
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading report: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _selectDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: _dateRange,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (picked != null) {
      setState(() {
        _dateRange = picked;
      });
      _loadReportData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Advanced Reports'),
        actions: [
          IconButton(
            icon: const Icon(Icons.download),
            onPressed: _exportReport,
            tooltip: 'Export Report',
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildFilters(),
          const SizedBox(height: 24),
          _buildSummaryCards(),
          const SizedBox(height: 24),
          _buildCharts(),
          const SizedBox(height: 24),
          _buildPaymentList(),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Report Filters',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _selectDateRange,
                    icon: const Icon(Icons.calendar_today),
                    label: Text(
                      _dateRange != null
                          ? '${_dateRange!.start.toString().split(' ')[0]} to ${_dateRange!.end.toString().split(' ')[0]}'
                          : 'Select Date Range',
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _selectedReportType,
                    decoration: const InputDecoration(
                      labelText: 'Report Type',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'summary',
                        child: Text('Summary Report'),
                      ),
                      DropdownMenuItem(
                        value: 'detailed',
                        child: Text('Detailed Report'),
                      ),
                      DropdownMenuItem(
                        value: 'taxpayer',
                        child: Text('Taxpayer Report'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedReportType = value);
                        _loadReportData();
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCards() {
    final stats = _reportData['summary'] ?? {};
    
    return Row(
      children: [
        _buildSummaryCard(
          'Total Revenue',
          '\$${stats['totalRevenue']?.toStringAsFixed(2) ?? '0.00'}',
          Icons.attach_money,
          AppColors.primary,
        ),
        const SizedBox(width: 16),
        _buildSummaryCard(
          'Total Payments',
          '${stats['totalPayments'] ?? 0}',
          Icons.receipt,
          Colors.green,
        ),
        const SizedBox(width: 16),
        _buildSummaryCard(
          'Avg. Payment',
          '\$${stats['avgPayment']?.toStringAsFixed(2) ?? '0.00'}',
          Icons.bar_chart,
          Colors.blue,
        ),
      ],
    );
  }

  Widget _buildSummaryCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.grey,
                    ),
                  ),
                  Icon(icon, color: color, size: 20),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCharts() {
    final paymentData = _reportData['chartData'] ?? [];
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Payment Trends',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 300,
              child: SfCartesianChart(
                primaryXAxis: CategoryAxis(
                  title: AxisTitle(text: 'Date'),
                ),
                primaryYAxis: NumericAxis(
                  title: AxisTitle(text: 'Amount (\$)'),
                ),
                series: <CartesianSeries>[
                  LineSeries<Map<String, dynamic>, String>(
                    dataSource: paymentData,
                    xValueMapper: (data, _) => data['date'],
                    yValueMapper: (data, _) => data['amount'],
                    name: 'Payments',
                    dataLabelSettings: const DataLabelSettings(isVisible: true),
                  ),
                ],
                tooltipBehavior: TooltipBehavior(enable: true),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentList() {
    if (_payments.isEmpty) {
      return const Center(
        child: Text('No payment data available'),
      );
    }

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Text(
              'Recent Payments',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Date')),
                DataColumn(label: Text('Receipt #')),
                DataColumn(label: Text('Taxpayer')),
                DataColumn(label: Text('Amount'), numeric: true),
                DataColumn(label: Text('Status')),
              ],
              rows: _payments.take(10).map((payment) => DataRow(
                cells: [
                  DataCell(Text(
                    '${payment.paymentDate.day}/${payment.paymentDate.month}/${payment.paymentDate.year}'
                  )),
                  DataCell(Text(payment.receiptNumber)),
                  DataCell(Text(payment.taxpayerName ?? 'N/A')),
                  DataCell(Text('\$${payment.amount.toStringAsFixed(2)}')),
                  DataCell(
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _getStatusColor(payment.status).withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _getStatusText(payment.status),
                        style: TextStyle(
                          color: _getStatusColor(payment.status),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ],
              )).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _exportReport() async {
    try {
      final result = await _reportService.exportReport(
        reportData: _reportData,
        reportType: _selectedReportType,
        format: 'pdf', // or 'excel'
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Report exported to: $result')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error exporting report: $e')),
        );
      }
    }
  }

  Color _getStatusColor(PaymentStatus status) {
    switch (status) {
      case PaymentStatus.completed:
        return Colors.green;
      case PaymentStatus.pending:
        return Colors.orange;
      case PaymentStatus.failed:
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _getStatusText(PaymentStatus status) {
    return status.toString().split('.').last.toUpperCase();
  }
}
