import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:property_tax_app/services/local_database_service.dart';
import 'package:property_tax_app/services/api_service.dart';
import 'package:property_tax_app/models/payment.dart';
import 'package:property_tax_app/models/taxpayer.dart';
import 'package:property_tax_app/utils/logger.dart';

class SyncService {
  final LocalDatabaseService _localDB = localDB;
  final ApiService _apiService = ApiService();
  Timer? _syncTimer;
  bool _isSyncing = false;
  final StreamController<SyncStatus> _syncStatusController = 
      StreamController<SyncStatus>.broadcast();

  // Singleton pattern
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal() {
    _init();
  }

  // Getters
  Stream<SyncStatus> get syncStatus => _syncStatusController.stream;
  bool get isSyncing => _isSyncing;

  // Initialize the sync service
  void _init() {
    // Check for connectivity changes
    Connectivity().onConnectivityChanged.listen((result) {
      if (result != ConnectivityResult.none) {
        startAutoSync();
      } else {
        stopAutoSync();
      }
    });
  }

  // Start auto-sync with a specified interval (default: 5 minutes)
  void startAutoSync({Duration interval = const Duration(minutes: 5) {
    stopAutoSync(); // Stop any existing timer
    _syncTimer = Timer.periodic(interval, (_) => syncData());
    syncData(); // Initial sync
  }

  // Stop auto-sync
  void stopAutoSync() {
    _syncTimer?.cancel();
    _syncTimer = null;
  }

  // Main sync method
  Future<void> syncData() async {
    if (_isSyncing) return;
    
    try {
      _isSyncing = true;
      _notifyStatus(SyncStatus.syncing);
      
      // Check connectivity
      final isConnected = await _localDB.isConnected();
      if (!isConnected) {
        _notifyStatus(SyncStatus.offline);
        return;
      }

      // Sync taxpayers first
      await _syncTaxpayers();
      
      // Sync payments
      await _syncPayments();
      
      // Process sync queue
      await _processSyncQueue();
      
      _notifyStatus(SyncStatus.completed);
    } catch (e) {
      logger.e('Error during sync: $e');
      _notifyStatus(SyncStatus.failed);
    } finally {
      _isSyncing = false;
    }
  }

  // Sync taxpayers
  Future<void> _syncTaxpayers() async {
    try {
      // Get unsynced taxpayers from local DB
      final unsyncedTaxpayers = await _localDB.getUnsyncedTaxpayers();
      
      // Upload to server
      for (final taxpayer in unsyncedTaxpayers) {
        try {
          final savedTaxpayer = await _apiService.saveTaxpayer(taxpayer);
          
          // Update local record with server ID and mark as synced
          await _localDB.updateTaxpayerSyncStatus(
            taxpayer.id, 
            savedTaxpayer.id, 
            true
          );
        } catch (e) {
          logger.e('Error syncing taxpayer ${taxpayer.id}: $e');
          // Will retry in next sync
        }
      }
      
      // Fetch latest taxpayers from server
      await _fetchLatestTaxpayers();
      
    } catch (e) {
      logger.e('Error in _syncTaxpayers: $e');
      rethrow;
    }
  }

  // Sync payments
  Future<void> _syncPayments() async {
    try {
      // Get unsynced payments from local DB
      final unsyncedPayments = await _localDB.getUnsyncedPayments();
      
      // Upload to server
      for (final payment in unsyncedPayments) {
        try {
          final savedPayment = await _apiService.savePayment(payment);
          
          // Update local record with server ID and mark as synced
          await _localDB.updatePaymentSyncStatus(
            payment.id, 
            savedPayment.id, 
            true
          );
          
          // Generate and upload receipt
          if (savedPayment.receiptUrl == null) {
            await _generateAndUploadReceipt(savedPayment);
          }
          
        } catch (e) {
          logger.e('Error syncing payment ${payment.id}: $e');
          // Will retry in next sync
        }
      }
      
      // Fetch latest payments from server
      await _fetchLatestPayments();
      
    } catch (e) {
      logger.e('Error in _syncPayments: $e');
      rethrow;
    }
  }

  // Process sync queue (for other operations)
  Future<void> _processSyncQueue() async {
    try {
      final pendingItems = await _localDB.getPendingSyncItems();
      
      for (final item in pendingItems) {
        try {
          bool success = false;
          
          switch (item['action']) {
            case 'update_taxpayer':
              // Handle taxpayer update
              break;
            case 'delete_taxpayer':
              // Handle taxpayer deletion
              break;
            // Add other actions as needed
          }
          
          // Update sync status
          await _localDB.updateSyncAttempt(
            item['id'],
            success,
          );
          
        } catch (e) {
          logger.e('Error processing sync item ${item['id']}: $e');
          // Will retry in next sync
        }
      }
      
    } catch (e) {
      logger.e('Error in _processSyncQueue: $e');
      rethrow;
    }
  }

  // Fetch latest taxpayers from server
  Future<void> _fetchLatestTaxpayers() async {
    try {
      final lastSync = await _localDB.getLastSyncTime('taxpayers');
      final taxpayers = await _apiService.getTaxpayers(updatedAfter: lastSync);
      
      // Save to local DB
      for (final taxpayer in taxpayers) {
        await _localDB.upsertTaxpayer(taxpayer);
      }
      
      // Update last sync time
      await _localDB.setLastSyncTime('taxpayers');
      
    } catch (e) {
      logger.e('Error in _fetchLatestTaxpayers: $e');
      rethrow;
    }
  }

  // Fetch latest payments from server
  Future<void> _fetchLatestPayments() async {
    try {
      final lastSync = await _localDB.getLastSyncTime('payments');
      final payments = await _apiService.getPayments(updatedAfter: lastSync);
      
      // Save to local DB
      for (final payment in payments) {
        await _localDB.upsertPayment(payment);
      }
      
      // Update last sync time
      await _localDB.setLastSyncTime('payments');
      
    } catch (e) {
      logger.e('Error in _fetchLatestPayments: $e');
      rethrow;
    }
  }

  // Generate and upload receipt
  Future<void> _generateAndUploadReceipt(Payment payment) async {
    try {
      // Get taxpayer details
      final taxpayer = await _localDB.getTaxpayer(payment.taxpayerId);
      if (taxpayer == null) {
        logger.w('Taxpayer not found for payment ${payment.id}');
        return;
      }
      
      // Get collector details (current user)
      final collector = await _localDB.getCurrentUser();
      if (collector == null) {
        logger.w('Current user not found');
        return;
      }
      
      // Generate PDF receipt
      final pdfBytes = await ReceiptService.generateReceiptPdf(
        payment: payment,
        taxpayer: taxpayer,
        collector: collector,
      );
      
      // Upload to storage
      final receiptUrl = await _apiService.uploadReceipt(
        paymentId: payment.id,
        pdfBytes: pdfBytes,
      );
      
      // Update payment with receipt URL
      await _apiService.updatePaymentReceipt(payment.id, receiptUrl);
      
    } catch (e) {
      logger.e('Error generating/uploading receipt: $e');
      rethrow;
    }
  }

  // Notify sync status to listeners
  void _notifyStatus(SyncStatus status) {
    if (!_syncStatusController.isClosed) {
      _syncStatusController.add(status);
    }
  }

  // Dispose resources
  void dispose() {
    stopAutoSync();
    _syncStatusController.close();
  }
}

// Sync status enum
enum SyncStatus {
  syncing,
  completed,
  failed,
  offline,
  queued,
}

// Singleton instance
final syncService = SyncService();
