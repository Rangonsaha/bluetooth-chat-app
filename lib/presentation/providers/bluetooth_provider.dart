import 'dart:async';
import 'dart:io';
import 'package:bluetooth_chat_app/core/files/attachment_store.dart';
import 'package:bluetooth_chat_app/core/protocol/audio_frame_codec.dart';
import 'package:bluetooth_chat_app/core/protocol/file_chunk_codec.dart';
import 'package:bluetooth_chat_app/core/background/bluetooth_monitor_service.dart';
import 'package:bluetooth_chat_app/core/encryption/encryption_service.dart';
import 'package:bluetooth_chat_app/core/notifications/notification_service.dart';
import 'package:bluetooth_chat_app/core/protocol/bluetooth_protocol.dart';
import 'package:bluetooth_chat_app/data/datasources/bluetooth_datasource.dart';
import 'package:bluetooth_chat_app/data/datasources/chat_database.dart';
import 'package:bluetooth_chat_app/data/models/bluetooth_device_model.dart';
import 'package:bluetooth_chat_app/data/repositories/bluetooth_repository_impl.dart';
import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:bluetooth_chat_app/domain/entities/chat_message.dart';
import 'package:bluetooth_chat_app/domain/entities/conversation.dart';
import 'package:bluetooth_chat_app/domain/repositories/bluetooth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_classic_bluetooth/flutter_classic_bluetooth.dart';

final bluetoothProvider = NotifierProvider<BluetoothNotifier, BluetoothState>(
  BluetoothNotifier.new,
);

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService.instance,
);

const Object _undefined = Object();

/// A call signalling frame received from [peerAddress].
class CallSignalEvent {
  final BluetoothFrame frame;
  final String peerAddress;
  final String senderName;
  const CallSignalEvent(this.frame, this.peerAddress, this.senderName);
}

class BluetoothState {
  final bool isScanning;
  final bool isConnecting;
  final String? connectingDeviceAddress;
  final bool isConnected;
  final bool permissionGranted;
  final bool isBluetoothEnabled;
  final bool isLocationRequired;
  final bool isLocationEnabled;
  final String? localAdapterName;
  final String? localAdapterAddress;
  final String chatPassphrase;
  final BluetoothDeviceEntity? connectedDevice;
  final List<BluetoothDeviceEntity> devices;
  final List<BluetoothDeviceEntity> pairedDevices;
  final List<ConversationEntity> conversations;
  final Map<String, List<ChatMessage>> chatHistories;
  final Map<String, bool> peerTypingStatus;

  /// Attachment transfers in progress (message id -> 0..1), both directions.
  final Map<String, double> transferProgress;
  final String? activeChatAddress;
  final String? error;

  const BluetoothState({
    this.isScanning = false,
    this.isConnecting = false,
    this.connectingDeviceAddress,
    this.isConnected = false,
    this.permissionGranted = true,
    this.isBluetoothEnabled = true,
    this.isLocationRequired = false,
    this.isLocationEnabled = true,
    this.localAdapterName,
    this.localAdapterAddress,
    this.chatPassphrase = '',
    this.connectedDevice,
    this.devices = const [],
    this.pairedDevices = const [],
    this.conversations = const [],
    this.chatHistories = const {},
    this.peerTypingStatus = const {},
    this.transferProgress = const {},
    this.activeChatAddress,
    this.error,
  });

  List<ChatMessage> getMessagesFor(String? address) {
    if (address == null) return const [];
    return chatHistories[address] ?? const [];
  }

  bool isPeerTyping(String? address) {
    if (address == null) return false;
    return peerTypingStatus[address] ?? false;
  }

  BluetoothState copyWith({
    bool? isScanning,
    bool? isConnecting,
    Object? connectingDeviceAddress = _undefined,
    bool? isConnected,
    bool? permissionGranted,
    bool? isBluetoothEnabled,
    bool? isLocationRequired,
    bool? isLocationEnabled,
    String? localAdapterName,
    String? localAdapterAddress,
    String? chatPassphrase,
    BluetoothDeviceEntity? connectedDevice,
    List<BluetoothDeviceEntity>? devices,
    List<BluetoothDeviceEntity>? pairedDevices,
    List<ConversationEntity>? conversations,
    Map<String, List<ChatMessage>>? chatHistories,
    Map<String, bool>? peerTypingStatus,
    Map<String, double>? transferProgress,
    Object? activeChatAddress = _undefined,
    String? error,
  }) {
    return BluetoothState(
      isScanning: isScanning ?? this.isScanning,
      isConnecting: isConnecting ?? this.isConnecting,
      connectingDeviceAddress: connectingDeviceAddress == _undefined ? this.connectingDeviceAddress : connectingDeviceAddress as String?,
      isConnected: isConnected ?? this.isConnected,
      permissionGranted: permissionGranted ?? this.permissionGranted,
      isBluetoothEnabled: isBluetoothEnabled ?? this.isBluetoothEnabled,
      isLocationRequired: isLocationRequired ?? this.isLocationRequired,
      isLocationEnabled: isLocationEnabled ?? this.isLocationEnabled,
      localAdapterName: localAdapterName ?? this.localAdapterName,
      localAdapterAddress: localAdapterAddress ?? this.localAdapterAddress,
      chatPassphrase: chatPassphrase ?? this.chatPassphrase,
      connectedDevice: connectedDevice ?? this.connectedDevice,
      devices: devices ?? this.devices,
      pairedDevices: pairedDevices ?? this.pairedDevices,
      conversations: conversations ?? this.conversations,
      chatHistories: chatHistories ?? this.chatHistories,
      peerTypingStatus: peerTypingStatus ?? this.peerTypingStatus,
      transferProgress: transferProgress ?? this.transferProgress,
      activeChatAddress: activeChatAddress == _undefined ? this.activeChatAddress : activeChatAddress as String?,
      error: error,
    );
  }
}

