import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../auth/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../services/promise_reminder_service.dart';
import '../../models/payment.dart';
import '../../models/taxpayer.dart';
import '../../widgets/promise_card.dart';

class PromiseTrackingScreen extends StatefulWidget {
  const PromiseTrackingScreen({super.key});

  @override
  State<PromiseTrackingScreen> createState() => _PromiseTrackingScreenState();
}

class _PromiseTrackingScreenState extends State<PromiseTrackingScreen> with TickerProviderStateMixin {
  final FirestoreService _firestoreService = FirestoreService();
  final PromiseReminderService _reminderService = PromiseReminderService();
  
  late TabController _tabController;
  List<Payment> _overduePromises = [];
  List<Payment> _upcomingPromises = [];
  bool _isLoading = true;
  Map<String, Taxpayer> _taxpayers = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadPromiseData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadPromiseData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      String? districtId;

      if (authProvider.isCollector()) {
        districtId = authProvider.getDistrictId();
      } else if (authProvider.isAdmin()) {
        districtId = authProvider.getDistrictId();
      }

      if (districtId == null && authProvider.isCollector()) {
        throw Exception('No district assigned');
      }

      // Load overdue and upcoming promises
      final overduePromises = districtId != null 
          ? await _reminderService.getOverduePromises(districtId)
          : <Payment>[];
      
      final upcomingPromises = districtId != null
          ? await _reminderService.getUpcomingPromises(districtId)
          : <Payment>[];

      // Load taxpayer details for all promises
      final allPromises = [...overduePromises, ...upcomingPromises];
      final taxpayerIds = allPromises.map((p) => p.taxpayerId).toSet();
      
      final Map<String, Taxpayer> taxpayers = {};
      for (final taxpayerId in taxpayerIds) {
        final taxpayer = await _firestoreService.getTaxpayer(taxpayerId);
        if (taxpayer != null) {
          taxpayers[taxpayerId] = taxpayer;
        }
      }

      setState(() {
        _overduePromises = overduePromises;
        _upcomingPromises = upcomingPromises;
        _taxpayers = taxpayers;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error loading promise data: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  int _calculateDaysOverdue(String? promiseDate) {
    if (promiseDate == null || promiseDate.isEmpty) return 0;
    
    try {
      final promise = DateTime.parse(promiseDate);
      final now = DateTime.now();
      final difference = now.difference(promise);
      return difference.inDays;
    } catch (e) {
      return 0;
    }
  }

  int _calculateDaysUntilDue(String? promiseDate) {
    if (promiseDate == null || promiseDate.isEmpty) return 0;
    
    try {
      final promise = DateTime.parse(promiseDate);
      final now = DateTime.now();
      final difference = promise.difference(now);
      return difference.inDays;
    } catch (e) {
      return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Promise Tracking'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(
              icon: Icon(Icons.warning, color: Colors.red),
              text: 'Overdue',
            ),
            Tab(
              icon: Icon(Icons.schedule, color: Colors.orange),
              text: 'Upcoming',
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadPromiseData,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildOverduePromisesTab(),
                _buildUpcomingPromisesTab(),
              ],
            ),
    );
  }

  Widget _buildOverduePromisesTab() {
    if (_overduePromises.isEmpty) {
      return _buildEmptyState(
        icon: Icons.check_circle,
        title: 'No Overdue Promises',
        subtitle: 'All promise payments are up to date!',
        color: Colors.green,
      );
    }

    return Column(
      children: [
        // Summary Card
        Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.red.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.red.shade200),
          ),
          child: Row(
            children: [
              Icon(Icons.warning, color: Colors.red.shade700, size: 32),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_overduePromises.length} Overdue Promises',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.red.shade700,
                      ),
                    ),
                    Text(
                      'Follow up required immediately',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.red.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        
        // Overdue Promises List
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _overduePromises.length,
            itemBuilder: (context, index) {
              final payment = _overduePromises[index];
              final taxpayer = _taxpayers[payment.taxpayerId];
              final daysOverdue = _calculateDaysOverdue(payment.promiseDate);
              
              return PromiseCard(
                payment: payment,
                taxpayer: taxpayer,
                daysOverdue: daysOverdue,
                isOverdue: true,
                onTap: () => _showPromiseDetails(payment, taxpayer),
                onFollowUp: () => _recordFollowUp(payment, taxpayer),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildUpcomingPromisesTab() {
    if (_upcomingPromises.isEmpty) {
      return _buildEmptyState(
        icon: Icons.event_available,
        title: 'No Upcoming Promises',
        subtitle: 'No promise payments scheduled for the next 7 days',
        color: Colors.blue,
      );
    }

    return Column(
      children: [
        // Summary Card
        Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.orange.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.orange.shade200),
          ),
          child: Row(
            children: [
              Icon(Icons.schedule, color: Colors.orange.shade700, size: 32),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_upcomingPromises.length} Upcoming Promises',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.orange.shade700,
                      ),
                    ),
                    Text(
                      'Next 7 days',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.orange.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        
        // Upcoming Promises List
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _upcomingPromises.length,
            itemBuilder: (context, index) {
              final payment = _upcomingPromises[index];
              final taxpayer = _taxpayers[payment.taxpayerId];
              final daysUntilDue = _calculateDaysUntilDue(payment.promiseDate);
              
              return PromiseCard(
                payment: payment,
                taxpayer: taxpayer,
                daysUntilDue: daysUntilDue,
                isOverdue: false,
                onTap: () => _showPromiseDetails(payment, taxpayer),
                onFollowUp: () => _recordFollowUp(payment, taxpayer),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
  }) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64, color: color),
          const SizedBox(height: 16),
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Colors.grey[600],
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  void _showPromiseDetails(Payment payment, Taxpayer? taxpayer) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Promise Details'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (taxpayer != null) ...[
                _buildDetailRow('Taxpayer', taxpayer.ownerName),
                _buildDetailRow('Property', taxpayer.propertyNumber),
                _buildDetailRow('Mobile', taxpayer.mobileNumber),
                const Divider(),
              ],
              _buildDetailRow('Promise Date', payment.promiseDate ?? 'N/A'),
              _buildDetailRow('Comments', payment.comments ?? 'No comments'),
              _buildDetailRow('Created', DateFormat('MMM d, y').format(payment.createdAt)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _recordFollowUp(payment, taxpayer);
            },
            child: const Text('Record Follow-up'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  void _recordFollowUp(Payment payment, Taxpayer? taxpayer) {
    // TODO: Implement follow-up recording
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Follow-up recording coming soon!'),
        backgroundColor: Colors.blue,
      ),
    );
  }
}
