import 'package:property_tax_app/services/notification_service.dart';

class NotificationUtils {
  static final NotificationService _notificationService = NotificationService();

  // Send payment success notification
  static Future<void> sendPaymentSuccessNotification({
    required String userId,
    required String paymentId,
    required double amount,
  }) async {
    await _notificationService.sendPaymentNotification(
      userId: userId,
      paymentId: paymentId,
      amount: amount,
      status: 'success',
    );
  }

  // Send payment failed notification
  static Future<void> sendPaymentFailedNotification({
    required String userId,
    required String paymentId,
    required double amount,
    required String reason,
  }) async {
    await _notificationService.sendPaymentNotification(
      userId: userId,
      paymentId: paymentId,
      amount: amount,
      status: 'failed',
    );
  }

  // Send payment reminder
  static Future<void> sendPaymentReminder({
    required String userId,
    required String propertyId,
    required double amount,
    required DateTime dueDate,
  }) async {
    await _notificationService.sendPaymentNotification(
      userId: userId,
      paymentId: propertyId,
      amount: amount,
      status: 'reminder',
    );
  }

  // Send receipt notification
  static Future<void> sendReceiptNotification({
    required String userId,
    required String receiptNumber,
    required double amount,
  }) async {
    await _notificationService.sendPaymentNotification(
      userId: userId,
      paymentId: receiptNumber,
      amount: amount,
      status: 'receipt',
    );
  }
}
