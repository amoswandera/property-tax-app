import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:bluetooth_print/bluetooth_print_model.dart';
import '../../services/bluetooth_print_service.dart';
import '../../utils/logger.dart';

class BluetoothPrinterScreen extends StatefulWidget {
  const BluetoothPrinterScreen({super.key});

  @override
  State<BluetoothPrinterScreen> createState() => _BluetoothPrinterScreenState();
}

class _BluetoothPrinterScreenState extends State<BluetoothPrinterScreen> {
  final BluetoothPrintService _bluetoothService = BluetoothPrintService();
  bool _isScanning = false;
  bool _isInitializing = false;

  @override
  void initState() {
    super.initState();
    _initializeBluetooth();
  }

  Future<void> _initializeBluetooth() async {
    setState(() {
      _isInitializing = true;
    });

    try {
      await _bluetoothService.initialize();
    } catch (e) {
      Logger.error('Failed to initialize Bluetooth: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to initialize Bluetooth: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() {
        _isInitializing = false;
      });
    }
  }

  Future<void> _startScan() async {
    setState(() {
      _isScanning = true;
    });

    try {
      await _bluetoothService.startScan();
      // Wait for scan to complete
      await Future.delayed(const Duration(seconds: 10));
    } catch (e) {
      Logger.error('Failed to start Bluetooth scan: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to scan for devices: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() {
        _isScanning = false;
      });
    }
  }

  Future<void> _connectToDevice(BluetoothDevice device) async {
    try {
      final success = await _bluetoothService.connectToDevice(device);
      
      if (mounted) {
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Connected to ${device.name}'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context, true); // Return success
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to connect to ${device.name}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      Logger.error('Connection error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Connection error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _disconnect() async {
    await _bluetoothService.disconnect();
    setState(() {});
  }

  Future<void> _testPrint() async {
    try {
      final success = await _bluetoothService.testPrint();
      
      if (mounted) {
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Test print successful!'),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Test print failed'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      Logger.error('Test print error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Test print error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bluetooth Printer'),
        actions: [
          if (_bluetoothService.isConnected)
            IconButton(
              icon: const Icon(Icons.print),
              onPressed: _testPrint,
              tooltip: 'Test Print',
            ),
        ],
      ),
      body: _isInitializing
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Initializing Bluetooth...'),
                ],
              ),
            )
          : Column(
              children: [
                // Connection Status
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  color: _bluetoothService.isConnected ? Colors.green[100] : Colors.grey[200],
                  child: Row(
                    children: [
                      Icon(
                        _bluetoothService.isConnected ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
                        color: _bluetoothService.isConnected ? Colors.green : Colors.grey,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _bluetoothService.isConnected
                              ? 'Connected to ${_bluetoothService.connectedDevice?.name ?? 'Unknown Device'}'
                              : 'No device connected',
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            color: _bluetoothService.isConnected ? Colors.green[800] : Colors.grey[700],
                          ),
                        ),
                      ),
                      if (_bluetoothService.isConnected)
                        TextButton(
                          onPressed: _disconnect,
                          child: const Text('DISCONNECT'),
                        ),
                    ],
                  ),
                ),
                
                // Scan Button
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isScanning ? null : _startScan,
                      icon: _isScanning
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.search),
                      label: Text(_isScanning ? 'Scanning...' : 'Scan for Devices'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.all(16),
                      ),
                    ),
                  ),
                ),
                
                // Devices List
                Expanded(
                  child: _bluetoothService.devices.isEmpty && !_isScanning
                      ? const Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.bluetooth_searching, size: 64, color: Colors.grey),
                              SizedBox(height: 16),
                              Text(
                                'No devices found',
                                style: TextStyle(fontSize: 18, color: Colors.grey),
                              ),
                              SizedBox(height: 8),
                              Text(
                                'Tap "Scan for Devices" to search for printers',
                                style: TextStyle(color: Colors.grey),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          itemCount: _bluetoothService.devices.length,
                          itemBuilder: (context, index) {
                            final device = _bluetoothService.devices[index];
                            final isConnected = _bluetoothService.connectedDevice?.address == device.address;
                            
                            return Card(
                              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                              child: ListTile(
                                leading: Icon(
                                  Icons.print,
                                  color: isConnected ? Colors.green : Colors.blue,
                                ),
                                title: Text(
                                  device.name ?? 'Unknown Device',
                                  style: const TextStyle(fontWeight: FontWeight.w500),
                                ),
                                subtitle: Text(device.address),
                                trailing: isConnected
                                    ? const Icon(Icons.check_circle, color: Colors.green)
                                    : ElevatedButton(
                                        onPressed: () => _connectToDevice(device),
                                        child: const Text('CONNECT'),
                                      ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }

  @override
  void dispose() {
    _bluetoothService.dispose();
    super.dispose();
  }
}
