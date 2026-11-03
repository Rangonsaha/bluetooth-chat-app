enum MessageDeliveryStatus {
  pending,
  sent,
  delivered,
  read,
}

class ChatMessage {
  final String id;
  final String conversationAddress;
  final String text;
  final bool isMe;
  final DateTime timestamp;
  final MessageDeliveryStatus status;
  final String? reaction;
  final String? replyToId;
  final String? replyToText;
  final String? replyToSender;
  final bool isDeleted;

  const ChatMessage({
    required this.id,
    required this.conversationAddress,
    required this.text,
    required this.isMe,
    required this.timestamp,
    this.status = MessageDeliveryStatus.pending,
    this.reaction,
    this.replyToId,
    this.replyToText,
    this.replyToSender,
    this.isDeleted = false,
  });

  bool get isPending => status == MessageDeliveryStatus.pending;

  ChatMessage copyWith({
    String? id,
    String? conversationAddress,
    String? text,
    bool? isMe,
    DateTime? timestamp,
    MessageDeliveryStatus? status,
    String? reaction,
    String? replyToId,
    String? replyToText,
    String? replyToSender,
    bool? isDeleted,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      conversationAddress: conversationAddress ?? this.conversationAddress,
      text: text ?? this.text,
      isMe: isMe ?? this.isMe,
      timestamp: timestamp ?? this.timestamp,
      status: status ?? this.status,
      reaction: reaction ?? this.reaction,
      replyToId: replyToId ?? this.replyToId,
      replyToText: replyToText ?? this.replyToText,
      replyToSender: replyToSender ?? this.replyToSender,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'conversation_address': conversationAddress,
      'text': text,
      'is_me': isMe ? 1 : 0,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'status': status.name,
      'reaction': reaction,
      'reply_to_id': replyToId,
      'reply_to_text': replyToText,
      'reply_to_sender': replyToSender,
      'is_deleted': isDeleted ? 1 : 0,
    };
  }

  factory ChatMessage.fromMap(Map<String, dynamic> map) {
    return ChatMessage(
      id: map['id'] as String,
      conversationAddress: (map['conversation_address'] as String?) ?? '',
      text: map['text'] as String,
      isMe: (map['is_me'] as int) == 1,
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int),
      status: MessageDeliveryStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => MessageDeliveryStatus.sent,
      ),
      reaction: map['reaction'] as String?,
      replyToId: map['reply_to_id'] as String?,
      replyToText: map['reply_to_text'] as String?,
      replyToSender: map['reply_to_sender'] as String?,
      isDeleted: (map['is_deleted'] as int?) == 1,
    );
  }
}
