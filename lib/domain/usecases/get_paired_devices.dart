import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:bluetooth_chat_app/domain/repositories/bluetooth_repository.dart';

class GetPairedDevices {
  final BluetoothRepository repository;

  GetPairedDevices(this.repository);

  Future<List<BluetoothDeviceEntity>> call() {
    return repository.getPairedDevices();
  }
}
