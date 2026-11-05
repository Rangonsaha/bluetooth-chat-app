enum MessageDeliveryStatus {
  pending,
  sent,
  delivered,
  read,
}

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

enum FrameType {
  chat,
  ack,
  readAck,
  typing,
  reaction,
  delete,
  file,
  fileEnd,
  callOffer,
  callAccept,
  callReject,
  callEnd,
  unknown,
}

enum CallPhase {
  idle,
  connecting,
  outgoing,
  incoming,
  active,
  ended,
}

enum CallEndReason {
  hungUp,
  cancelled,
  declined,
  busy,
  noAnswer,
  missed,
  connectionLost,
  micUnavailable,
  failed,
}

enum PeerConnection {
  connected,
  connecting,
  reconnecting,
  disconnected,
  bluetoothOff,
}

enum AttachmentSource {
  gallery,
  camera,
  video,
  document,
}

enum ChatMenu {
  connect,
  disconnect,
  devices,
}

enum NoticeTone {
  info,
  success,
  warning,
  danger,
}