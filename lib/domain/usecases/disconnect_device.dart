import 'package:bluetooth_chat_app/domain/repositories/bluetooth_repository.dart';

class DisconnectDevice {
  final BluetoothRepository repository;

  DisconnectDevice(this.repository);

  Future<void> call() {
    return repository.disconnect();
  }
}
