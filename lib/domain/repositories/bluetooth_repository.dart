import 'package:bluetooth_chat_app/data/datasources/bluetooth_datasource.dart';
import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:flutter_classic_bluetooth/flutter_classic_bluetooth.dart';

abstract class BluetoothRepository {
  Future<bool> checkAndRequestPermissions();
  Future<bool> isBluetoothEnabled();
  Future<bool> enableBluetooth();
  Future<String?> getAdapterName();
  Future<String?> getAdapterAddress();
  Future<bool> setDiscoverable({int durationSeconds = 120});
  Stream<BtcAdapterState> get adapterState;
  Stream<BtcDevice> get discoveryResults;
  Future<void> startDiscovery();
  Future<void> stopDiscovery();
  Future<bool> isLocationServiceRequired();
  Future<bool> isLocationServiceEnabled();
  Future<bool> openLocationSettings();
  Future<bool> openAppSettings();
  Future<List<BluetoothDeviceEntity>> scanDevices();
  Future<List<BluetoothDeviceEntity>> getPairedDevices();
  Future<bool> bondDevice(String address);
  Future<void> connect(String address);
  Future<void> disconnect();
  Stream<String> get messages;
  Stream<ConnectionStatus> get connectionStateStream;
  Future<void> sendMessage(String message);
  Future<void> startServer();
  Future<void> stopServer();
}