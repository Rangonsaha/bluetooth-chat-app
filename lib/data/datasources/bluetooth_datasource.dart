import 'dart:async';
import 'package:flutter_classic_bluetooth/flutter_classic_bluetooth.dart';

class ConnectionStatus {
  final bool isConnected;
  final String? deviceAddress;

  const ConnectionStatus({
    required this.isConnected,
    this.deviceAddress,
  });
}

class BluetoothDataSource {
  final FlutterClassicBluetooth bluetooth;

  BtcConnection? _activeConnection;
  BtcServerSocket? _serverSocket;
  StreamSubscription? _inputSubscription;
  StreamSubscription? _connectionStateSubscription;
  StreamSubscription? _serverSubscription;

  final StreamController<String> _messageController =
      StreamController<String>.broadcast();
  final StreamController<ConnectionStatus> _connectionStateController =
      StreamController<ConnectionStatus>.broadcast();

  BluetoothDataSource(this.bluetooth);

  Stream<String> get messages => _messageController.stream;
  Stream<ConnectionStatus> get connectionState =>
      _connectionStateController.stream;
  Stream<BtcAdapterState> get adapterState => bluetooth.adapterState;
  Stream<BtcDevice> get discoveryResults => bluetooth.discoveryResults;

  Future<bool> isBluetoothEnabled() async {
    return bluetooth.isEnabled();
  }

  Future<bool> enableBluetooth() async {
    return bluetooth.enableBluetooth();
  }

  Future<String?> getAdapterName() async {
    await checkAndRequestPermissions();
    return bluetooth.getAdapterName();
  }

  Future<String?> getAdapterAddress() async {
    await checkAndRequestPermissions();
    return bluetooth.getAdapterAddress();
  }

  Future<bool> setDiscoverable({int durationSeconds = 120}) async {
    await checkAndRequestPermissions();
    return bluetooth.setDiscoverable(durationSeconds);
  }

  Future<bool> isLocationServiceRequired() async {
    return bluetooth.isLocationServiceRequired();
  }

  Future<bool> isLocationServiceEnabled() async {
    return bluetooth.isLocationServiceEnabled();
  }

  Future<bool> openLocationSettings() async {
    return bluetooth.openLocationSettings();
  }

  Future<bool> openAppSettings() async {
    return bluetooth.openAppSettings();
  }

  Future<bool> checkAndRequestPermissions() async {
    const scopes = {
      BtcPermission.scan,
      BtcPermission.connect,
      BtcPermission.advertise,
    };
    var status = await bluetooth.checkPermissions(permissions: scopes);
    if (status != BtcPermissionStatus.granted &&
        status != BtcPermissionStatus.notRequired) {
      status = await bluetooth.requestPermissions(permissions: scopes);
    }
    return status == BtcPermissionStatus.granted || status == BtcPermissionStatus.notRequired;
  }

  Future<void> startDiscovery() async {
    await checkAndRequestPermissions();
    if (await bluetooth.isDiscovering()) {
      await bluetooth.stopDiscovery();
    }
    await bluetooth.startDiscovery();
  }

  Future<void> stopDiscovery() async {
    await checkAndRequestPermissions();
    if (await bluetooth.isDiscovering()) {
      await bluetooth.stopDiscovery();
    }
  }

  Future<List<BtcDevice>> scanDevices() async {
    await checkAndRequestPermissions();
    return bluetooth.scan(timeout: const Duration(seconds: 10));
  }

  Future<List<BtcDevice>> getPairedDevices() async {
    await checkAndRequestPermissions();
    return bluetooth.getPairedDevices();
  }

  Future<bool> bondDevice(String address) async {
    await checkAndRequestPermissions();
    return bluetooth.bondDevice(address);
  }

  Future<void> startServer() async {
    try {
      await stopServer();
      try {
        _serverSocket = await bluetooth.startServer(
          serviceName: 'BluetoothChatApp',
          uuid: BtcUuid.spp,
          secure: true,
        );
      } catch (_) {
        _serverSocket = await bluetooth.startServer(
          serviceName: 'BluetoothChatApp',
          uuid: BtcUuid.spp,
          secure: false,
        );
      }

      _serverSubscription = _serverSocket?.connections.listen((connection) {
        _setupConnection(connection);
      });
    } catch (_) {
      // Server start errors ignored
    }
  }

  Future<void> stopServer() async {
    await _serverSubscription?.cancel();
    _serverSubscription = null;
    await _serverSocket?.close();
    _serverSocket = null;
  }

  Future<void> connect(String address) async {
    await checkAndRequestPermissions();

    if (!await isBluetoothEnabled()) {
      final enabled = await enableBluetooth();
      if (!enabled) {
        throw Exception('Bluetooth adapter is turned OFF.');
      }
    }

    try {
      // First attempt: secure connection
      final connection = await bluetooth.connect(
        address: address,
        uuid: BtcUuid.spp,
        secure: true,
        timeout: const Duration(seconds: 10),
      );
      _setupConnection(connection);
    } catch (_) {
      // Second attempt: insecure connection fallback
      try {
        final connection = await bluetooth.connect(
          address: address,
          uuid: BtcUuid.spp,
          secure: false,
          timeout: const Duration(seconds: 12),
        );
        _setupConnection(connection);
      } catch (e) {
        throw Exception('Connection failed: $e');
      }
    }
  }

  void _setupConnection(BtcConnection connection) {
    _cleanupActiveConnection();
    _activeConnection = connection;

    _connectionStateController.add(
      ConnectionStatus(
        isConnected: true,
        deviceAddress: connection.address,
      ),
    );

    _inputSubscription = connection.input.lines().listen(
      (line) {
        if (line.isNotEmpty) {
          _messageController.add(line);
        }
      },
      onError: (_) {
        disconnect();
      },
      onDone: () {
        disconnect();
      },
    );

    _connectionStateSubscription = connection.stateStream.listen((state) {
      if (state == BtcConnectionState.disconnected) {
        disconnect();
      }
    });
  }

  Future<void> sendMessage(String message) async {
    final active = _activeConnection;
    if (active == null || !active.isConnected) {
      throw Exception('No active connection');
    }
    await active.output.writeLine(message);
  }

  Future<void> disconnect() async {
    _connectionStateController.add(
      const ConnectionStatus(
        isConnected: false,
        deviceAddress: null,
      ),
    );
    if (_activeConnection != null) {
      try {
        await _activeConnection!.finish();
      } catch (_) {}
      _cleanupActiveConnection();
    }
  }

  void _cleanupActiveConnection() {
    _inputSubscription?.cancel();
    _inputSubscription = null;
    _connectionStateSubscription?.cancel();
    _connectionStateSubscription = null;
    _activeConnection?.dispose();
    _activeConnection = null;
  }
}