class BluetoothNotifier extends Notifier<BluetoothState> {
  late final BluetoothRepository repository;
  StreamSubscription<String>? _messageSubscription;
  StreamSubscription<ConnectionStatus>? _connectionSubscription;
  StreamSubscription<BtcAdapterState>? _adapterSubscription;
  StreamSubscription<BtcDevice>? _discoverySubscription;
  Timer? _scanTimer;
  Timer? _autoSyncTimer;
  final Map<String, Timer> _typingTimers = {};
  bool _initialStateChecked = false;

  /// Incoming lines are handled one at a time, in arrival order.
  Future<void> _incomingQueue = Future.value();
  final Map<String, IncomingTransfer> _incomingTransfers = {};
  final Map<String, String> _incomingTransferPeers = {};
  final Set<String> _outgoingTransfers = {};

  /// Voice call traffic, consumed by CallNotifier. Streams (not ref.read)
  /// because CallNotifier depends on this provider; reading it back from here
  /// is a circular dependency in Riverpod.
  final StreamController<CallSignalEvent> _callSignals = StreamController.broadcast(sync: true);
  final StreamController<String> _callAudioLines = StreamController.broadcast(sync: true);
  Stream<CallSignalEvent> get callSignals => _callSignals.stream;
  Stream<String> get callAudioLines => _callAudioLines.stream;

  @override
  BluetoothState build() {
    final bluetooth = FlutterClassicBluetooth();
    final dataSource = BluetoothDataSource(bluetooth);
    repository = BluetoothRepositoryImpl(dataSource);

    _listenToStreams();
    _initialize();

    ref.onDispose(() {
      _callSignals.close();
      _callAudioLines.close();
      _scanTimer?.cancel();
      _autoSyncTimer?.cancel();
      for (final timer in _typingTimers.values) {
        timer.cancel();
      }
      _discoverySubscription?.cancel();
      _messageSubscription?.cancel();
      _connectionSubscription?.cancel();
      _adapterSubscription?.cancel();
      repository.stopServer();
      repository.disconnect();
    });

    return const BluetoothState();
  }

  void setChatPassphrase(String passphrase) {
    state = state.copyWith(chatPassphrase: passphrase.trim());
    BluetoothMonitorService.instance.setPassphrase(state.chatPassphrase);
  }

  Future<void> setActiveChatAddress(String? address) async {
    state = state.copyWith(activeChatAddress: address);
    if (address != null) {
      await ChatDatabase.instance.clearUnreadCount(address);
      await loadMessagesForDevice(address);
      await loadConversations();
      _sendReadAck(address);
    }
  }

  Future<void> loadConversations() async {
    final list = await ChatDatabase.instance.getConversations();
    final updatedList = list.map((c) {
      final isConn = state.isConnected && state.connectedDevice?.address == c.address;
      return c.copyWith(isConnected: isConn);
    }).toList();
    state = state.copyWith(conversations: updatedList);
  }

  Future<void> loadMessagesForDevice(String address) async {
    final messages = await ChatDatabase.instance.getMessages(address);
    final currentHistories = Map<String, List<ChatMessage>>.from(state.chatHistories);
    currentHistories[address] = messages;
    state = state.copyWith(chatHistories: currentHistories);
  }

  /// Merges background messages received while app was closed.
  Future<void> _loadBackgroundMessages() async {
    final received = await BluetoothMonitorService.instance.consumeBackgroundMessages();
    if (received.isEmpty) return;

    for (final message in received) {
      final chatMsg = ChatMessage(
        id: '${message.timestamp.millisecondsSinceEpoch}_bg',
        conversationAddress: message.address,
        text: message.text,
        isMe: false,
        timestamp: message.timestamp,
        status: MessageDeliveryStatus.delivered,
      );
      await ChatDatabase.instance.saveMessage(chatMsg, senderName: message.senderName);
      await loadMessagesForDevice(message.address);
    }
    await loadConversations();
  }

  void _listenToStreams() {
    _messageSubscription = repository.messages.listen((rawText) {
      // Live call audio is latency-critical: skip the serialized queue.
      if (AudioFrameCodec.isAudioLine(rawText)) {
        _callAudioLines.add(rawText);
        return;
      }
      BluetoothFrame? parsed;
      if (!FileChunkCodec.isChunkLine(rawText)) {
        parsed = BluetoothFrame.parse(rawText, EncryptionService.deriveKey(state.chatPassphrase));
        if (parsed == null) return;
        // Call signalling must not wait behind DB work / file chunks either.
        if (_isCallFrame(parsed.type)) {
          _handleRawLine(rawText, parsed).catchError((Object _) {});
          return;
        }
      }
      final frame = parsed;
      // Serialize: a file's chunks must be handled after its `file` frame.
      _incomingQueue = _incomingQueue.then((_) => _handleRawLine(rawText, frame)).catchError((Object _) {});
    });

    _connectionSubscription = repository.connectionStateStream.listen((status) async {
      BluetoothDeviceEntity? matchedDevice;
      if (status.isConnected && status.deviceAddress != null) {
        matchedDevice = _findDeviceByAddress(status.deviceAddress!);
      }

      state = state.copyWith(
        isConnected: status.isConnected,
        connectedDevice: status.isConnected ? (matchedDevice ?? state.connectedDevice) : null,
      );

      if (!status.isConnected) {
        await _abortIncomingTransfers();
      }

      await loadConversations();

      // Auto-flush pending messages when connected
      if (status.isConnected && status.deviceAddress != null) {
        await _flushPendingMessages(status.deviceAddress!);
      }
    });

    _discoverySubscription = repository.discoveryResults.listen((btcDevice) {
      final newEntity = BluetoothDeviceModel.fromBtcDevice(btcDevice, isPaired: false);
      final currentList = List<BluetoothDeviceEntity>.from(state.devices);
      final index = currentList.indexWhere((d) => d.address == newEntity.address);
      if (index >= 0) {
        final existing = currentList[index];
        final updatedName = newEntity.name.isNotEmpty ? newEntity.name : existing.name;
        currentList[index] = BluetoothDeviceModel(
          name: updatedName,
          address: newEntity.address,
          isPaired: false,
          rssi: newEntity.rssi ?? existing.rssi,
        );
      } else {
        currentList.add(newEntity);
      }
      state = state.copyWith(devices: currentList);
    });

    _adapterSubscription = repository.adapterState.listen((adapterState) {
      final enabled = adapterState == BtcAdapterState.on;
      final wasEnabled = state.isBluetoothEnabled;
      state = state.copyWith(isBluetoothEnabled: enabled);
      if (enabled) {
        if (!wasEnabled && _initialStateChecked) {
          _notifyBluetoothEnabled();
        }
        loadPairedDevices();
        loadLocalAdapterInfo();
        repository.startServer();
      }
      _initialStateChecked = true;
    });
  }

