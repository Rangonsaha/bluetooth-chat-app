import 'package:bluetooth_chat_app/domain/repositories/bluetooth_repository.dart';

class SendMessage {
  final BluetoothRepository repository;

  SendMessage(this.repository);

  Future<void> call(String message) {
    return repository.sendMessage(message);
  }
}
