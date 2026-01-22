import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:property_tax_app/models/payment.dart';
import 'package:property_tax_app/utils/notification_utils.dart';

class PaymentService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Get all payments with optional filters
  Future<List<Payment>> getPayments({
    String? collectorId,
    DateTime? startDate,
    DateTime? endDate,
    String? status,
    String? paymentType,
  }) async {
    try {
      Query query = _firestore.collection('payments');

      // Apply filters
      if (collectorId != null) {
        query = query.where('collectorId', isEqualTo: collectorId);
      }

      if (startDate != null) {
        query = query.where('paymentDate', isGreaterThanOrEqualTo: startDate);
      }

      if (endDate != null) {
        query = query.where('paymentDate', isLessThanOrEqualTo: endDate);
      }

      if (status != null) {
        query = query.where('status', isEqualTo: status);
      }

      if (paymentType != null) {
        query = query.where('paymentType', isEqualTo: paymentType);
      }

      // Order by payment date (newest first)
      query = query.orderBy('paymentDate', descending: true);

      final snapshot = await query.get();
      
      return snapshot.docs
          .map((doc) => Payment.fromMap(doc.data() as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch payments: $e');
    }
  }

  // Get a single payment by ID
  Future<Payment?> getPaymentById(String paymentId) async {
    try {
      final doc = await _firestore.collection('payments').doc(paymentId).get();
      if (!doc.exists) return null;
      return Payment.fromMap(doc.data() as Map<String, dynamic>);
    } catch (e) {
      throw Exception('Failed to fetch payment: $e');
    }
  }

  // Generate a unique receipt number
  String generateReceiptNumber() {
    final now = DateTime.now();
    final formattedDate = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final random = (DateTime.now().millisecondsSinceEpoch % 10000).toString().padLeft(4, '0');
    return 'RCPT-$formattedDate-$random';
  }

  // Create a new payment
  Future<Payment> createPayment(Payment payment) async {
    try {
      final docRef = _firestore.collection('payments').doc(payment.id);
      
      // Generate receipt number if not provided
      final paymentData = payment.toMap();
      if (paymentData['receiptNumber'] == null || paymentData['receiptNumber'] == '') {
        paymentData['receiptNumber'] = generateReceiptNumber();
      }
      
      await docRef.set(paymentData);
      
      // Return the created payment with the generated receipt number
      final createdPayment = await getPaymentById(payment.id);
      
      // Send notification based on payment status
      if (createdPayment != null) {
        if (createdPayment.status == PaymentStatus.completed) {
          await NotificationUtils.sendPaymentSuccessNotification(
            userId: createdPayment.taxpayerId,
            paymentId: createdPayment.id,
            amount: createdPayment.amount,
          );
          
          // Send receipt notification
          await NotificationUtils.sendReceiptNotification(
            userId: createdPayment.taxpayerId,
            receiptNumber: createdPayment.receiptNumber,
            amount: createdPayment.amount,
          );
        } else if (createdPayment.status == PaymentStatus.failed) {
          await NotificationUtils.sendPaymentFailedNotification(
            userId: createdPayment.taxpayerId,
            paymentId: createdPayment.id,
            amount: createdPayment.amount,
            reason: 'Payment processing failed',
          );
        }
      }
      
      return createdPayment!;
    } catch (e) {
      throw Exception('Failed to create payment: $e');
    }
  }

  // Update an existing payment
  Future<void> updatePayment(Payment payment) async {
    try {
      await _firestore
          .collection('payments')
          .doc(payment.id)
          .update(payment.toMap());
    } catch (e) {
      throw Exception('Failed to update payment: $e');
    }
  }

  // Delete a payment
  Future<void> deletePayment(String paymentId) async {
    try {
      await _firestore.collection('payments').doc(paymentId).delete();
    } catch (e) {
      throw Exception('Failed to delete payment: $e');
    }
  }

  // Get payments by taxpayer
  Future<List<Payment>> getPaymentsByTaxpayer(String taxpayerId) async {
    try {
      final snapshot = await _firestore
          .collection('payments')
          .where('taxpayerId', isEqualTo: taxpayerId)
          .orderBy('paymentDate', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => Payment.fromMap(doc.data() as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch payments by taxpayer: $e');
    }
  }

  // Get payments by collector
  Future<List<Payment>> getPaymentsByCollector(String collectorId) async {
    try {
      final snapshot = await _firestore
          .collection('payments')
          .where('collectorId', isEqualTo: collectorId)
          .orderBy('paymentDate', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => Payment.fromMap(doc.data() as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch payments by collector: $e');
    }
  }
}
