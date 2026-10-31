import 'package:bluetooth_chat_app/domain/repositories/bluetooth_repository.dart';

class ListenMessages {
  final BluetoothRepository repository;

  ListenMessages(this.repository);

  Stream<String> call() {
    return repository.messages;
  }
}
