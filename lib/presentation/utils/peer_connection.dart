import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/presentation/providers/bluetooth_provider.dart';
import 'package:flutter/material.dart';

/// Visual connection state of one peer, derived only from live provider state.
enum PeerConnection { connected, connecting, reconnecting, disconnected, bluetoothOff }

bool _sameAddress(String? a, String? b) =>
    a != null && b != null && a.trim().toUpperCase() == b.trim().toUpperCase();

PeerConnection resolvePeerConnection(BluetoothState s, String? address) {
  if (address == null) return PeerConnection.disconnected;
  if (!s.isBluetoothEnabled) return PeerConnection.bluetoothOff;
  if (s.isConnected && _sameAddress(s.connectedDevice?.address, address)) {
    return PeerConnection.connected;
  }
  if (s.isConnecting && _sameAddress(s.connectingDeviceAddress, address)) {
    // Queued outgoing messages mean this is an (auto) retry to deliver them.
    final hasQueued = s.getMessagesFor(address).any((m) => m.isMe && m.isPending);
    return hasQueued ? PeerConnection.reconnecting : PeerConnection.connecting;
  }
  return PeerConnection.disconnected;
}

extension PeerConnectionX on PeerConnection {
  bool get isBusy => this == PeerConnection.connecting || this == PeerConnection.reconnecting;

  String get label {
    switch (this) {
      case PeerConnection.connected:
        return AppStrings.statusConnected;
      case PeerConnection.connecting:
        return AppStrings.statusConnecting;
      case PeerConnection.reconnecting:
        return AppStrings.statusReconnecting;
      case PeerConnection.disconnected:
        return AppStrings.statusDisconnected;
      case PeerConnection.bluetoothOff:
        return AppStrings.statusBluetoothOff;
    }
  }

  Color color(BuildContext context) {
    final air = context.air;
    switch (this) {
      case PeerConnection.connected:
        return air.connected;
      case PeerConnection.connecting:
      case PeerConnection.reconnecting:
        return air.warning;
      case PeerConnection.disconnected:
        return air.textTertiary;
      case PeerConnection.bluetoothOff:
        return air.disconnected;
    }
  }
}
