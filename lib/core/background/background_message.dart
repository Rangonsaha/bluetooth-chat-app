/// A chat message received by the native background service while the app was closed.
class BackgroundMessage {
  final String address;
  final String senderName;
  final String text;
  final DateTime timestamp;

  const BackgroundMessage({
    required this.address,
    required this.senderName,
    required this.text,
    required this.timestamp,
  });

  factory BackgroundMessage.fromMap(Map<dynamic, dynamic> map) {
    return BackgroundMessage(
      address: map['address'] as String,
      senderName: (map['name'] as String?) ?? (map['address'] as String),
      text: map['text'] as String,
      timestamp: DateTime.fromMillisecondsSinceEpoch((map['timestamp'] as num).toInt()),
    );
  }
}
