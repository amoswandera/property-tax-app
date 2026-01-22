import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../models/payment.dart';
import '../models/taxpayer.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import '../utils/logger.dart';

class PromiseReminderService {
  static final PromiseReminderService _instance = PromiseReminderService._internal();
  factory PromiseReminderService() => _instance;
  PromiseReminderService._internal();

  final FirestoreService _firestoreService = FirestoreService();
  final NotificationService _notificationService = NotificationService();
  Timer? _reminderTimer;
  bool _isInitialized = false;

  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // Initialize local notifications
      await _notificationService.initialize();
      
      // Start checking for due promises every hour
      _startReminderTimer();
      
      _isInitialized = true;
      Logger.info('Promise reminder service initialized');
    } catch (e) {
      Logger.error('Failed to initialize promise reminder service: $e');
    }
  }

  void _startReminderTimer() {
    _reminderTimer = Timer.periodic(const Duration(hours: 1), (timer) {
      _checkDuePromises();
    });
    
    // Also check immediately on initialization
    _checkDuePromises();
  }

  Future<void> _checkDuePromises() async {
    try {
      Logger.info('Checking for due promise payments...');
      
      // Get all promise payments that are due or overdue
      final QuerySnapshot promiseSnapshot = await FirebaseFirestore.instance
          .collection('payments')
          .where('paymentType', isEqualTo: 'promise')
          .where('promiseDate', isLessThanOrEqualTo: DateTime.now().toIso8601String())
          .get();

      if (promiseSnapshot.docs.isEmpty) {
        Logger.info('No due promises found');
        return;
      }

      Logger.info('Found ${promiseSnapshot.docs.length} due promises');

      for (final doc in promiseSnapshot.docs) {
        final payment = Payment.fromMap(doc.data() as Map<String, dynamic>);
        
        // Get taxpayer details for the notification
        final taxpayer = await _firestoreService.getTaxpayer(payment.taxpayerId);
        if (taxpayer != null) {
          await _sendPromiseReminder(payment, taxpayer);
        }
      }
    } catch (e) {
      Logger.error('Error checking due promises: $e');
    }
  }

  Future<void> _sendPromiseReminder(Payment payment, Taxpayer taxpayer) async {
    try {
      final daysOverdue = _calculateDaysOverdue(payment.promiseDate);
      
      // Create notification content
      final String title = 'Promise Payment Due';
      final String body = '${taxpayer.ownerName} promised to pay on ${payment.promiseDate}. '
          '${daysOverdue > 0 ? '$daysOverdue days overdue' : 'Due today'}. '
          'Property: ${taxpayer.propertyNumber}';

      // Send local notification
      await _notificationService.showNotification(
        title: title,
        body: body,
        payload: 'promise_reminder_${payment.id}',
      );

      // Also send push notification if available
      await _sendPushNotification(payment, taxpayer, daysOverdue);

      Logger.info('Promise reminder sent for taxpayer: ${taxpayer.ownerName}');
    } catch (e) {
      Logger.error('Error sending promise reminder: $e');
    }
  }

  Future<void> _sendPushNotification(Payment payment, Taxpayer taxpayer, int daysOverdue) async {
    try {
      // This would send a push notification to the assigned collector
      // For now, we'll just log it
      Logger.info('Push notification would be sent for promise: ${payment.id}');
      
      // In a real implementation, you would:
      // 1. Get the collector assigned to this taxpayer's district
      // 2. Send a push notification to their device
      // 3. Store the notification in Firestore for tracking
      
    } catch (e) {
      Logger.error('Error sending push notification: $e');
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
      Logger.error('Error calculating days overdue: $e');
      return 0;
    }
  }

  Future<List<Payment>> getOverduePromises(String districtId) async {
    try {
      // Get all taxpayers in district first
      final taxpayers = await _firestoreService.getTaxpayersByDistrict(districtId);
      if (taxpayers.isEmpty) return [];

      final taxpayerIds = taxpayers.map((t) => t.id).toList();
      
      // Get overdue promises for these taxpayers
      final QuerySnapshot snapshot = await FirebaseFirestore.instance
          .collection('payments')
          .where('taxpayerId', whereIn: taxpayerIds)
          .where('paymentType', isEqualTo: 'promise')
          .where('promiseDate', isLessThanOrEqualTo: DateTime.now().toIso8601String())
          .orderBy('promiseDate', descending: false)
          .get();

      return snapshot.docs
          .map((doc) => Payment.fromMap(doc.data() as Map<String, dynamic>))
          .toList();
    } catch (e) {
      Logger.error('Error getting overdue promises: $e');
      return [];
    }
  }

  Future<List<Payment>> getUpcomingPromises(String districtId, {int daysAhead = 7}) async {
    try {
      final now = DateTime.now();
      final futureDate = now.add(Duration(days: daysAhead));

      // Get all taxpayers in district first
      final taxpayers = await _firestoreService.getTaxpayersByDistrict(districtId);
      if (taxpayers.isEmpty) return [];

      final taxpayerIds = taxpayers.map((t) => t.id).toList();
      
      // Get upcoming promises for these taxpayers
      final QuerySnapshot snapshot = await FirebaseFirestore.instance
          .collection('payments')
          .where('taxpayerId', whereIn: taxpayerIds)
          .where('paymentType', isEqualTo: 'promise')
          .where('promiseDate', isGreaterThan: now.toIso8601String())
          .where('promiseDate', isLessThanOrEqualTo: futureDate.toIso8601String())
          .orderBy('promiseDate', descending: false)
          .get();

      return snapshot.docs
          .map((doc) => Payment.fromMap(doc.data() as Map<String, dynamic>))
          .toList();
    } catch (e) {
      Logger.error('Error getting upcoming promises: $e');
      return [];
    }
  }

  Future<void> schedulePromiseReminder(Payment payment, Taxpayer taxpayer) async {
    try {
      if (payment.promiseDate == null || payment.promiseDate!.isEmpty) return;

      final promiseDate = DateTime.parse(payment.promiseDate!);
      final now = DateTime.now();

      // Schedule reminders for 1 day before and on the due date
      final reminderDates = [
        promiseDate.subtract(const Duration(days: 1)), // 1 day before
        promiseDate, // On due date
      ];

      for (final reminderDate in reminderDates) {
        if (reminderDate.isAfter(now)) {
          await _notificationService.scheduleNotification(
            id: 'promise_${payment.id}_${reminderDate.millisecondsSinceEpoch}',
            title: 'Promise Payment Reminder',
            body: 'Reminder: ${taxpayer.ownerName} promised to pay on ${payment.promiseDate}. '
                'Property: ${taxpayer.propertyNumber}',
            scheduledTime: reminderDate,
            payload: 'promise_reminder_${payment.id}',
          );
        }
      }

      Logger.info('Scheduled reminders for promise: ${payment.id}');
    } catch (e) {
      Logger.error('Error scheduling promise reminder: $e');
    }
  }

  Future<void> cancelPromiseReminders(String paymentId) async {
    try {
      // Cancel all notifications related to this promise
      await _notificationService.cancelAllNotificationsWithPayload('promise_reminder_$paymentId');
      Logger.info('Cancelled reminders for promise: $paymentId');
    } catch (e) {
      Logger.error('Error cancelling promise reminders: $e');
    }
  }

  void dispose() {
    _reminderTimer?.cancel();
    _reminderTimer = null;
    _isInitialized = false;
  }
}
