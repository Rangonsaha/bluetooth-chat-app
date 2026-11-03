class ConversationEntity {
  final String address;
  final String name;
  final String lastMessage;
  final DateTime lastTimestamp;
  final int unreadCount;
  final bool isConnected;

  const ConversationEntity({
    required this.address,
    required this.name,
    required this.lastMessage,
    required this.lastTimestamp,
    this.unreadCount = 0,
    this.isConnected = false,
  });

  ConversationEntity copyWith({
    String? address,
    String? name,
    String? lastMessage,
    DateTime? lastTimestamp,
    int? unreadCount,
    bool? isConnected,
  }) {
    return ConversationEntity(
      address: address ?? this.address,
      name: name ?? this.name,
      lastMessage: lastMessage ?? this.lastMessage,
      lastTimestamp: lastTimestamp ?? this.lastTimestamp,
      unreadCount: unreadCount ?? this.unreadCount,
      isConnected: isConnected ?? this.isConnected,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'address': address,
      'name': name,
      'last_message': lastMessage,
      'last_timestamp': lastTimestamp.millisecondsSinceEpoch,
      'unread_count': unreadCount,
    };
  }

  factory ConversationEntity.fromMap(Map<String, dynamic> map, {bool isConnected = false}) {
    return ConversationEntity(
      address: map['address'] as String,
      name: (map['name'] as String?) ?? 'Bluetooth Device',
      lastMessage: (map['last_message'] as String?) ?? '',
      lastTimestamp: DateTime.fromMillisecondsSinceEpoch(map['last_timestamp'] as int),
      unreadCount: (map['unread_count'] as int?) ?? 0,
      isConnected: isConnected,
    );
  }
}
