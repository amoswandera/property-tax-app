import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:property_tax_app/screens/receipts/receipts_screen.dart';
import 'package:property_tax_app/payments/process_payment_screen.dart';
import 'package:property_tax_app/home/home_screen.dart';
import 'package:property_tax_app/models/taxpayer.dart';
import 'package:property_tax_app/models/user.dart';

class NotificationHandler {
  static const String _channelName = 'com.example.property_tax_app/notifications';
  static MethodChannel? _methodChannel;
  static BuildContext? _context;
  static GlobalKey<NavigatorState>? _navigatorKey;

  static void initialize(
    BuildContext context,
    GlobalKey<NavigatorState> navigatorKey,
  ) {
    _context = context;
    _navigatorKey = navigatorKey;
    _methodChannel = const MethodChannel(_channelName);
    
    // Set up method call handler
    _methodChannel!.setMethodCallHandler(_handleMethodCall);
  }

  static Future<dynamic> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'getInitialNotification':
        return await _getInitialNotification();
      default:
        throw PlatformException(
          code: 'Unimplemented',
          details: 'Method ${call.method} is not implemented',
        );
    }
  }

  static Future<Map<String, String>?> _getInitialNotification() async {
    try {
      final result = await _methodChannel!.invokeMethod('getInitialNotification');
      if (result != null) {
        final data = Map<String, String>.from(result);
        handleNotificationTap(data);
        return data;
      }
      return null;
    } catch (e) {
      print('Error getting initial notification: $e');
      return null;
    }
  }

  static void handleNotificationTap(Map<String, String> data) {
    final type = data['type'] ?? 'general';
    final title = data['title'] ?? 'Notification';
    final body = data['body'] ?? '';
    
    // Save notification data for later use
    _saveNotificationData(data);
    
    // Navigate based on notification type
    switch (type) {
      case 'payment_success':
        _navigateToPaymentSuccess(data);
        break;
      case 'payment_failed':
        _navigateToPaymentFailed(data);
        break;
      case 'payment_reminder':
        _navigateToPaymentReminder(data);
        break;
      case 'receipt':
        _navigateToReceipt(data);
        break;
      default:
        _navigateToHome(data);
        break;
    }
  }

  static void _navigateToPaymentSuccess(Map<String, String> data) {
    final paymentId = data['paymentId'];
    final taxpayerId = data['taxpayerId'];
    
    if (_navigatorKey?.currentState != null) {
      _navigatorKey!.currentState!.pushNamed(
        '/receipts',
        arguments: {
          'paymentId': paymentId,
          'showSuccessMessage': true,
        },
      );
    }
  }

  static void _navigateToPaymentFailed(Map<String, String> data) {
    final paymentId = data['paymentId'];
    final taxpayerId = data['taxpayerId'];
    
    if (_navigatorKey?.currentState != null) {
      // Navigate to payment screen to retry payment
      if (taxpayerId != null) {
        // Fetch taxpayer data and navigate to payment screen
        _navigatorKey!.currentState!.pushNamed(
          '/process-payment',
          arguments: Taxpayer(
          id: taxpayerId,
          ownerName: 'Unknown',
          propertyAddress: 'Unknown',
          propertyType: 'Residential',
          taxAmount: 0.0,
          dueDate: DateTime.now(),
        ), // You'll need to fetch full taxpayer data
        );
      }
    }
  }

  static void _navigateToPaymentReminder(Map<String, String> data) {
    final taxpayerId = data['taxpayerId'];
    final propertyId = data['propertyId'];
    
    if (_navigatorKey?.currentState != null) {
      // Navigate to payment screen
      if (taxpayerId != null) {
        _navigatorKey!.currentState!.pushNamed(
          '/process-payment',
          arguments: Taxpayer(
          id: taxpayerId,
          ownerName: 'Unknown',
          propertyAddress: 'Unknown',
          propertyType: 'Residential',
          taxAmount: 0.0,
          dueDate: DateTime.now(),
        ), // You'll need to fetch full taxpayer data
        );
      }
    }
  }

  static void _navigateToReceipt(Map<String, String> data) {
    final receiptNumber = data['receiptNumber'];
    final paymentId = data['paymentId'];
    
    if (_navigatorKey?.currentState != null) {
      _navigatorKey!.currentState!.pushNamed(
        '/receipts',
        arguments: {
          'receiptNumber': receiptNumber,
          'paymentId': paymentId,
        },
      );
    }
  }

  static void _navigateToHome(Map<String, String> data) {
    if (_navigatorKey?.currentState != null) {
      _navigatorKey!.currentState!.pushNamedAndRemoveUntil(
        '/',
        (route) => false,
        arguments: data,
      );
    }
  }

  static Future<void> _saveNotificationData(Map<String, String> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_notification_data', data.toString());
      
      // Save individual notification items
      for (final entry in data.entries) {
        await prefs.setString('notification_${entry.key}', entry.value);
      }
    } catch (e) {
      print('Error saving notification data: $e');
    }
  }

  static Future<Map<String, String>?> getLastNotificationData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final dataString = prefs.getString('last_notification_data');
      
      if (dataString != null) {
        // Parse the saved data string back to a map
        // This is a simple implementation; you might want to use JSON parsing
        final data = <String, String>{};
        final keys = prefs.getKeys().where((key) => key.startsWith('notification_'));
        
        for (final key in keys) {
          final notificationKey = key.replaceFirst('notification_', '');
          final value = prefs.getString(key);
          if (value != null) {
            data[notificationKey] = value;
          }
        }
        
        return data.isNotEmpty ? data : null;
      }
      return null;
    } catch (e) {
      print('Error getting last notification data: $e');
      return null;
    }
  }

  static Future<void> clearNotificationData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((key) => key.startsWith('notification_'));
      
      for (final key in keys) {
        await prefs.remove(key);
      }
      
      await prefs.remove('last_notification_data');
    } catch (e) {
      print('Error clearing notification data: $e');
    }
  }

  static void showNotificationDialog(BuildContext context, Map<String, String> data) {
    final type = data['type'] ?? 'general';
    final title = data['title'] ?? 'Notification';
    final body = data['body'] ?? '';
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(body),
              if (type != 'general') ...[
                const SizedBox(height: 16),
                Text(
                  'Type: $type',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                handleNotificationTap(data);
              },
              child: const Text('View'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Dismiss'),
            ),
          ],
        );
      },
    );
  }
}
