import 'dart:async';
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

  @override
  BluetoothState build() {
    final bluetooth = FlutterClassicBluetooth();
    final dataSource = BluetoothDataSource(bluetooth);
    repository = BluetoothRepositoryImpl(dataSource);

    _listenToStreams();
    _initialize();

    ref.onDispose(() {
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
    _messageSubscription = repository.messages.listen((rawText) async {
      final key = EncryptionService.deriveKey(state.chatPassphrase);
      final frame = BluetoothFrame.parse(rawText, key);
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
        case FrameType.unknown:
          break;
      }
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
