enum MessageDeliveryStatus {
  pending,
  sent,
  delivered,
  read,
}

/// What a message carries besides text.
enum AttachmentKind {
  image,
  video,
  audio,
  document;

  static AttachmentKind? fromName(String? name) {
    if (name == null) return null;
    for (final k in values) {
      if (k.name == name) return k;
    }
    return null;
  }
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

  /// Attachment metadata. [attachmentPath] is the local file; it is null on the
  /// receiving side until the whole file has arrived.
  final AttachmentKind? attachmentKind;
  final String? attachmentName;
  final int? attachmentSize;
  final String? attachmentPath;

  /// Length of a voice message.
  final int? attachmentDurationMs;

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
    this.attachmentKind,
    this.attachmentName,
    this.attachmentSize,
    this.attachmentPath,
    this.attachmentDurationMs,
  });

  bool get isPending => status == MessageDeliveryStatus.pending;
  bool get hasAttachment => attachmentKind != null;

  /// One-line summary used in conversation list, notifications and reply quotes.
  String get previewText {
    if (isDeleted) return 'Message deleted';
    final caption = text.trim();
    final label = switch (attachmentKind) {
      AttachmentKind.image => '📷 Photo',
      AttachmentKind.video => '🎥 Video',
      AttachmentKind.audio => '🎤 Voice message',
      AttachmentKind.document => '📄 ${attachmentName ?? 'Document'}',
      null => null,
    };
    if (label == null) return text;
    return caption.isEmpty ? label : '$label · $caption';
  }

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
    AttachmentKind? attachmentKind,
    String? attachmentName,
    int? attachmentSize,
    String? attachmentPath,
    int? attachmentDurationMs,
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
      attachmentKind: attachmentKind ?? this.attachmentKind,
      attachmentName: attachmentName ?? this.attachmentName,
      attachmentSize: attachmentSize ?? this.attachmentSize,
      attachmentPath: attachmentPath ?? this.attachmentPath,
      attachmentDurationMs: attachmentDurationMs ?? this.attachmentDurationMs,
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
      'attachment_kind': attachmentKind?.name,
      'attachment_name': attachmentName,
      'attachment_size': attachmentSize,
      'attachment_path': attachmentPath,
      'attachment_duration_ms': attachmentDurationMs,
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
      attachmentKind: AttachmentKind.fromName(map['attachment_kind'] as String?),
      attachmentName: map['attachment_name'] as String?,
      attachmentSize: map['attachment_size'] as int?,
      attachmentPath: map['attachment_path'] as String?,
      attachmentDurationMs: map['attachment_duration_ms'] as int?,
    );
  }
}
