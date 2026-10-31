import 'dart:async';
import 'package:bluetooth_chat_app/data/datasources/bluetooth_datasource.dart';
import 'package:bluetooth_chat_app/data/repositories/bluetooth_repository_impl.dart';
import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:bluetooth_chat_app/domain/entities/chat_message.dart';
import 'package:bluetooth_chat_app/domain/repositories/bluetooth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_classic_bluetooth/flutter_classic_bluetooth.dart';

final bluetoothProvider = NotifierProvider<BluetoothNotifier, BluetoothState>(
  BluetoothNotifier.new,
);

class BluetoothState {
  final bool isScanning;
  final bool isConnecting;
  final bool isConnected;
  final bool permissionGranted;
  final bool isBluetoothEnabled;
  final bool isLocationRequired;
  final bool isLocationEnabled;
  final BluetoothDeviceEntity? connectedDevice;
  final List<BluetoothDeviceEntity> devices;
  final List<BluetoothDeviceEntity> pairedDevices;
  final List<ChatMessage> messages;
  final String? error;

  const BluetoothState({
    this.isScanning = false,
    this.isConnecting = false,
    this.isConnected = false,
    this.permissionGranted = true,
    this.isBluetoothEnabled = true,
    this.isLocationRequired = false,
    this.isLocationEnabled = true,
    this.connectedDevice,
    this.devices = const [],
    this.pairedDevices = const [],
    this.messages = const [],
    this.error,
  });

  BluetoothState copyWith({
    bool? isScanning,
    bool? isConnecting,
    bool? isConnected,
    bool? permissionGranted,
    bool? isBluetoothEnabled,
    bool? isLocationRequired,
    bool? isLocationEnabled,
    BluetoothDeviceEntity? connectedDevice,
    List<BluetoothDeviceEntity>? devices,
    List<BluetoothDeviceEntity>? pairedDevices,
    List<ChatMessage>? messages,
    String? error,
  }) {
    return BluetoothState(
      isScanning: isScanning ?? this.isScanning,
      isConnecting: isConnecting ?? this.isConnecting,
      isConnected: isConnected ?? this.isConnected,
      permissionGranted: permissionGranted ?? this.permissionGranted,
      isBluetoothEnabled: isBluetoothEnabled ?? this.isBluetoothEnabled,
      isLocationRequired: isLocationRequired ?? this.isLocationRequired,
      isLocationEnabled: isLocationEnabled ?? this.isLocationEnabled,
      connectedDevice: connectedDevice ?? this.connectedDevice,
      devices: devices ?? this.devices,
      pairedDevices: pairedDevices ?? this.pairedDevices,
      messages: messages ?? this.messages,
      error: error,
    );
  }
}

class BluetoothNotifier extends Notifier<BluetoothState> {
  late final BluetoothRepository repository;
  StreamSubscription<String>? _messageSubscription;
  StreamSubscription<bool>? _connectionSubscription;
  StreamSubscription<BtcAdapterState>? _adapterSubscription;

  @override
  BluetoothState build() {
    final bluetooth = FlutterClassicBluetooth();
    final dataSource = BluetoothDataSource(bluetooth);
    repository = BluetoothRepositoryImpl(dataSource);

    _listenToStreams();
    _initialize();

    ref.onDispose(() {
      _messageSubscription?.cancel();
      _connectionSubscription?.cancel();
      _adapterSubscription?.cancel();
      repository.stopServer();
      repository.disconnect();
    });

    return const BluetoothState();
  }

  void _listenToStreams() {
    _messageSubscription = repository.messages.listen((text) {
      final incomingMessage = ChatMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        text: text,
        isMe: false,
        timestamp: DateTime.now(),
      );
      state = state.copyWith(
        messages: [...state.messages, incomingMessage],
      );
    });

    _connectionSubscription = repository.connectionStateStream.listen((isConnected) {
      state = state.copyWith(
        isConnected: isConnected,
        connectedDevice: isConnected ? state.connectedDevice : null,
      );
    });

    _adapterSubscription = repository.adapterState.listen((adapterState) {
      final enabled = adapterState == BtcAdapterState.on;
      state = state.copyWith(isBluetoothEnabled: enabled);
      if (enabled) {
        loadPairedDevices();
        repository.startServer();
      }
    });
  }

  Future<void> _initialize() async {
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

    if (granted && enabled) {
      await loadPairedDevices();
      await repository.startServer();
    }
  }

  Future<void> enableBluetooth() async {
    try {
      final success = await repository.enableBluetooth();
      state = state.copyWith(isBluetoothEnabled: success);
      if (success) {
        await loadPairedDevices();
        await repository.startServer();
      }
    } catch (e) {
      state = state.copyWith(error: 'Failed to enable Bluetooth: $e');
    }
  }

  Future<void> checkPermissions() async {
    final granted = await repository.checkAndRequestPermissions();
    state = state.copyWith(permissionGranted: granted);
    if (granted && state.isBluetoothEnabled) {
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

      await loadPairedDevices();
      final devices = await repository.scanDevices();

      state = state.copyWith(
        isScanning: false,
        devices: devices,
      );
    } catch (e) {
      state = state.copyWith(
        isScanning: false,
        error: e.toString(),
      );
    }
  }

  Future<bool> connect(BluetoothDeviceEntity device) async {
    state = state.copyWith(
      isConnecting: true,
      error: null,
    );

    try {
      await repository.connect(device.address);
      state = state.copyWith(
        isConnecting: false,
        isConnected: true,
        connectedDevice: device,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isConnecting: false,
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

  Future<void> sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    try {
      await repository.sendMessage(trimmed);
      final myMessage = ChatMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        text: trimmed,
        isMe: true,
        timestamp: DateTime.now(),
      );
      state = state.copyWith(
        messages: [...state.messages, myMessage],
      );
    } catch (e) {
      state = state.copyWith(
        error: 'Failed to send message: $e',
      );
    }
  }

  void clearError() {
    state = state.copyWith(error: null);
  }
}
