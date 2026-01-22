import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:property_tax_app/services/notification_service.dart';
import 'package:property_tax_app/constants/app_constants.dart';

class NotificationPreferencesScreen extends StatefulWidget {
  const NotificationPreferencesScreen({super.key});

  @override
  State<NotificationPreferencesScreen> createState() =>
      _NotificationPreferencesScreenState();
}

class _NotificationPreferencesScreenState
    extends State<NotificationPreferencesScreen> {
  late bool _notificationsEnabled;
  late bool _paymentNotifications;
  late bool _promotionalNotifications;
  late bool _systemNotifications;

  final NotificationService _notificationService = NotificationService();

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _notificationsEnabled = prefs.getBool('notifications_enabled') ?? true;
      _paymentNotifications = prefs.getBool('payment_notifications') ?? true;
      _promotionalNotifications =
          prefs.getBool('promotional_notifications') ?? true;
      _systemNotifications = prefs.getBool('system_notifications') ?? true;
    });
  }

  Future<void> _savePreference(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notification Preferences'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              child: SwitchListTile(
                title: const Text('Enable Notifications'),
                subtitle: const Text('Turn on/off all notifications'),
                value: _notificationsEnabled,
                onChanged: (bool value) async {
                  await _notificationService.setNotificationsEnabled(value);
                  setState(() {
                    _notificationsEnabled = value;
                  });
                },
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Notification Types',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Payment Notifications'),
                    subtitle: const Text('Payment confirmations and updates'),
                    value: _paymentNotifications && _notificationsEnabled,
                    onChanged: _notificationsEnabled
                        ? (bool value) async {
                            await _savePreference('payment_notifications', value);
                            if (value) {
                              await _notificationService
                                  .subscribeToTopic('payments');
                            } else {
                              await _notificationService
                                  .unsubscribeFromTopic('payments');
                            }
                            setState(() {
                              _paymentNotifications = value;
                            });
                          }
                        : null,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    title: const Text('Promotional Notifications'),
                    subtitle: const Text('Special offers and announcements'),
                    value: _promotionalNotifications && _notificationsEnabled,
                    onChanged: _notificationsEnabled
                        ? (bool value) async {
                            await _savePreference(
                                'promotional_notifications', value);
                            if (value) {
                              await _notificationService
                                  .subscribeToTopic('promotions');
                            } else {
                              await _notificationService
                                  .unsubscribeFromTopic('promotions');
                            }
                            setState(() {
                              _promotionalNotifications = value;
                            });
                          }
                        : null,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    title: const Text('System Notifications'),
                    subtitle: const Text('App updates and important notices'),
                    value: _systemNotifications && _notificationsEnabled,
                    onChanged: _notificationsEnabled
                        ? (bool value) async {
                            await _savePreference('system_notifications', value);
                            setState(() {
                              _systemNotifications = value;
                            });
                          }
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            if (!_notificationsEnabled)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.notifications_off, color: Colors.red),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Notifications are currently disabled. Enable them to receive important updates.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
