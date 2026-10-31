import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:bluetooth_chat_app/domain/repositories/bluetooth_repository.dart';

class ScanDevices {
  final BluetoothRepository repository;

  ScanDevices(this.repository);

  Future<List<BluetoothDeviceEntity>> call() {
    return repository.scanDevices();
  }
}
