import 'dart:typed_data';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:bluetooth_print/bluetooth_print.dart';
import 'package:bluetooth_print/bluetooth_print_model.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:property_tax_app/models/payment.dart';
import 'package:property_tax_app/models/taxpayer.dart';
import 'package:property_tax_app/models/user.dart' as app_user;
import 'package:property_tax_app/services/receipt_service.dart';
import 'package:property_tax_app/utils/logger.dart';
import 'package:intl/intl.dart';

class BluetoothPrintService {
  static final BluetoothPrintService _instance = BluetoothPrintService._internal();
  factory BluetoothPrintService() => _instance;
  BluetoothPrintService._internal();

  BluetoothPrint? _bluetoothPrint;
  bool _isConnected = false;
  BluetoothDevice? _connectedDevice;
  List<BluetoothDevice> _devices = [];

  bool get isConnected => _isConnected;
  BluetoothDevice? get connectedDevice => _connectedDevice;
  List<BluetoothDevice> get devices => _devices;

  Future<void> initialize() async {
    try {
      _bluetoothPrint = BluetoothPrint.instance;
      
      // Request necessary permissions
      if (Platform.isAndroid) {
        await _requestPermissions();
      }
      
      // Listen for connection state changes
      _bluetoothPrint!.state.listen((state) {
        Logger.info('Bluetooth state: $state');
        if (state == BluetoothPrint.CONNECTED) {
          _isConnected = true;
        } else {
          _isConnected = false;
          _connectedDevice = null;
        }
      });
      
      // Listen for discovered devices
      _bluetoothPrint!.scanResults.listen((results) {
        _devices = results;
        Logger.info('Found ${results.length} Bluetooth devices');
      });
      
    } catch (e) {
      Logger.error('Failed to initialize Bluetooth service: $e');
      rethrow;
    }
  }

  Future<void> _requestPermissions() async {
    final permissions = [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.bluetoothAdvertise,
      Permission.location,
    ];

    for (final permission in permissions) {
      final status = await permission.request();
      if (status != PermissionStatus.granted) {
        Logger.warn('Permission $permission not granted');
      }
    }
  }

  Future<void> startScan() async {
    try {
      if (_bluetoothPrint == null) {
        throw Exception('Bluetooth service not initialized');
      }
      
      await _bluetoothPrint!.startScan(timeout: Duration(seconds: 10));
      Logger.info('Started Bluetooth device scan');
    } catch (e) {
      Logger.error('Failed to start Bluetooth scan: $e');
      rethrow;
    }
  }

  Future<void> stopScan() async {
    try {
      await _bluetoothPrint?.stopScan();
      Logger.info('Stopped Bluetooth device scan');
    } catch (e) {
      Logger.error('Failed to stop Bluetooth scan: $e');
    }
  }

  Future<bool> connectToDevice(BluetoothDevice device) async {
    try {
      if (_bluetoothPrint == null) {
        throw Exception('Bluetooth service not initialized');
      }
      
      await _bluetoothPrint!.connect(device);
      _connectedDevice = device;
      _isConnected = true;
      
      Logger.info('Connected to Bluetooth device: ${device.name}');
      return true;
    } catch (e) {
      Logger.error('Failed to connect to Bluetooth device: $e');
      _isConnected = false;
      _connectedDevice = null;
      return false;
    }
  }

  Future<void> disconnect() async {
    try {
      await _bluetoothPrint?.disconnect();
      _isConnected = false;
      _connectedDevice = null;
      Logger.info('Disconnected from Bluetooth device');
    } catch (e) {
      Logger.error('Failed to disconnect from Bluetooth device: $e');
    }
  }

