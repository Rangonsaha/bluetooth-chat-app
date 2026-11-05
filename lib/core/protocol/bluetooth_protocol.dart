import 'dart:convert';
import 'package:bluetooth_chat_app/core/encryption/encryption_service.dart';

enum FrameType {
  chat,
  ack,
  readAck,
  typing,
  reaction,
  delete,
  /// Announces an attachment: id, name, size, kind, chunk count. The bytes
  /// follow as `EFC:` chunk lines (see FileChunkCodec), then [fileEnd].
  file,
  fileEnd,
  /// Voice call signalling. Payload carries `callId`; audio itself flows as
  /// `EAC:` lines (see AudioFrameCodec) while the call is active.
  callOffer,
  callAccept,
  callReject,
  callEnd,
  unknown,
}

class BluetoothFrame {
  final FrameType type;
  final String senderAddress;
  final String senderName;
  final int timestamp;
  final Map<String, dynamic> payload;

  const BluetoothFrame({
    required this.type,
    required this.senderAddress,
    required this.senderName,
    required this.timestamp,
    required this.payload,
  });

  Map<String, dynamic> toJson() {
    return {
      'type': type.name,
      'senderAddress': senderAddress,
      'senderName': senderName,
      'timestamp': timestamp,
      'payload': payload,
    };
  }

  static BluetoothFrame? parse(String rawText, List<int> keyBytes) {
    final decrypted = EncryptionService.decrypt(rawText, keyBytes);
    if (decrypted.isEmpty) return null;

    try {
      final Map<String, dynamic> map = jsonDecode(decrypted);
      final typeStr = map['type'] as String?;
      final frameType = FrameType.values.firstWhere(
        (e) => e.name == typeStr,
        orElse: () => FrameType.unknown,
      );

      return BluetoothFrame(
        type: frameType,
        senderAddress: (map['senderAddress'] as String?) ?? '',
        senderName: (map['senderName'] as String?) ?? 'Peer',
        timestamp: (map['timestamp'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        payload: (map['payload'] as Map<String, dynamic>?) ?? {},
      );
    } catch (_) {
      // Fallback for legacy plain text messages
      return BluetoothFrame(
        type: FrameType.chat,
        senderAddress: '',
        senderName: 'Peer',
        timestamp: DateTime.now().millisecondsSinceEpoch,
        payload: {
          'id': DateTime.now().millisecondsSinceEpoch.toString(),
          'text': decrypted,
        },
      );
    }
  }

  static String encode(BluetoothFrame frame, List<int> keyBytes) {
    final jsonStr = jsonEncode(frame.toJson());
    return EncryptionService.encrypt(jsonStr, keyBytes);
  }
}
