import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:property_tax_app/constants/app_constants.dart';
import 'package:property_tax_app/providers/auth_provider.dart';
import 'package:property_tax_app/screens/dashboard/dashboard_screen.dart';
import 'package:property_tax_app/screens/taxpayers/taxpayer_list_screen.dart';
import 'package:property_tax_app/screens/payments/record_payment_screen.dart';
import 'package:property_tax_app/screens/payments/payment_history_screen.dart';

class CollectorDashboard extends StatefulWidget {
  const CollectorDashboard({Key? key}) : super(key: key);

  @override
  State<CollectorDashboard> createState() => _CollectorDashboardState();
}

class _CollectorDashboardState extends State<CollectorDashboard> {
  int _selectedIndex = 0;
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = [
      const CollectorHomeScreen(),
      const TaxpayerListScreen(),
      const PaymentHistoryScreen(),
    ];
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return DashboardScaffold(
      title: 'Collector Dashboard',
      body: _screens[_selectedIndex],
      selectedIndex: _selectedIndex,
      onItemTapped: _onItemTapped,
    );
  }
}

class CollectorHomeScreen extends StatelessWidget {
  const CollectorHomeScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final districtName = authProvider.user?.districtId ?? 'Your District';
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Welcome card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Welcome, ${authProvider.user?.name ?? 'Collector'}',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4.0),
                  Text(
                    districtName,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: AppColors.primaryColor,
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                  const SizedBox(height: 8.0),
                  const Text(
                    'Efficiently manage property tax collection in your assigned district',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16.0),
          
          // Quick Actions
          const Text(
            'Quick Actions',
            style: TextStyle(
              fontSize: 18.0,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12.0),
          Row(
            children: [
              Expanded(
                child: _buildActionCard(
                  context,
                  title: 'Record Payment',
                  icon: Icons.payment,
                  color: Colors.green,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const RecordPaymentScreen(),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12.0),
              Expanded(
                child: _buildActionCard(
                  context,
                  title: 'Add Taxpayer',
                  icon: Icons.person_add,
                  color: Colors.blue,
                  onTap: () {
                    // Navigate to add taxpayer screen
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 24.0),
          
          // Today's Summary
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Today's Summary",
                style: TextStyle(
                  fontSize: 18.0,
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton(
                onPressed: () {
                  // View detailed report
                },
                child: const Text('View Report'),
              ),
            ],
          ),
          const SizedBox(height: 8.0),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildSummaryItem(
                        context,
                        title: 'Collected',
                        value: '\$1,250',
                        color: Colors.green,
                      ),
                      _buildSummaryItem(
                        context,
                        title: 'Transactions',
                        value: '8',
                        color: Colors.blue,
                      ),
                      _buildSummaryItem(
                        context,
                        title: 'Pending',
                        value: '3',
                        color: Colors.orange,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16.0),
                  LinearProgressIndicator(
                    value: 0.72,
                    backgroundColor: Colors.grey[200],
                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.green),
                  ),
                  const SizedBox(height: 8.0),
                  const Text(
                    '72% of daily target achieved',
                    style: TextStyle(
                      fontSize: 12.0,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24.0),
          
          // Recent Activities
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Recent Activities',
                style: TextStyle(
                  fontSize: 18.0,
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton(
                onPressed: () {
                  // View all activities
                  setState(() {
                    _selectedIndex = 2; // Navigate to payments tab
                  });
                },
                child: const Text('View All'),
              ),
            ],
          ),
          const SizedBox(height: 8.0),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  _buildActivityItem(
                    icon: Icons.payment,
                    title: 'Payment Received',
                    subtitle: 'John Doe - \$250.00',
                    time: '2 hours ago',
                    color: Colors.green,
                  ),
                  const Divider(),
                  _buildActivityItem(
                    icon: Icons.schedule,
                    title: 'Payment Promise',
                    subtitle: 'Jane Smith - Promised to pay by Dec 15',
                    time: '4 hours ago',
                    color: Colors.orange,
                  ),
                  const Divider(),
                  _buildActivityItem(
                    icon: Icons.person_add,
                    title: 'New Taxpayer',
                    subtitle: 'Michael Johnson registered',
                    time: '1 day ago',
                    color: Colors.blue,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard({
    required BuildContext context,
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 2.0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8.0),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(12.0),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 24.0, color: color),
              ),
              const SizedBox(height: 12.0),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryItem(
    BuildContext context, {
    required String title,
    required String value,
    required Color color,
  }) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 20.0,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 4.0),
        Text(
          title,
          style: const TextStyle(
            fontSize: 14.0,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildActivityItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required String time,
    required Color color,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        padding: const EdgeInsets.all(8.0),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color, size: 20.0),
      ),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14.0),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 13.0, color: AppColors.textSecondary),
      ),
      trailing: Text(
        time,
        style: const TextStyle(fontSize: 12.0, color: AppColors.textSecondary),
      ),
    );
  }
}
