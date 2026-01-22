import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';

import 'auth/auth_provider.dart';
import 'auth/login_screen.dart';
import 'home/home_screen.dart';
import 'services/firestore_service.dart';
import 'services/notification_service.dart';
import 'services/notification_handler.dart';
import 'services/promise_reminder_service.dart';
import 'utils/app_theme.dart';
import 'taxpayers/add_taxpayer_screen.dart';
import 'taxpayers/taxpayer_list_screen.dart';
import 'payments/process_payment_screen.dart';
import 'screens/receipts/receipts_screen.dart';
import 'screens/reports/reports_screen.dart';
import 'screens/settings/notification_preferences_screen.dart';
import 'screens/settings/bluetooth_printer_screen.dart';
import 'screens/payments/promise_tracking_screen.dart';
import 'models/taxpayer.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  
  // Initialize notification service
  final notificationService = NotificationService();
  await notificationService.initialize();
  
  // Initialize promise reminder service
  final promiseReminderService = PromiseReminderService();
  await promiseReminderService.initialize();
  
  runApp(const PropertyTaxApp());
}

class PropertyTaxApp extends StatelessWidget {
  const PropertyTaxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        Provider(create: (_) => FirestoreService()),
      ],
      child: MaterialApp(
        navigatorKey: navigatorKey,
        title: 'Property Tax Collection',
        theme: AppTheme.lightTheme,
        routes: {
          '/': (context) {
            return Consumer<AuthProvider>(
              builder: (context, authProvider, child) {
                final isAuthenticated = authProvider.isAuthenticated == true;
                if (isAuthenticated) {
                  // Initialize notification handler when user is authenticated
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    NotificationHandler.initialize(context, navigatorKey);
                  });
                  return const HomeScreen();
                }
                return const LoginScreen();
              },
            );
          },
          '/add-taxpayer': (context) => const AddTaxpayerScreen(),
          '/taxpayers': (context) => const TaxpayerListScreen(),
          '/process-payment': (context) {
            final taxpayer = ModalRoute.of(context)?.settings.arguments as Taxpayer?;
            if (taxpayer == null) {
              return const Scaffold(
                body: Center(child: Text('Error: No taxpayer data provided')),
              );
            }
            return ProcessPaymentScreen(taxpayer: taxpayer);
          },
          '/receipts': (context) => const ReceiptsScreen(),
          '/reports': (context) => const ReportsScreen(),
          '/bluetooth-printer': (context) => const BluetoothPrinterScreen(),
          '/promise-tracking': (context) => const PromiseTrackingScreen(),
        },
        onGenerateRoute: (settings) {
          if (settings.name == '/process-payment') {
            final taxpayer = settings.arguments as Taxpayer?;
            if (taxpayer != null) {
              return MaterialPageRoute(
                builder: (context) => ProcessPaymentScreen(taxpayer: taxpayer),
                settings: settings,
              );
            }
          }
          return null;
        },
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}