  Future<bool> printReceipt({
    required Payment payment,
    required Taxpayer taxpayer,
    required app_user.User collector,
  }) async {
    try {
      if (!_isConnected || _connectedDevice == null) {
        throw Exception('No Bluetooth device connected');
      }

      // Generate receipt content for thermal printer
      final receiptContent = _generateThermalReceiptContent(
        payment: payment,
        taxpayer: taxpayer,
        collector: collector,
      );

      // Send to Bluetooth printer
      await _bluetoothPrint!.printReceipt(receiptContent);
      
      Logger.info('Receipt printed successfully via Bluetooth');
      return true;
    } catch (e) {
      Logger.error('Failed to print receipt via Bluetooth: $e');
      return false;
    }
  }

  List<LineText> _generateThermalReceiptContent({
    required Payment payment,
    required Taxpayer taxpayer,
    required app_user.User collector,
  }) {
    final List<LineText> receiptLines = [];
    
    // Header
    receiptLines.add(LineText(
      type: LineText.TYPE_TEXT,
      content: 'PROPERTY TAX DEPARTMENT',
      weight: 1,
      align: LineText.ALIGN_CENTER,
      linefeed: 1,
    ));
    
    receiptLines.add(LineText(
      type: LineText.TYPE_TEXT,
      content: 'Official Receipt',
      weight: 0,
      align: LineText.ALIGN_CENTER,
      linefeed: 1,
    ));
    
    receiptLines.add(LineText(
      type: LineText.TYPE_DIVIDER,
      weight: 1,
      linefeed: 1,
    ));
    
    // Receipt Number and Date
    receiptLines.add(LineText(
      type: LineText.TYPE_TEXT,
      content: 'Receipt #: ${payment.receiptNumber}',
      weight: 0,
      align: LineText.ALIGN_LEFT,
      linefeed: 1,
    ));
    
    receiptLines.add(LineText(
      type: LineText.TYPE_TEXT,
      content: 'Date: ${DateFormat('MMM d, y h:mm a').format(payment.paymentDate)}',
      weight: 0,
      align: LineText.ALIGN_LEFT,
      linefeed: 1,
    ));
    
    receiptLines.add(LineText(
      type: LineText.TYPE_DIVIDER,
      weight: 1,
      linefeed: 1,
    ));
    
    // Taxpayer Information
    receiptLines.add(LineText(
      type: LineText.TYPE_TEXT,
      content: 'TAXPAYER INFO',
      weight: 1,
      align: LineText.ALIGN_LEFT,
      linefeed: 1,
    ));
    
    receiptLines.add(LineText(
      type: LineText.TYPE_TEXT,
      content: 'Name: ${taxpayer.ownerName}',
      weight: 0,
      align: LineText.ALIGN_LEFT,
      linefeed: 1,
    ));
    
    if (taxpayer.propertyNumber.isNotEmpty) {
      receiptLines.add(LineText(
        type: LineText.TYPE_TEXT,
        content: 'Property #: ${taxpayer.propertyNumber}',
        weight: 0,
        align: LineText.ALIGN_LEFT,
        linefeed: 1,
      ));
    }
    
    if (taxpayer.address.isNotEmpty) {
      receiptLines.add(LineText(
        type: LineText.TYPE_TEXT,
        content: 'Address: ${taxpayer.address}',
        weight: 0,
        align: LineText.ALIGN_LEFT,
        linefeed: 1,
      ));
    }
    
    if (taxpayer.mobileNumber.isNotEmpty) {
      receiptLines.add(LineText(
        type: LineText.TYPE_TEXT,
        content: 'Mobile: ${taxpayer.mobileNumber}',
        weight: 0,
        align: LineText.ALIGN_LEFT,
        linefeed: 1,
      ));
    }
    
    receiptLines.add(LineText(
      type: LineText.TYPE_DIVIDER,
      weight: 1,
      linefeed: 1,
    ));
    
    // Payment Details
    receiptLines.add(LineText(
      type: LineText.TYPE_TEXT,
      content: 'PAYMENT DETAILS',
      weight: 1,
      align: LineText.ALIGN_LEFT,
      linefeed: 1,
    ));
    
    receiptLines.add(LineText(
      type: LineText.TYPE_TEXT,
      content: 'Type: ${payment.paymentType.name.toUpperCase()}',
      weight: 0,
      align: LineText.ALIGN_LEFT,
      linefeed: 1,
    ));
    
    if (payment.paymentType == PaymentType.paid) {
      receiptLines.add(LineText(
        type: LineText.TYPE_TEXT,
        content: 'Amount: ₹${payment.amount.toStringAsFixed(2)}',
        weight: 1,
        align: LineText.ALIGN_LEFT,
        linefeed: 1,
      ));
    }
    
    if (payment.paymentType == PaymentType.promise && payment.promiseDate != null) {
      receiptLines.add(LineText(
        type: LineText.TYPE_TEXT,
        content: 'Promise Date: ${payment.promiseDate}',
        weight: 0,
        align: LineText.ALIGN_LEFT,
        linefeed: 1,
      ));
    }
    
    if (payment.paymentType == PaymentType.refuse && payment.refuseReason != null) {
      receiptLines.add(LineText(
        type: LineText.TYPE_TEXT,
        content: 'Reason: ${payment.refuseReason}',
        weight: 0,
        align: LineText.ALIGN_LEFT,
        linefeed: 1,
      ));
    }
    
    receiptLines.add(LineText(
      type: LineText.TYPE_DIVIDER,
      weight: 1,
      linefeed: 1,
    ));
    
    // Collector Information
    receiptLines.add(LineText(
      type: LineText.TYPE_TEXT,
      content: 'COLLECTED BY: ${collector.name}',
      weight: 0,
      align: LineText.ALIGN_LEFT,
      linefeed: 1,
    ));
    
    receiptLines.add(LineText(
      type: LineText.TYPE_TEXT,
      content: 'Transaction ID: ${payment.transactionId}',
      weight: 0,
      align: LineText.ALIGN_LEFT,
      linefeed: 1,
    ));
    
    receiptLines.add(LineText(
      type: LineText.TYPE_DIVIDER,
      weight: 1,
      linefeed: 1,
    ));
    
    // Footer
    receiptLines.add(LineText(
      type: LineText.TYPE_TEXT,
      content: 'Thank you for your payment!',
      weight: 0,
      align: LineText.ALIGN_CENTER,
      linefeed: 1,
    ));
    
    receiptLines.add(LineText(
      type: LineText.TYPE_TEXT,
      content: 'This is an official receipt.',
      weight: 0,
      align: LineText.ALIGN_CENTER,
      linefeed: 1,
    ));
    
    receiptLines.add(LineText(
      type: LineText.TYPE_TEXT,
      content: '',
      weight: 0,
      align: LineText.ALIGN_CENTER,
      linefeed: 3,
    ));
    
    return receiptLines;
  }

  Future<bool> testPrint() async {
    try {
      if (!_isConnected || _connectedDevice == null) {
        throw Exception('No Bluetooth device connected');
      }

      final testLines = [
        LineText(
          type: LineText.TYPE_TEXT,
          content: 'TEST PRINT',
          weight: 1,
          align: LineText.ALIGN_CENTER,
          linefeed: 1,
        ),
        LineText(
          type: LineText.TYPE_TEXT,
          content: 'Bluetooth printer is working!',
          weight: 0,
          align: LineText.ALIGN_CENTER,
          linefeed: 1,
        ),
        LineText(
          type: LineText.TYPE_DIVIDER,
          weight: 1,
          linefeed: 1,
        ),
        LineText(
          type: LineText.TYPE_TEXT,
          content: 'Date: ${DateFormat('MMM d, y h:mm a').format(DateTime.now())}',
          weight: 0,
          align: LineText.ALIGN_LEFT,
          linefeed: 2,
        ),
      ];

      await _bluetoothPrint!.printReceipt(testLines);
      Logger.info('Test print successful');
      return true;
    } catch (e) {
      Logger.error('Test print failed: $e');
      return false;
    }
  }

  void dispose() {
    disconnect();
    _bluetoothPrint = null;
  }
}
