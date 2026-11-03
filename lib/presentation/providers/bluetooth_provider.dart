import 'dart:async';
import 'package:bluetooth_chat_app/core/background/bluetooth_monitor_service.dart';
import 'package:bluetooth_chat_app/core/encryption/encryption_service.dart';
import 'package:bluetooth_chat_app/core/notifications/notification_service.dart';
import 'package:bluetooth_chat_app/data/datasources/bluetooth_datasource.dart';
import 'package:bluetooth_chat_app/data/models/bluetooth_device_model.dart';
import 'package:bluetooth_chat_app/data/repositories/bluetooth_repository_impl.dart';
import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:bluetooth_chat_app/domain/entities/chat_message.dart';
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
  final Map<String, List<ChatMessage>> chatHistories;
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
    this.chatHistories = const {},
    this.error,
  });

  List<ChatMessage> getMessagesFor(String? address) {
    if (address == null) return const [];
    return chatHistories[address] ?? const [];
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
    Map<String, List<ChatMessage>>? chatHistories,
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
      chatHistories: chatHistories ?? this.chatHistories,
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

  /// Merges messages received by the background service while the app was closed.
  Future<void> _loadBackgroundMessages() async {
    final received = await BluetoothMonitorService.instance.consumeBackgroundMessages();
    if (received.isEmpty) return;

    final currentHistories = Map<String, List<ChatMessage>>.from(state.chatHistories);
    for (final message in received) {
      final history = currentHistories[message.address] ?? [];
      currentHistories[message.address] = [
        ...history,
        ChatMessage(
          id: '${message.timestamp.millisecondsSinceEpoch}_${history.length}',
          text: message.text,
          isMe: false,
          timestamp: message.timestamp,
        ),
      ];
    }
    state = state.copyWith(chatHistories: currentHistories);
  }

  void _listenToStreams() {
    _messageSubscription = repository.messages.listen((rawText) {
      final peerDevice = state.connectedDevice;
      final peerAddress = peerDevice?.address;
      final key = EncryptionService.deriveKey(state.chatPassphrase);
      final decryptedText = EncryptionService.decrypt(rawText, key);

      final incomingMessage = ChatMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        text: decryptedText,
        isMe: false,
        timestamp: DateTime.now(),
        isPending: false,
      );

      final senderName = (peerDevice?.name.isNotEmpty == true) ? peerDevice!.name : (peerAddress ?? 'Bluetooth Peer');

      NotificationService.instance.showMessageNotification(
        senderName: senderName,
        message: decryptedText,
        deviceAddress: peerAddress,
      );

      if (peerAddress != null) {
        final currentHistories = Map<String, List<ChatMessage>>.from(state.chatHistories);
        final currentMessages = currentHistories[peerAddress] ?? [];
        currentHistories[peerAddress] = [...currentMessages, incomingMessage];

        state = state.copyWith(chatHistories: currentHistories);
      }
    });

    _connectionSubscription = repository.connectionStateStream.listen((status) {
      BluetoothDeviceEntity? matchedDevice;
      if (status.isConnected && status.deviceAddress != null) {
        matchedDevice = _findDeviceByAddress(status.deviceAddress!);
      }

      state = state.copyWith(
        isConnected: status.isConnected,
        connectedDevice: status.isConnected ? (matchedDevice ?? state.connectedDevice) : null,
      );

      // Auto-flush pending messages when connected
      if (status.isConnected && status.deviceAddress != null) {
        _flushPendingMessages(status.deviceAddress!);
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

  /// Shows the "Bluetooth ON" notification unless the native background
  /// monitor already posts it (avoids duplicate alerts on Android).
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

  Future<bool> connect(BluetoothDeviceEntity device) async {
    state = state.copyWith(
      isConnecting: true,
      connectingDeviceAddress: device.address,
      error: null,
    );

    try {
      await repository.connect(device.address);
      state = state.copyWith(
        isConnecting: false,
        connectingDeviceAddress: null,
        isConnected: true,
        connectedDevice: device,
      );
      // Auto-flush any queued messages for this device
      _flushPendingMessages(device.address);
      return true;
    } catch (e) {
      state = state.copyWith(
        isConnecting: false,
        connectingDeviceAddress: null,
        isConnected: false,
        connectedDevice: null,
        error: e.toString().replaceAll('Exception: ', ''),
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
  }

  /// Sends a message immediately if connected, or queues it to send automatically when Bluetooth connects
  Future<void> sendMessage(String text, {String? targetAddress}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final peerAddress = targetAddress ?? state.connectedDevice?.address;
    if (peerAddress == null) {
      state = state.copyWith(error: 'No target device specified');
      return;
    }

    final isCurrentlyConnectedToTarget =
        state.isConnected && state.connectedDevice?.address == peerAddress;

    final myMessage = ChatMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      text: trimmed,
      isMe: true,
      timestamp: DateTime.now(),
      isPending: !isCurrentlyConnectedToTarget,
    );

    final currentHistories = Map<String, List<ChatMessage>>.from(state.chatHistories);
    final currentMessages = currentHistories[peerAddress] ?? [];
    currentHistories[peerAddress] = [...currentMessages, myMessage];

    state = state.copyWith(chatHistories: currentHistories);

    if (isCurrentlyConnectedToTarget) {
      final key = EncryptionService.deriveKey(state.chatPassphrase);
      final encryptedText = EncryptionService.encrypt(trimmed, key);

      try {
        await repository.sendMessage(encryptedText);
      } catch (e) {
        _markMessagePending(peerAddress, myMessage.id, true);
        _startAutoSync(peerAddress);
      }
    } else {
      // Start auto sync to connect and transmit as soon as target turns on Bluetooth
      _startAutoSync(peerAddress);
    }
  }

  void _markMessagePending(String peerAddress, String messageId, bool isPending) {
    final history = state.chatHistories[peerAddress];
    if (history == null) return;
    final updated = history.map((m) {
      if (m.id == messageId) {
        return m.copyWith(isPending: isPending);
      }
      return m;
    }).toList();

    final currentHistories = Map<String, List<ChatMessage>>.from(state.chatHistories);
    currentHistories[peerAddress] = updated;
    state = state.copyWith(chatHistories: currentHistories);
  }

  void _startAutoSync(String targetAddress) {
    if (_autoSyncTimer != null && _autoSyncTimer!.isActive) return;

    _autoSyncTimer = Timer.periodic(const Duration(seconds: 4), (timer) async {
      final pending = (state.chatHistories[targetAddress] ?? []).where((m) => m.isPending).toList();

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
        await connect(targetDevice);
      }
    });
  }

  Future<void> _flushPendingMessages(String peerAddress) async {
    final history = state.chatHistories[peerAddress];
    if (history == null || history.isEmpty) return;

    final updatedList = List<ChatMessage>.from(history);
    bool changed = false;

    for (int i = 0; i < updatedList.length; i++) {
      final msg = updatedList[i];
      if (msg.isPending && msg.isMe) {
        try {
          final key = EncryptionService.deriveKey(state.chatPassphrase);
          final encrypted = EncryptionService.encrypt(msg.text, key);
          await repository.sendMessage(encrypted);
          updatedList[i] = msg.copyWith(isPending: false);
          changed = true;
        } catch (_) {
          break; // Stop flushing if transmission failed
        }
      }
    }

    if (changed) {
      final currentHistories = Map<String, List<ChatMessage>>.from(state.chatHistories);
      currentHistories[peerAddress] = updatedList;
      state = state.copyWith(chatHistories: currentHistories);
    }
  }

  void clearError() {
    state = state.copyWith(error: null);
  }
}
