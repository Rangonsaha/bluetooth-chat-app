class BluetoothDeviceEntity {
  final String name;
  final String address;
  final bool isPaired;
  final int? rssi;

  const BluetoothDeviceEntity({
    required this.name,
    required this.address,
    this.isPaired = false,
    this.rssi,
  });

  @override
  bool operator ==(Object other) => identical(this, other) ||  other is BluetoothDeviceEntity &&
      runtimeType == other.runtimeType && address == other.address;

  @override
  int get hashCode => address.hashCode;
}