  static bool _isCallFrame(FrameType type) =>
      type == FrameType.callOffer ||
      type == FrameType.callAccept ||
      type == FrameType.callReject ||
      type == FrameType.callEnd;

  /// [parsed] is the already-decoded frame, when the listener decoded it.
  Future<void> _handleRawLine(String rawText, [BluetoothFrame? parsed]) async {
      final key = EncryptionService.deriveKey(state.chatPassphrase);

      if (FileChunkCodec.isChunkLine(rawText)) {
        await _handleIncomingChunk(rawText, key);
        return;
      }

      final frame = parsed ?? BluetoothFrame.parse(rawText, key);
      if (frame == null) return;

      final peerDevice = state.connectedDevice;
      final String rawAddress = (peerDevice?.address.isNotEmpty == true)
          ? peerDevice!.address
          : (frame.senderAddress.isNotEmpty && frame.senderAddress != '02:00:00:00:00:00'
              ? frame.senderAddress
              : 'UNKNOWN');

      final String peerAddress = rawAddress.trim().toUpperCase();
      if (peerAddress == 'UNKNOWN' || peerAddress == '02:00:00:00:00:00') return;

      final senderName = frame.senderName.isNotEmpty
          ? frame.senderName
          : (peerDevice?.name.isNotEmpty == true ? peerDevice!.name : peerAddress);

      switch (frame.type) {
        case FrameType.chat:
          await _handleIncomingChatMessage(frame, peerAddress, senderName);
          break;
        case FrameType.ack:
          await _handleIncomingAck(frame, peerAddress);
          break;
        case FrameType.readAck:
          await _handleIncomingReadAck(frame, peerAddress);
          break;
        case FrameType.typing:
          _handleIncomingTyping(frame, peerAddress);
          break;
        case FrameType.reaction:
          await _handleIncomingReaction(frame, peerAddress);
          break;
        case FrameType.delete:
          await _handleIncomingDelete(frame, peerAddress);
          break;
        case FrameType.file:
          await _handleIncomingFileStart(frame, peerAddress, senderName);
          break;
        case FrameType.fileEnd:
          await _handleIncomingFileEnd(frame, peerAddress, senderName);
          break;
        case FrameType.callOffer:
        case FrameType.callAccept:
        case FrameType.callReject:
        case FrameType.callEnd:
          _callSignals.add(CallSignalEvent(frame, peerAddress, senderName));
          break;
        case FrameType.unknown:
          break;
      }
  }

  // ---------------------------------------------------------------------------
  // Attachments: receiving
  // ---------------------------------------------------------------------------

  Future<void> _handleIncomingFileStart(BluetoothFrame frame, String peerAddress, String senderName) async {
    final p = frame.payload;
    final id = p['id'] as String?;
    final name = AttachmentStore.sanitize((p['name'] as String?) ?? 'file');
    final size = (p['size'] as num?)?.toInt() ?? 0;
    final chunks = (p['chunks'] as num?)?.toInt() ?? 0;
    final chunkSize = (p['chunkSize'] as num?)?.toInt() ?? FileChunkCodec.chunkSize;
    if (id == null || id.isEmpty || size <= 0 || size > AttachmentStore.maxBytes || chunks <= 0) return;

    // Already received (sender didn't get our ack): just ack again.
    final existing = await ChatDatabase.instance.getMessage(id);
    if (existing?.attachmentPath != null && await File(existing!.attachmentPath!).exists()) {
      _sendAck(peerAddress, id, MessageDeliveryStatus.delivered);
      return;
    }

    await _incomingTransfers.remove(id)?.abort();
    try {
      _incomingTransfers[id] = await IncomingTransfer.open(
        id: id,
        name: name,
        size: size,
        totalChunks: chunks,
        chunkSize: chunkSize,
      );
      _incomingTransferPeers[id] = peerAddress;
    } catch (_) {
      return;
    }

    final replyMap = p['replyTo'] as Map<String, dynamic>?;
    final placeholder = ChatMessage(
      id: id,
      conversationAddress: peerAddress,
      text: (p['text'] as String?) ?? '',
      isMe: false,
      timestamp: existing?.timestamp ?? DateTime.now(),
      status: MessageDeliveryStatus.delivered,
      replyToId: replyMap?['id'] as String?,
      replyToText: replyMap?['text'] as String?,
      replyToSender: replyMap?['senderName'] as String?,
      attachmentKind: AttachmentKind.fromName(p['kind'] as String?) ?? AttachmentStore.kindFor(name),
      attachmentName: name,
      attachmentSize: size,
      attachmentDurationMs: (p['durationMs'] as num?)?.toInt(),
    );
    // Only count it as unread once, even if the sender retries.
    if (existing == null) {
      await ChatDatabase.instance.saveMessage(placeholder, senderName: senderName);
    }
    _setProgress(id, 0);
    await loadMessagesForDevice(peerAddress);
    await loadConversations();
  }

