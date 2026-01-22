import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:property_tax_app/providers/auth_provider.dart';
import 'package:property_tax_app/screens/dashboard/admin_dashboard.dart';
import 'package:property_tax_app/screens/dashboard/collector_dashboard.dart';
import 'package:property_tax_app/constants/app_constants.dart';

class DashboardScreen extends StatelessWidget {
  static const String routeName = '/dashboard';

  const DashboardScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, _) {
        if (authProvider.isLoading) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (authProvider.user == null) {
          // If user is not authenticated, redirect to login
          WidgetsBinding.instance.addPostFrameCallback((_) {
            Navigator.pushReplacementNamed(context, '/login');
          });
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        // Show appropriate dashboard based on user role
        if (authProvider.isAdmin) {
          return const AdminDashboard();
        } else {
          return const CollectorDashboard();
        }
      },
    );
  }
}

class DashboardScaffold extends StatelessWidget {
  final String title;
  final List<Widget> actions;
  final Widget body;
  final int selectedIndex;
  final ValueChanged<int>? onItemTapped;
  final bool showBottomNav;

  const DashboardScaffold({
    Key? key,
    required this.title,
    this.actions = const [],
    required this.body,
    this.selectedIndex = 0,
    this.onItemTapped,
    this.showBottomNav = true,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          ...actions,
          // User profile menu
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'profile') {
                // Navigate to profile
                // Navigator.pushNamed(context, '/profile');
              } else if (value == 'logout') {
                authProvider.signOut();
                Navigator.pushReplacementNamed(context, '/login');
              }
            },
            itemBuilder: (BuildContext context) => [
              const PopupMenuItem(
                value: 'profile',
                child: Text('Profile'),
              ),
              const PopupMenuItem(
                value: 'logout',
                child: Text('Logout'),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: CircleAvatar(
                backgroundColor: AppColors.primaryColor,
                child: Text(
                  authProvider.user?.name.isNotEmpty == true
                      ? authProvider.user!.name[0].toUpperCase()
                      : 'U',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
      body: body,
      bottomNavigationBar: showBottomNav ? BottomNavigationBar(
        currentIndex: selectedIndex,
        onTap: onItemTapped,
        selectedItemColor: AppColors.primaryColor,
        unselectedItemColor: AppColors.textSecondary,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.people),
            label: 'Taxpayers',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.payment),
            label: 'Payments',
          ),
          if (authProvider.isAdmin)
            BottomNavigationBarItem(
              icon: Icon(Icons.admin_panel_settings),
              label: 'Admin',
            ),
        ],
      ) : null,
    );
  }
}
