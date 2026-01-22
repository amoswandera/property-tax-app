import 'dart:async';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:property_tax_app/models/payment.dart';
import 'package:property_tax_app/models/taxpayer.dart';
import 'package:property_tax_app/services/local_database_service.dart';
import 'package:property_tax_app/services/sync_service.dart';
import 'package:property_tax_app/utils/logger.dart';

class OfflineService {
  final LocalDatabaseService _localDB = localDB;
  final Connectivity _connectivity = Connectivity();
  
  // Singleton pattern
  static final OfflineService _instance = OfflineService._internal();
  factory OfflineService() => _instance;
  OfflineService._internal() {
    _init();
  }

  // Track connectivity state
  bool _isOnline = true;
  bool get isOnline => _isOnline;
  
  // Stream controllers
  final StreamController<bool> _connectivityController = 
      StreamController<bool>.broadcast();
  Stream<bool> get onConnectivityChanged => _connectivityController.stream;

  // Initialize the service
  void _init() {
    // Check initial connectivity
    _checkConnectivity();
    
    // Listen for connectivity changes
    _connectivity.onConnectivityChanged.listen((result) {
      _updateConnectionStatus(result);
    });
  }

  // Check current connectivity status
  Future<void> _checkConnectivity() async {
    try {
      final result = await _connectivity.checkConnectivity();
      await _updateConnectionStatus(result);
    } catch (e) {
      logger.e('Error checking connectivity', e);
    }
  }

  // Update connection status
  Future<void> _updateConnectionStatus(ConnectivityResult result) async {
    final wasOnline = _isOnline;
    _isOnline = result != ConnectivityResult.none;
    
    // Notify listeners if status changed
    if (wasOnline != _isOnline) {
      _connectivityController.add(_isOnline);
      
      if (_isOnline) {
        logger.i('Device is online');
        // Trigger sync when coming back online
        await syncService.syncData();
      } else {
        logger.w('Device is offline');
      }
    }
  }

  // Save payment (works both online and offline)
  Future<Payment> savePayment(Payment payment) async {
    try {
      // If online, try to save to server first
      if (_isOnline) {
        try {
          final savedPayment = await apiService.savePayment(payment);
          // Save to local DB as well
          await _localDB.upsertPayment(savedPayment);
          return savedPayment;
        } catch (e) {
          logger.w('Online save failed, falling back to offline mode', e);
          // Fall through to offline save
        }
      }
      
      // If offline or online save failed, save to local DB
      final localPayment = payment.copyWith(
        isSynced: false,
        updatedAt: DateTime.now(),
      );
      
      await _localDB.upsertPayment(localPayment);
      
      // Add to sync queue for when back online
      await _localDB.addToSyncQueue(
        'payments',
        localPayment.id,
        payment.id.isEmpty ? 'create' : 'update',
        localPayment.toMap(),
      );
      
      return localPayment;
      
    } catch (e) {
      logger.e('Error saving payment', e);
      rethrow;
    }
  }

  // Get payments (tries local first, then remote if online)
  Future<List<Payment>> getPayments({bool forceRefresh = false}) async {
    try {
      // If forced refresh and online, fetch from server
      if (forceRefresh && _isOnline) {
        try {
          final payments = await apiService.getPayments();
          // Update local cache
          for (final payment in payments) {
            await _localDB.upsertPayment(payment);
          }
          return payments;
        } catch (e) {
          logger.w('Failed to refresh payments, using local data', e);
          // Fall through to local data
        }
      }
      
      // Get from local DB
      return await _localDB.getAllPayments();
      
    } catch (e) {
      logger.e('Error getting payments', e);
      rethrow;
    }
  }

  // Save taxpayer (works both online and offline)
  Future<Taxpayer> saveTaxpayer(Taxpayer taxpayer) async {
    try {
      // If online, try to save to server first
      if (_isOnline) {
        try {
          final savedTaxpayer = await apiService.saveTaxpayer(taxpayer);
          // Save to local DB as well
          await _localDB.upsertTaxpayer(savedTaxpayer);
          return savedTaxpayer;
        } catch (e) {
          logger.w('Online save failed, falling back to offline mode', e);
          // Fall through to offline save
        }
      }
      
      // If offline or online save failed, save to local DB
      final localTaxpayer = taxpayer.copyWith(
        isSynced: false,
        updatedAt: DateTime.now(),
      );
      
      await _localDB.upsertTaxpayer(localTaxpayer);
      
      // Add to sync queue for when back online
      await _localDB.addToSyncQueue(
        'taxpayers',
        localTaxpayer.id,
        taxpayer.id.isEmpty ? 'create' : 'update',
        localTaxpayer.toMap(),
      );
      
      return localTaxpayer;
      
    } catch (e) {
      logger.e('Error saving taxpayer', e);
      rethrow;
    }
  }

  // Get taxpayer by ID (tries local first, then remote if online)
  Future<Taxpayer?> getTaxpayer(String id, {bool forceRefresh = false}) async {
    try {
      // If forced refresh and online, fetch from server
      if (forceRefresh && _isOnline) {
        try {
          final taxpayer = await apiService.getTaxpayer(id);
          if (taxpayer != null) {
            await _localDB.upsertTaxpayer(taxpayer);
          }
          return taxpayer;
        } catch (e) {
          logger.w('Failed to refresh taxpayer, using local data', e);
          // Fall through to local data
        }
      }
      
      // Get from local DB
      return await _localDB.getTaxpayer(id);
      
    } catch (e) {
      logger.e('Error getting taxpayer', e);
      rethrow;
    }
  }

  // Delete payment (works both online and offline)
  Future<void> deletePayment(String paymentId) async {
    try {
      // If online, try to delete from server
      if (_isOnline) {
        try {
          await apiService.deletePayment(paymentId);
          // Also delete from local DB
          await _localDB.deletePayment(paymentId);
          return;
        } catch (e) {
          logger.w('Online delete failed, falling back to offline mode', e);
          // Fall through to offline delete
        }
      }
      
      // If offline or online delete failed, mark for deletion in local DB
      await _localDB.markForDeletion('payments', paymentId);
      
      // Add to sync queue for when back online
      await _localDB.addToSyncQueue(
        'payments',
        paymentId,
        'delete',
        {'id': paymentId},
      );
      
    } catch (e) {
      logger.e('Error deleting payment', e);
      rethrow;
    }
  }

  // Sync all pending changes
  Future<void> syncAllData() async {
    if (!_isOnline) {
      logger.i('Device is offline, cannot sync data');
      return;
    }
    
    await syncService.syncData();
  }

  // Get sync status
  Future<Map<String, dynamic>> getSyncStatus() async {
    final pendingSyncs = await _localDB.getPendingSyncItems();
    
    return {
      'isOnline': _isOnline,
      'pendingSyncs': pendingSyncs.length,
      'lastSync': await _localDB.getLastSyncTime(),
    };
  }

  // Clear all local data (use with caution!)
  Future<void> clearLocalData() async {
    await _localDB.clearAllData();
  }

  // Dispose resources
  void dispose() {
    _connectivityController.close();
  }
}

// Singleton instance
final offlineService = OfflineService();
