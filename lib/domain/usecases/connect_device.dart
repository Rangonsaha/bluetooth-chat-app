import 'package:bluetooth_chat_app/domain/repositories/bluetooth_repository.dart';

class ConnectDevice {
  final BluetoothRepository repository;

  ConnectDevice(this.repository);

  Future<void> call(String address) {
    return repository.connect(address);
  }
}