  Future<void> _handleIncomingChunk(String line, List<int> key) async {
    final chunk = await FileChunkCodec.decode(line, key);
    if (chunk == null) return;
    final transfer = _incomingTransfers[chunk.transferId];
    if (transfer == null) return;

    try {
      await transfer.write(chunk.index, chunk.data);
    } catch (_) {
      return;
    }
    // Throttle UI updates to whole percents.
    final before = state.transferProgress[transfer.id] ?? 0;
    if (transfer.progress - before >= 0.01 || transfer.isComplete) {
      _setProgress(transfer.id, transfer.progress);
    }
  }

  Future<void> _handleIncomingFileEnd(BluetoothFrame frame, String peerAddress, String senderName) async {
    final id = frame.payload['id'] as String?;
    if (id == null) return;
    final transfer = _incomingTransfers.remove(id);
    _incomingTransferPeers.remove(id);
    if (transfer == null) return;

    String? path;
    try {
      path = await transfer.finish();
    } catch (_) {
      await transfer.abort();
    }
    _setProgress(id, null);

    if (path == null) {
      // Incomplete: ask the sender to queue it again.
      _sendAck(peerAddress, id, MessageDeliveryStatus.pending);
      await loadMessagesForDevice(peerAddress);
      return;
    }

    await ChatDatabase.instance.updateAttachmentPath(id, path);
    final isChatActive = state.activeChatAddress == peerAddress;
    if (isChatActive) {
      await ChatDatabase.instance.updateMessageStatus(id, MessageDeliveryStatus.read);
      await ChatDatabase.instance.clearUnreadCount(peerAddress);
    } else {
      final msg = await ChatDatabase.instance.getMessage(id);
      NotificationService.instance.showMessageNotification(
        senderName: senderName,
        message: msg?.previewText ?? '📎 Attachment',
        deviceAddress: peerAddress,
      );
    }
    await loadMessagesForDevice(peerAddress);
    await loadConversations();
    _sendAck(peerAddress, id, isChatActive ? MessageDeliveryStatus.read : MessageDeliveryStatus.delivered);
  }

  Future<void> _abortIncomingTransfers() async {
    if (_incomingTransfers.isEmpty) return;
    final transfers = _incomingTransfers.values.toList();
    final peers = _incomingTransferPeers.values.toSet();
    _incomingTransfers.clear();
    _incomingTransferPeers.clear();
    for (final t in transfers) {
      await t.abort();
      _setProgress(t.id, null);
    }
    for (final peer in peers) {
      await loadMessagesForDevice(peer);
    }
  }

  void _setProgress(String id, double? value) {
    final map = Map<String, double>.from(state.transferProgress);
    if (value == null) {
      map.remove(id);
    } else {
      map[id] = value;
    }
    state = state.copyWith(transferProgress: map);
  }

  // ---------------------------------------------------------------------------
  // Attachments: sending
  // ---------------------------------------------------------------------------

  /// Copies the picked file into app storage, saves the message and sends it
  /// (or queues it until the peer is connected).
  Future<void> sendAttachment({
    required Stream<List<int>> source,
    required String name,
    required int size,
    AttachmentKind? kind,
    int? durationMs,
    String? targetAddress,
    String? replyToId,
    String? replyToText,
    String? replyToSender,
  }) async {
    final rawPeerAddress = targetAddress ?? state.connectedDevice?.address;
    if (rawPeerAddress == null || rawPeerAddress.isEmpty) {
      state = state.copyWith(error: 'No target device specified');
      return;
    }
    if (size <= 0) {
      state = state.copyWith(error: 'This file is empty.');
      return;
    }
    if (size > AttachmentStore.maxBytes) {
      state = state.copyWith(
        error: 'File is too large (${AttachmentStore.formatSize(size)}). '
            'Max ${AttachmentStore.formatSize(AttachmentStore.maxBytes)} over Bluetooth.',
      );
      return;
    }
    final peerAddress = rawPeerAddress.trim().toUpperCase();
    final cleanName = AttachmentStore.sanitize(name);
    final msgId = DateTime.now().millisecondsSinceEpoch.toString();

    final File file;
    try {
      file = await AttachmentStore.import(source, msgId, cleanName);
    } catch (e) {
      state = state.copyWith(error: 'Could not read the file: $e');
      return;
    }

    final message = ChatMessage(
      id: msgId,
      conversationAddress: peerAddress,
      text: '',
      isMe: true,
      timestamp: DateTime.now(),
      status: MessageDeliveryStatus.pending,
      replyToId: replyToId,
      replyToText: replyToText,
      replyToSender: replyToSender,
      attachmentKind: kind ?? AttachmentStore.kindFor(cleanName),
      attachmentName: cleanName,
      attachmentSize: await file.length(),
      attachmentPath: file.path,
      attachmentDurationMs: durationMs,
    );

    final targetDevice = _findDeviceByAddress(peerAddress);
    await ChatDatabase.instance.saveMessage(message, senderName: targetDevice.name);
    await loadMessagesForDevice(peerAddress);
    await loadConversations();

    final connected = state.isConnected && state.connectedDevice?.address.toUpperCase() == peerAddress;
    if (connected) {
      final ok = await _transmitAttachment(message);
      if (!ok) _startAutoSync(peerAddress);
    } else {
      _startAutoSync(peerAddress);
    }
  }

