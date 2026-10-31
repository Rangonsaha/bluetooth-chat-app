import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:flutter_classic_bluetooth/flutter_classic_bluetooth.dart';

abstract class BluetoothRepository {
  Future<bool> checkAndRequestPermissions();
  Future<bool> isBluetoothEnabled();
  Future<bool> enableBluetooth();
  Stream<BtcAdapterState> get adapterState;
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
  Stream<bool> get connectionStateStream;
  Future<void> sendMessage(String message);
  Future<void> startServer();
  Future<void> stopServer();
}
