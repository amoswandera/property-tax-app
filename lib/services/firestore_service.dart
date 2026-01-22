import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user.dart' show UserModel;
import '../models/district.dart';
import '../models/taxpayer.dart';
import '../models/payment.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Users Collection
  Future<void> createUser(UserModel user) async {
    await _firestore.collection('users').doc(user.id).set(user.toMap());
  }

  Future<UserModel?> getUser(String userId) async {
    DocumentSnapshot doc = await _firestore.collection('users').doc(userId).get();
    if (doc.exists) {
      return UserModel.fromMap(doc.data() as Map<String, dynamic>);
    }
    return null;
  }

  Future<List<UserModel>> getUsersByRole(String role) async {
    QuerySnapshot snapshot = await _firestore
        .collection('users')
        .where('role', isEqualTo: role)
        .where('isActive', isEqualTo: true)
        .get();

    return snapshot.docs
        .map((doc) => UserModel.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  Future<List<UserModel>> getCollectorsByDistrict(String districtId) async {
    QuerySnapshot snapshot = await _firestore
        .collection('users')
        .where('role', isEqualTo: 'collector')
        .where('districtId', isEqualTo: districtId)
        .where('isActive', isEqualTo: true)
        .get();

    return snapshot.docs
        .map((doc) => UserModel.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  // Districts Collection
  Future<void> createDistrict(District district) async {
    await _firestore.collection('districts').doc(district.id).set(district.toMap());
  }

  Future<List<District>> getAllDistricts() async {
    QuerySnapshot snapshot = await _firestore
        .collection('districts')
        .where('isActive', isEqualTo: true)
        .get();

    return snapshot.docs
        .map((doc) => District.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  Future<District?> getDistrict(String districtId) async {
    DocumentSnapshot doc = await _firestore.collection('districts').doc(districtId).get();
    if (doc.exists) {
      return District.fromMap(doc.data() as Map<String, dynamic>);
    }
    return null;
  }

  // Taxpayers Collection
  Future<void> createTaxpayer(Taxpayer taxpayer) async {
    await _firestore.collection('taxpayers').doc(taxpayer.id).set(taxpayer.toMap());
  }

  Future<void> updateTaxpayer(Taxpayer taxpayer) async {
    await _firestore.collection('taxpayers').doc(taxpayer.id).update(taxpayer.toMap());
  }

  Future<List<Taxpayer>> getTaxpayersByDistrict(String districtId) async {
    QuerySnapshot snapshot = await _firestore
        .collection('taxpayers')
        .where('districtId', isEqualTo: districtId)
        .orderBy('createdAt', descending: true)
        .get();

    return snapshot.docs
        .map((doc) => Taxpayer.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  Future<Taxpayer?> getTaxpayer(String taxpayerId) async {
    DocumentSnapshot doc = await _firestore.collection('taxpayers').doc(taxpayerId).get();
    if (doc.exists) {
      return Taxpayer.fromMap(doc.data() as Map<String, dynamic>);
    }
    return null;
  }

  Future<List<Taxpayer>> searchTaxpayers(String districtId, String query) async {
    // Search by owner name, property number, or mobile number
    QuerySnapshot snapshot = await _firestore
        .collection('taxpayers')
        .where('districtId', isEqualTo: districtId)
        .get();

    List<Taxpayer> allTaxpayers = snapshot.docs
        .map((doc) => Taxpayer.fromMap(doc.data() as Map<String, dynamic>))
        .toList();

    return allTaxpayers.where((taxpayer) {
      return taxpayer.ownerName.toLowerCase().contains(query.toLowerCase()) ||
          taxpayer.propertyNumber.toLowerCase().contains(query.toLowerCase()) ||
          taxpayer.mobileNumber.contains(query);
    }).toList();
  }

  // Payments Collection
  Future<void> createPayment(Payment payment) async {
    await _firestore.collection('payments').doc(payment.id).set(payment.toMap());
  }

  Future<List<Payment>> getPaymentsByCollector(String collectorId) async {
    QuerySnapshot snapshot = await _firestore
        .collection('payments')
        .where('collectorId', isEqualTo: collectorId)
        .orderBy('createdAt', descending: true)
        .get();

    return snapshot.docs
        .map((doc) => Payment.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  Future<List<Payment>> getPaymentsByDistrict(String districtId) async {
    // Get all taxpayers in the district first
    List<Taxpayer> taxpayers = await getTaxpayersByDistrict(districtId);
    
    if (taxpayers.isEmpty) return [];

    List<String> taxpayerIds = taxpayers.map((t) => t.id).toList();
    
    QuerySnapshot snapshot = await _firestore
        .collection('payments')
        .where('taxpayerId', whereIn: taxpayerIds)
        .orderBy('createdAt', descending: true)
        .get();

    return snapshot.docs
        .map((doc) => Payment.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  Future<List<Payment>> getPaymentsByTaxpayer(String taxpayerId) async {
    QuerySnapshot snapshot = await _firestore
        .collection('payments')
        .where('taxpayerId', isEqualTo: taxpayerId)
        .orderBy('createdAt', descending: true)
        .get();

    return snapshot.docs
        .map((doc) => Payment.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  Future<List<Payment>> getTodayPayments(String collectorId) async {
    DateTime now = DateTime.now();
    DateTime startOfDay = DateTime(now.year, now.month, now.day);
    DateTime endOfDay = startOfDay.add(const Duration(days: 1));

    QuerySnapshot snapshot = await _firestore
        .collection('payments')
        .where('collectorId', isEqualTo: collectorId)
        .where('paymentType', isEqualTo: 'paid')
        .where('paymentDate', isGreaterThanOrEqualTo: startOfDay.toIso8601String())
        .where('paymentDate', isLessThan: endOfDay.toIso8601String())
        .get();

    return snapshot.docs
        .map((doc) => Payment.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  // Update user's last login time
  Future<void> updateUserLastLogin(String userId) async {
    await _firestore.collection('users').doc(userId).update({
      'lastLogin': DateTime.now().toIso8601String(),
    });
  }

  // Update user's name
  Future<void> updateUserName(String userId, String newName) async {
    await _firestore.collection('users').doc(userId).update({
      'name': newName,
    });
  }

  // Dashboard Statistics
  Future<Map<String, dynamic>> getDashboardStats(String collectorId) async {
    DateTime now = DateTime.now();
    DateTime startOfDay = DateTime(now.year, now.month, now.day);
    DateTime endOfDay = startOfDay.add(const Duration(days: 1));

    // Get today's payments
    QuerySnapshot todayPaymentsSnapshot = await _firestore
        .collection('payments')
        .where('collectorId', isEqualTo: collectorId)
        .where('paymentDate', isGreaterThanOrEqualTo: startOfDay.toIso8601String())
        .where('paymentDate', isLessThan: endOfDay.toIso8601String())
        .get();

    // Get promise payments
    QuerySnapshot promiseSnapshot = await _firestore
        .collection('payments')
        .where('collectorId', isEqualTo: collectorId)
        .where('paymentType', isEqualTo: 'promise')
        .where('promiseDate', isGreaterThanOrEqualTo: startOfDay.toIso8601String())
        .get();

    // Get refused payments
    QuerySnapshot refusedSnapshot = await _firestore
        .collection('payments')
        .where('collectorId', isEqualTo: collectorId)
        .where('paymentDate', isGreaterThanOrEqualTo: startOfDay.toIso8601String())
        .where('paymentDate', isLessThan: endOfDay.toIso8601String())
        .where('paymentType', isEqualTo: 'refuse')
        .get();

    List<Payment> todayPayments = todayPaymentsSnapshot.docs
        .map((doc) => Payment.fromMap(doc.data() as Map<String, dynamic>))
        .where((p) => p.paymentType.name == 'paid')
        .toList();

    double totalCollected = todayPayments.fold(0.0, (sum, payment) => sum + payment.amount);

    return {
      'totalCollected': totalCollected,
      'paymentCount': todayPayments.length,
      'promiseCount': promiseSnapshot.size,
      'refuseCount': refusedSnapshot.size,
    };
  }

  // Enhanced District-based Methods
  Future<List<Taxpayer>> getTaxpayersForCollector(String collectorId) async {
    // First get the collector's district
    DocumentSnapshot collectorDoc = await _firestore.collection('users').doc(collectorId).get();
    if (!collectorDoc.exists) {
      throw Exception('Collector not found');
    }
    
    UserModel collector = UserModel.fromMap(collectorDoc.data() as Map<String, dynamic>);
    if (collector.districtId == null) {
      throw Exception('Collector not assigned to any district');
    }
    
    return getTaxpayersByDistrict(collector.districtId!);
  }

  Future<List<Payment>> getPaymentsForCollector(String collectorId) async {
    // Get collector's district first
    DocumentSnapshot collectorDoc = await _firestore.collection('users').doc(collectorId).get();
    if (!collectorDoc.exists) {
      throw Exception('Collector not found');
    }
    
    UserModel collector = UserModel.fromMap(collectorDoc.data() as Map<String, dynamic>);
    if (collector.districtId == null) {
      throw Exception('Collector not assigned to any district');
    }
    
    return getPaymentsByDistrict(collector.districtId!);
  }

  Future<Map<String, dynamic>> getDistrictDashboardStats(String districtId) async {
    DateTime now = DateTime.now();
    DateTime startOfDay = DateTime(now.year, now.month, now.day);
    DateTime endOfDay = startOfDay.add(const Duration(days: 1));

    // Get all taxpayers in district
    List<Taxpayer> districtTaxpayers = await getTaxpayersByDistrict(districtId);
    List<String> taxpayerIds = districtTaxpayers.map((t) => t.id).toList();

    if (taxpayerIds.isEmpty) {
      return {
        'totalCollected': 0.0,
        'paymentCount': 0,
        'promiseCount': 0,
        'refuseCount': 0,
        'totalTaxpayers': 0,
        'outstandingAmount': 0.0,
      };
    }

    // Get today's payments for district
    QuerySnapshot todayPaymentsSnapshot = await _firestore
        .collection('payments')
        .where('taxpayerId', whereIn: taxpayerIds)
        .where('paymentDate', isGreaterThanOrEqualTo: startOfDay.toIso8601String())
        .where('paymentDate', isLessThan: endOfDay.toIso8601String())
        .get();

    // Get promise payments for district
    QuerySnapshot promiseSnapshot = await _firestore
        .collection('payments')
        .where('taxpayerId', whereIn: taxpayerIds)
        .where('paymentType', isEqualTo: 'promise')
        .get();

    // Get refused payments for district
    QuerySnapshot refusedSnapshot = await _firestore
        .collection('payments')
        .where('taxpayerId', whereIn: taxpayerIds)
        .where('paymentType', isEqualTo: 'refuse')
        .get();

    List<Payment> todayPayments = todayPaymentsSnapshot.docs
        .map((doc) => Payment.fromMap(doc.data() as Map<String, dynamic>))
        .where((p) => p.paymentType.name == 'paid')
        .toList();

    double totalCollected = todayPayments.fold(0.0, (sum, payment) => sum + payment.amount);
    double outstandingAmount = districtTaxpayers.fold(0.0, (sum, taxpayer) => sum + taxpayer.remainingBalance);

    return {
      'totalCollected': totalCollected,
      'paymentCount': todayPayments.length,
      'promiseCount': promiseSnapshot.size,
      'refuseCount': refusedSnapshot.size,
      'totalTaxpayers': districtTaxpayers.length,
      'outstandingAmount': outstandingAmount,
    };
  }

  Future<List<Payment>> getTodayPaymentsByDistrict(String districtId) async {
    DateTime now = DateTime.now();
    DateTime startOfDay = DateTime(now.year, now.month, now.day);
    DateTime endOfDay = startOfDay.add(const Duration(days: 1));

    // Get all taxpayers in district first
    List<Taxpayer> taxpayers = await getTaxpayersByDistrict(districtId);
    if (taxpayers.isEmpty) return [];

    List<String> taxpayerIds = taxpayers.map((t) => t.id).toList();
    
    QuerySnapshot snapshot = await _firestore
        .collection('payments')
        .where('taxpayerId', whereIn: taxpayerIds)
        .where('paymentType', isEqualTo: 'paid')
        .where('paymentDate', isGreaterThanOrEqualTo: startOfDay.toIso8601String())
        .where('paymentDate', isLessThan: endOfDay.toIso8601String())
        .get();

    return snapshot.docs
        .map((doc) => Payment.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  Future<List<Payment>> getPromisePaymentsByDistrict(String districtId) async {
    // Get all taxpayers in district first
    List<Taxpayer> taxpayers = await getTaxpayersByDistrict(districtId);
    if (taxpayers.isEmpty) return [];

    List<String> taxpayerIds = taxpayers.map((t) => t.id).toList();
    
    QuerySnapshot snapshot = await _firestore
        .collection('payments')
        .where('taxpayerId', whereIn: taxpayerIds)
        .where('paymentType', isEqualTo: 'promise')
        .orderBy('promiseDate', descending: false) // Oldest promises first
        .get();

    return snapshot.docs
        .map((doc) => Payment.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  Future<List<Payment>> getRefusedPaymentsByDistrict(String districtId) async {
    DateTime now = DateTime.now();
    DateTime startOfDay = DateTime(now.year, now.month, now.day);
    DateTime endOfDay = startOfDay.add(const Duration(days: 1));

    // Get all taxpayers in district first
    List<Taxpayer> taxpayers = await getTaxpayersByDistrict(districtId);
    if (taxpayers.isEmpty) return [];

    List<String> taxpayerIds = taxpayers.map((t) => t.id).toList();
    
    QuerySnapshot snapshot = await _firestore
        .collection('payments')
        .where('taxpayerId', whereIn: taxpayerIds)
        .where('paymentType', isEqualTo: 'refuse')
        .where('paymentDate', isGreaterThanOrEqualTo: startOfDay.toIso8601String())
        .where('paymentDate', isLessThan: endOfDay.toIso8601String())
        .get();

    return snapshot.docs
        .map((doc) => Payment.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  // Admin-only methods
  Future<List<Taxpayer>> getAllTaxpayers() async {
    QuerySnapshot snapshot = await _firestore
        .collection('taxpayers')
        .orderBy('createdAt', descending: true)
        .get();

    return snapshot.docs
        .map((doc) => Taxpayer.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }

  Future<List<Payment>> getAllPayments() async {
    QuerySnapshot snapshot = await _firestore
        .collection('payments')
        .orderBy('createdAt', descending: true)
        .get();

    return snapshot.docs
        .map((doc) => Payment.fromMap(doc.data() as Map<String, dynamic>))
        .toList();
  }
}