  /// Streams one attachment to the connected peer. Returns true once every
  /// chunk has been written; the message is then marked sent.
  Future<bool> _transmitAttachment(ChatMessage msg) async {
    final path = msg.attachmentPath;
    if (path == null || !_outgoingTransfers.add(msg.id)) return false;

    RandomAccessFile? openFile;
    try {
      final file = File(path);
      if (!await file.exists()) {
        state = state.copyWith(error: 'Attachment file is missing: ${msg.attachmentName}');
        return false;
      }
      final size = await file.length();
      final chunkSize = FileChunkCodec.chunkSize;
      final totalChunks = (size + chunkSize - 1) ~/ chunkSize;
      final key = EncryptionService.deriveKey(state.chatPassphrase);

      _setProgress(msg.id, 0);
      await repository.sendMessage(BluetoothFrame.encode(
        BluetoothFrame(
          type: FrameType.file,
          senderAddress: state.localAdapterAddress ?? '',
          senderName: state.localAdapterName ?? 'Me',
          timestamp: msg.timestamp.millisecondsSinceEpoch,
          payload: {
            'id': msg.id,
            'name': msg.attachmentName,
            'kind': msg.attachmentKind?.name,
            'size': size,
            'chunks': totalChunks,
            'chunkSize': chunkSize,
            if (msg.attachmentDurationMs != null) 'durationMs': msg.attachmentDurationMs,
            if (msg.text.isNotEmpty) 'text': msg.text,
            if (msg.replyToId != null)
              'replyTo': {
                'id': msg.replyToId,
                'text': msg.replyToText,
                'senderName': msg.replyToSender,
              },
          },
        ),
        key,
      ));

      final raf = await file.open();
      openFile = raf;
      // Encrypt the next chunk while the current one is being written.
      Future<String>? nextLine;
      Future<String> encodeAt(int index) async {
        await raf.setPosition(index * chunkSize);
        final data = await raf.read(chunkSize);
        return FileChunkCodec.encode(FileChunk(transferId: msg.id, index: index, data: data), key);
      }

      nextLine = encodeAt(0);
      for (var i = 0; i < totalChunks; i++) {
        final line = await nextLine!;
        nextLine = i + 1 < totalChunks ? encodeAt(i + 1) : null;
        await repository.sendMessage(line);
        final progress = (i + 1) / totalChunks;
        if (progress - (state.transferProgress[msg.id] ?? 0) >= 0.01 || i + 1 == totalChunks) {
          _setProgress(msg.id, progress);
        }
      }

      await repository.sendMessage(BluetoothFrame.encode(
        BluetoothFrame(
          type: FrameType.fileEnd,
          senderAddress: state.localAdapterAddress ?? '',
          senderName: state.localAdapterName ?? 'Me',
          timestamp: DateTime.now().millisecondsSinceEpoch,
          payload: {'id': msg.id},
        ),
        key,
      ));

      final current = await ChatDatabase.instance.getMessage(msg.id);
      // An ack may already have arrived; never downgrade delivered/read.
      if (current != null && current.status == MessageDeliveryStatus.pending) {
        await ChatDatabase.instance.updateMessageStatus(msg.id, MessageDeliveryStatus.sent);
      }
      return true;
    } catch (_) {
      await ChatDatabase.instance.updateMessageStatus(msg.id, MessageDeliveryStatus.pending);
      return false;
    } finally {
      await openFile?.close();
      _outgoingTransfers.remove(msg.id);
      _setProgress(msg.id, null);
      await loadMessagesForDevice(msg.conversationAddress);
      await loadConversations();
    }
  }

