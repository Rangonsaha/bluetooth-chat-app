import 'package:bluetooth_chat_app/data/datasources/bluetooth_datasource.dart';
import 'package:bluetooth_chat_app/data/models/bluetooth_device_model.dart';
import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:bluetooth_chat_app/domain/repositories/bluetooth_repository.dart';
import 'package:flutter_classic_bluetooth/flutter_classic_bluetooth.dart';

class BluetoothRepositoryImpl implements BluetoothRepository {
  final BluetoothDataSource dataSource;
  BluetoothRepositoryImpl(this.dataSource);

  @override
  Future<bool> checkAndRequestPermissions() {
    return dataSource.checkAndRequestPermissions();
  }

  @override
  Future<bool> isBluetoothEnabled() {
    return dataSource.isBluetoothEnabled();
  }

  @override
  Future<bool> enableBluetooth() {
    return dataSource.enableBluetooth();
  }

  @override
  Future<String?> getAdapterName() {
    return dataSource.getAdapterName();
  }

  @override
  Future<String?> getAdapterAddress() {
    return dataSource.getAdapterAddress();
  }

  @override
  Future<bool> setDiscoverable({int durationSeconds = 120}) {
    return dataSource.setDiscoverable(durationSeconds: durationSeconds);
  }

  @override
  Stream<BtcAdapterState> get adapterState => dataSource.adapterState;

  @override
  Stream<BtcDevice> get discoveryResults => dataSource.discoveryResults;

  @override
  Future<void> startDiscovery() {
    return dataSource.startDiscovery();
  }

  @override
  Future<void> stopDiscovery() {
    return dataSource.stopDiscovery();
  }

  @override
  Future<bool> isLocationServiceRequired() {
    return dataSource.isLocationServiceRequired();
  }

  @override
  Future<bool> isLocationServiceEnabled() {
    return dataSource.isLocationServiceEnabled();
  }

  @override
  Future<bool> openLocationSettings() {
    return dataSource.openLocationSettings();
  }

  @override
  Future<bool> openAppSettings() {
    return dataSource.openAppSettings();
  }

  @override
  Future<List<BluetoothDeviceEntity>> scanDevices() async {
    final devices = await dataSource.scanDevices();
    return devices.map((device) {
      return BluetoothDeviceModel.fromBtcDevice(device, isPaired: false);
    }).toList();
  }

  @override
  Future<List<BluetoothDeviceEntity>> getPairedDevices() async {
    final devices = await dataSource.getPairedDevices();
    return devices.map((device) {
      return BluetoothDeviceModel.fromBtcDevice(device, isPaired: true);
    }).toList();
  }

  @override
  Future<bool> bondDevice(String address) {
    return dataSource.bondDevice(address);
  }

  @override
  Future<void> connect(String address) {
    return dataSource.connect(address);
  }

  @override
  Future<void> disconnect() {
    return dataSource.disconnect();
  }

  @override
  Stream<String> get messages => dataSource.messages;

  @override
  Stream<ConnectionStatus> get connectionStateStream => dataSource.connectionState;

  @override
  Future<void> sendMessage(String message) {
    return dataSource.sendMessage(message);
  }

  @override
  Future<void> startServer() {
    return dataSource.startServer();
  }

  @override
  Future<void> stopServer() {
    return dataSource.stopServer();
  }
}
