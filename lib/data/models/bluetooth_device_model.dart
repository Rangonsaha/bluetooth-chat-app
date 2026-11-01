import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:flutter_classic_bluetooth/flutter_classic_bluetooth.dart';

class BluetoothDeviceModel extends BluetoothDeviceEntity {
  const BluetoothDeviceModel({
    required super.name,
    required super.address,
    super.isPaired = false,
    super.rssi,
  });

  factory BluetoothDeviceModel.fromBtcDevice(BtcDevice device, {bool isPaired = false}) {
    final rawName = device.name ?? device.alias;
    final validName = (rawName != null && rawName.trim().isNotEmpty && rawName.trim() != device.address)
        ? rawName.trim()
        : '';

    return BluetoothDeviceModel(
      name: validName,
      address: device.address,
      isPaired: isPaired,
      rssi: device.rssi,
    );
  }
}