  Future<void> _deleteAttachmentFile(String messageId) async {
    final msg = await ChatDatabase.instance.getMessage(messageId);
    final path = msg?.attachmentPath;
    if (path == null) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  Future<void> _handleIncomingChatMessage(
    BluetoothFrame frame,
    String peerAddress,
    String senderName,
  ) async {
    final payload = frame.payload;
    final msgId = (payload['id'] as String?) ?? frame.timestamp.toString();
    final text = (payload['text'] as String?) ?? '';
    final replyMap = payload['replyTo'] as Map<String, dynamic>?;

    final isChatActive = state.activeChatAddress == peerAddress;

    final incomingMessage = ChatMessage(
      id: msgId,
      conversationAddress: peerAddress,
      text: text,
      isMe: false,
      // Local receive time: the sender's clock may differ from ours and break ordering.
      timestamp: DateTime.now(),
      status: isChatActive ? MessageDeliveryStatus.read : MessageDeliveryStatus.delivered,
      replyToId: replyMap?['id'] as String?,
      replyToText: replyMap?['text'] as String?,
      replyToSender: replyMap?['senderName'] as String?,
    );

    await ChatDatabase.instance.saveMessage(incomingMessage, senderName: senderName);
    if (isChatActive) {
      await ChatDatabase.instance.clearUnreadCount(peerAddress);
    } else {
      NotificationService.instance.showMessageNotification(
        senderName: senderName,
        message: text,
        deviceAddress: peerAddress,
      );
    }

    await loadMessagesForDevice(peerAddress);
    await loadConversations();

    // Send ACK back
    _sendAck(peerAddress, msgId, isChatActive ? MessageDeliveryStatus.read : MessageDeliveryStatus.delivered);
  }

  Future<void> _handleIncomingAck(BluetoothFrame frame, String peerAddress) async {
    final targetId = frame.payload['targetId'] as String?;
    if (targetId == null) return;

    final statusStr = (frame.payload['status'] as String?) ?? 'delivered';
    final status = MessageDeliveryStatus.values.firstWhere(
      (e) => e.name == statusStr,
      orElse: () => MessageDeliveryStatus.delivered,
    );

    await ChatDatabase.instance.updateMessageStatus(targetId, status);
    await loadMessagesForDevice(peerAddress);
    await loadConversations();
    // Receiver got an incomplete attachment and asked for it again.
    if (status == MessageDeliveryStatus.pending) _startAutoSync(peerAddress);
  }

  Future<void> _handleIncomingReadAck(BluetoothFrame frame, String peerAddress) async {
    final targetId = frame.payload['targetId'] as String?;
    if (targetId != null) {
      await ChatDatabase.instance.updateMessageStatus(targetId, MessageDeliveryStatus.read);
    } else {
      // Mark all outgoing messages for this conversation as read
      final messages = await ChatDatabase.instance.getMessages(peerAddress);
      for (final m in messages) {
        if (m.isMe && m.status != MessageDeliveryStatus.read) {
          await ChatDatabase.instance.updateMessageStatus(m.id, MessageDeliveryStatus.read);
        }
      }
    }
    await loadMessagesForDevice(peerAddress);
    await loadConversations();
  }

  void _handleIncomingTyping(BluetoothFrame frame, String peerAddress) {
    final isTyping = (frame.payload['isTyping'] as bool?) ?? false;

    final currentTyping = Map<String, bool>.from(state.peerTypingStatus);
    currentTyping[peerAddress] = isTyping;
    state = state.copyWith(peerTypingStatus: currentTyping);

    _typingTimers[peerAddress]?.cancel();
    if (isTyping) {
      _typingTimers[peerAddress] = Timer(const Duration(seconds: 4), () {
        final resetTyping = Map<String, bool>.from(state.peerTypingStatus);
        resetTyping[peerAddress] = false;
        state = state.copyWith(peerTypingStatus: resetTyping);
      });
    }
  }

  Future<void> _handleIncomingReaction(BluetoothFrame frame, String peerAddress) async {
    final targetId = frame.payload['targetId'] as String?;
    final emoji = frame.payload['emoji'] as String?;
    if (targetId == null) return;

    await ChatDatabase.instance.updateMessageReaction(targetId, emoji);
    await loadMessagesForDevice(peerAddress);
  }

  Future<void> _handleIncomingDelete(BluetoothFrame frame, String peerAddress) async {
    final targetId = frame.payload['targetId'] as String?;
    if (targetId == null) return;

    await _incomingTransfers.remove(targetId)?.abort();
    _setProgress(targetId, null);
    await _deleteAttachmentFile(targetId);
    await ChatDatabase.instance.markMessageDeleted(targetId);
    await loadMessagesForDevice(peerAddress);
    await loadConversations();
  }

  void _sendAck(String peerAddress, String targetId, MessageDeliveryStatus status) {
    _sendFrame(
      BluetoothFrame(
        type: FrameType.ack,
        senderAddress: state.localAdapterAddress ?? '',
        senderName: state.localAdapterName ?? 'Me',
        timestamp: DateTime.now().millisecondsSinceEpoch,
        payload: {
          'targetId': targetId,
          'status': status.name,
        },
      ),
    );
  }

  void _sendReadAck(String peerAddress) {
    _sendFrame(
      BluetoothFrame(
        type: FrameType.readAck,
        senderAddress: state.localAdapterAddress ?? '',
        senderName: state.localAdapterName ?? 'Me',
        timestamp: DateTime.now().millisecondsSinceEpoch,
        payload: {},
      ),
    );
  }

  void sendTypingStatus(bool isTyping, {String? targetAddress}) {
    final peerAddress = targetAddress ?? state.connectedDevice?.address;
    if (peerAddress == null || !state.isConnected) return;

    _sendFrame(
      BluetoothFrame(
        type: FrameType.typing,
        senderAddress: state.localAdapterAddress ?? '',
        senderName: state.localAdapterName ?? 'Me',
        timestamp: DateTime.now().millisecondsSinceEpoch,
        payload: {'isTyping': isTyping},
      ),
    );
  }

  Future<void> sendReaction(String targetId, String? emoji, {String? targetAddress}) async {
    final peerAddress = targetAddress ?? state.connectedDevice?.address;
    await ChatDatabase.instance.updateMessageReaction(targetId, emoji);
    if (peerAddress != null) {
      await loadMessagesForDevice(peerAddress);
    }

    if (state.isConnected) {
      _sendFrame(
        BluetoothFrame(
          type: FrameType.reaction,
          senderAddress: state.localAdapterAddress ?? '',
          senderName: state.localAdapterName ?? 'Me',
          timestamp: DateTime.now().millisecondsSinceEpoch,
          payload: {
            'targetId': targetId,
            'emoji': emoji,
          },
        ),
      );
    }
  }

  Future<void> deleteMessage(String targetId, bool deleteForEveryone, {String? targetAddress}) async {
    final peerAddress = targetAddress ?? state.connectedDevice?.address;
    await _deleteAttachmentFile(targetId);
    if (deleteForEveryone) {
      await ChatDatabase.instance.markMessageDeleted(targetId);
      if (state.isConnected) {
        _sendFrame(
          BluetoothFrame(
            type: FrameType.delete,
            senderAddress: state.localAdapterAddress ?? '',
            senderName: state.localAdapterName ?? 'Me',
            timestamp: DateTime.now().millisecondsSinceEpoch,
            payload: {'targetId': targetId},
          ),
        );
      }
    } else {
      await ChatDatabase.instance.deleteMessageLocally(targetId);
    }

    if (peerAddress != null) {
      await loadMessagesForDevice(peerAddress);
    }
    await loadConversations();
  }

  // ---------------------------------------------------------------------------
  // Voice calls (state lives in CallNotifier; these are its transport hooks)
  // ---------------------------------------------------------------------------

  bool isConnectedTo(String address) =>
      state.isConnected && state.connectedDevice?.address.trim().toUpperCase() == address.trim().toUpperCase();

  /// Sends a call signalling frame. Returns false if it couldn't be written.
  Future<bool> sendCallSignal(FrameType type, Map<String, dynamic> payload) async {
    final key = EncryptionService.deriveKey(state.chatPassphrase);
    final frame = BluetoothFrame(
      type: type,
      senderAddress: state.localAdapterAddress ?? '',
      senderName: state.localAdapterName ?? 'Me',
      timestamp: DateTime.now().millisecondsSinceEpoch,
      payload: payload,
    );
    try {
      await repository.sendMessage(BluetoothFrame.encode(frame, key));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Writes an already-encoded line (call audio).
  Future<void> sendRawLine(String line) => repository.sendMessage(line);

  /// Current key for encoding call audio.
  List<int> get encryptionKey => EncryptionService.deriveKey(state.chatPassphrase);

  /// Adds a local-only call entry ("Voice call · 2:31", "Missed voice call")
  /// to the conversation. Never sent: its status is not pending.
  Future<void> logCall({
    required String id,
    required String peerAddress,
    required String peerName,
    required String text,
    required bool isOutgoing,
  }) async {
    final address = peerAddress.trim().toUpperCase();
    await ChatDatabase.instance.saveMessage(
      ChatMessage(
        id: id,
        conversationAddress: address,
        text: text,
        isMe: isOutgoing,
        timestamp: DateTime.now(),
        status: MessageDeliveryStatus.read,
      ),
      senderName: peerName,
    );
    // Incoming entries (e.g. missed calls) count as unread unless the chat is open.
    if (state.activeChatAddress == address) {
      await ChatDatabase.instance.clearUnreadCount(address);
    }
    await loadMessagesForDevice(address);
    await loadConversations();
  }

  void _sendFrame(BluetoothFrame frame) {
    final key = EncryptionService.deriveKey(state.chatPassphrase);
    final encoded = BluetoothFrame.encode(frame, key);
    repository.sendMessage(encoded).catchError((_) {});
  }

  void _notifyBluetoothEnabled() {
    if (BluetoothMonitorService.instance.handlesBluetoothOnNotification) return;
    NotificationService.instance.showBluetoothEnabledNotification();
  }

  BluetoothDeviceEntity _findDeviceByAddress(String address) {
    for (final device in state.devices) {
      if (device.address == address) return device;
    }
    for (final device in state.pairedDevices) {
      if (device.address == address) return device;
    }
    for (final conv in state.conversations) {
      if (conv.address == address) {
        return BluetoothDeviceEntity(name: conv.name, address: address, isPaired: true);
      }
    }
    return BluetoothDeviceEntity(
      name: 'Connected Device',
      address: address,
      isPaired: true,
    );
  }

  Future<void> loadLocalAdapterInfo() async {
    try {
      final name = await repository.getAdapterName();
      final address = await repository.getAdapterAddress();
      state = state.copyWith(
        localAdapterName: name,
        localAdapterAddress: address,
      );
    } catch (_) {}
  }

  Future<void> _initialize() async {
    await loadConversations();
    await _loadBackgroundMessages();

    final enabled = await repository.isBluetoothEnabled();
    final granted = await repository.checkAndRequestPermissions();
    final locReq = await repository.isLocationServiceRequired();
    final locEnabled = await repository.isLocationServiceEnabled();

    state = state.copyWith(
      isBluetoothEnabled: enabled,
      permissionGranted: granted,
      isLocationRequired: locReq,
      isLocationEnabled: locEnabled,
    );
    _initialStateChecked = true;

    if (granted && enabled) {
      await loadLocalAdapterInfo();
      await loadPairedDevices();
      await repository.startServer();
    }
  }

  Future<void> enableBluetooth() async {
    try {
      final wasEnabled = state.isBluetoothEnabled;
      final success = await repository.enableBluetooth();
      state = state.copyWith(isBluetoothEnabled: success);
      if (success) {
        if (!wasEnabled) {
          _notifyBluetoothEnabled();
        }
        await loadLocalAdapterInfo();
        await loadPairedDevices();
        await repository.startServer();
      }
    } catch (e) {
      state = state.copyWith(error: 'Failed to enable Bluetooth: $e');
    }
  }

  Future<void> setDiscoverable([int durationSeconds = 120]) async {
    try {
      final success = await repository.setDiscoverable(durationSeconds: durationSeconds);
      if (!success) {
        state = state.copyWith(error: 'Failed to set discoverability.');
      }
    } catch (e) {
      state = state.copyWith(error: 'Discoverability error: $e');
    }
  }

  Future<void> checkPermissions() async {
    final granted = await repository.checkAndRequestPermissions();
    await NotificationService.instance.requestPermission();
    state = state.copyWith(permissionGranted: granted);
    if (granted && state.isBluetoothEnabled) {
      await loadLocalAdapterInfo();
      await loadPairedDevices();
      await repository.startServer();
    }
  }

  Future<void> openLocationSettings() async {
    await repository.openLocationSettings();
  }

  Future<void> openAppSettings() async {
    await repository.openAppSettings();
  }

  Future<void> loadPairedDevices() async {
    try {
      final paired = await repository.getPairedDevices();
      state = state.copyWith(pairedDevices: paired);
    } catch (_) {}
  }

  Future<void> bondDevice(String address) async {
    try {
      final success = await repository.bondDevice(address);
      if (success) {
        await loadPairedDevices();
      }
    } catch (e) {
      state = state.copyWith(error: 'Pairing failed: $e');
    }
  }

  Future<void> scan() async {
    state = state.copyWith(
      isScanning: true,
      devices: const [],
      error: null,
    );

    try {
      final enabled = await repository.isBluetoothEnabled();
      if (!enabled) {
        state = state.copyWith(
          isScanning: false,
          isBluetoothEnabled: false,
          error: 'Please turn on Bluetooth to scan.',
        );
        return;
      }

      final granted = await repository.checkAndRequestPermissions();
      if (!granted) {
        state = state.copyWith(
          isScanning: false,
          permissionGranted: false,
          error: 'Bluetooth permissions not granted.',
        );
        return;
      }

      await loadLocalAdapterInfo();
      await loadPairedDevices();
      await repository.startDiscovery();

      _scanTimer?.cancel();
      _scanTimer = Timer(const Duration(seconds: 12), () {
        stopScan();
      });
    } catch (e) {
      state = state.copyWith(
        isScanning: false,
        error: e.toString(),
      );
    }
  }

  Future<void> stopScan() async {
    _scanTimer?.cancel();
    _scanTimer = null;
    try {
      await repository.stopDiscovery();
    } catch (_) {}
    state = state.copyWith(isScanning: false);
  }

  Future<bool> connect(BluetoothDeviceEntity device, {bool isSilent = false}) async {
    state = state.copyWith(
      isConnecting: true,
      connectingDeviceAddress: device.address,
      error: isSilent ? null : state.error,
    );

    try {
      await repository.connect(device.address);
      state = state.copyWith(
        isConnecting: false,
        connectingDeviceAddress: null,
        isConnected: true,
        connectedDevice: device,
      );
      await loadConversations();
      await _flushPendingMessages(device.address);
      return true;
    } catch (e) {
      state = state.copyWith(
        isConnecting: false,
        connectingDeviceAddress: null,
        isConnected: false,
        connectedDevice: null,
        error: isSilent ? null : e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    }
  }

  Future<void> disconnect() async {
    try {
      await repository.disconnect();
    } catch (_) {}
    state = state.copyWith(
      isConnected: false,
      connectedDevice: null,
    );
    await loadConversations();
  }

  Future<void> sendMessage(
    String text, {
    String? targetAddress,
    String? replyToId,
    String? replyToText,
    String? replyToSender,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final rawPeerAddress = targetAddress ?? state.connectedDevice?.address;
    if (rawPeerAddress == null || rawPeerAddress.isEmpty) {
      state = state.copyWith(error: 'No target device specified');
      return;
    }

    final peerAddress = rawPeerAddress.trim().toUpperCase();
    if (peerAddress == '02:00:00:00:00:00') {
      state = state.copyWith(error: 'Invalid device address');
      return;
    }

    final isCurrentlyConnectedToTarget =
        state.isConnected && state.connectedDevice?.address.toUpperCase() == peerAddress;

    final msgId = DateTime.now().millisecondsSinceEpoch.toString();
    final myMessage = ChatMessage(
      id: msgId,
      conversationAddress: peerAddress,
      text: trimmed,
      isMe: true,
      timestamp: DateTime.now(),
      status: isCurrentlyConnectedToTarget ? MessageDeliveryStatus.sent : MessageDeliveryStatus.pending,
      replyToId: replyToId,
      replyToText: replyToText,
      replyToSender: replyToSender,
    );

    final targetDevice = _findDeviceByAddress(peerAddress);
    await ChatDatabase.instance.saveMessage(myMessage, senderName: targetDevice.name);
    await loadMessagesForDevice(peerAddress);
    await loadConversations();

    if (isCurrentlyConnectedToTarget) {
      final frame = BluetoothFrame(
        type: FrameType.chat,
        senderAddress: state.localAdapterAddress ?? '',
        senderName: state.localAdapterName ?? 'Me',
        timestamp: DateTime.now().millisecondsSinceEpoch,
        payload: {
          'id': msgId,
          'text': trimmed,
          if (replyToId != null)
            'replyTo': {
              'id': replyToId,
              'text': replyToText,
              'senderName': replyToSender,
            },
        },
      );

      final key = EncryptionService.deriveKey(state.chatPassphrase);
      final encoded = BluetoothFrame.encode(frame, key);

      try {
        await repository.sendMessage(encoded);
      } catch (e) {
        await ChatDatabase.instance.updateMessageStatus(msgId, MessageDeliveryStatus.pending);
        await loadMessagesForDevice(peerAddress);
        _startAutoSync(peerAddress);
      }
    } else {
      _startAutoSync(peerAddress);
    }
  }

  void _startAutoSync(String targetAddress) {
    if (_autoSyncTimer != null && _autoSyncTimer!.isActive) return;

    int attempts = 0;
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 15), (timer) async {
      attempts++;
      final messages = await ChatDatabase.instance.getMessages(targetAddress);
      final pending = messages.where((m) => m.isPending && m.isMe).toList();

      if (pending.isEmpty) {
        timer.cancel();
        _autoSyncTimer = null;
        return;
      }

      if (state.isConnected && state.connectedDevice?.address == targetAddress) {
        await _flushPendingMessages(targetAddress);
        timer.cancel();
        _autoSyncTimer = null;
        return;
      }

      if (!state.isConnecting && state.isBluetoothEnabled && !state.isConnected) {
        final targetDevice = _findDeviceByAddress(targetAddress);
        await connect(targetDevice, isSilent: true);
      }

      if (attempts >= 10) {
        timer.cancel();
        _autoSyncTimer = null;
      }
    });
  }

  Future<void> _flushPendingMessages(String peerAddress) async {
    final messages = await ChatDatabase.instance.getMessages(peerAddress);
    final pending = messages.where((m) => m.isPending && m.isMe).toList();
    if (pending.isEmpty) return;

    final key = EncryptionService.deriveKey(state.chatPassphrase);

    for (final msg in pending) {
      if (msg.hasAttachment) {
        if (_outgoingTransfers.contains(msg.id)) continue; // already sending
        if (!await _transmitAttachment(msg)) break;
        continue;
      }

      final frame = BluetoothFrame(
        type: FrameType.chat,
        senderAddress: state.localAdapterAddress ?? '',
        senderName: state.localAdapterName ?? 'Me',
        timestamp: msg.timestamp.millisecondsSinceEpoch,
        payload: {
          'id': msg.id,
          'text': msg.text,
          if (msg.replyToId != null)
            'replyTo': {
              'id': msg.replyToId,
              'text': msg.replyToText,
              'senderName': msg.replyToSender,
            },
        },
      );

      final encoded = BluetoothFrame.encode(frame, key);

      try {
        await repository.sendMessage(encoded);
        await ChatDatabase.instance.updateMessageStatus(msg.id, MessageDeliveryStatus.sent);
      } catch (_) {
        break; // Stop flushing if transmission fails
      }
    }

    await loadMessagesForDevice(peerAddress);
    await loadConversations();
  }

  void clearError() {
    state = state.copyWith(error: null);
  }
}
