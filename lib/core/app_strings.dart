/// All user-facing strings used across the app.
class AppStrings {
  AppStrings._();

  // ---------- General ----------
  static const String appTitle = 'Bluetooth Chat';
  static const String unknownDevice = 'Unknown Device';
  static const String connectedDevice = 'Connected Device';
  static const String thisDevice = 'This Device';

  // ---------- Device scan screen ----------
  static const String scanDevicesTooltip = 'Scan Devices';
  static String myDevice(String name) => 'My Device: $name';
  static String address(String address) => 'Address: $address';
  static const String addressProtected = 'Address: (Protected by Android Privacy)';

  static const String bluetoothOff = 'Bluetooth is turned OFF.';
  static const String turnOn = 'TURN ON';
  static const String permissionRequired = 'Bluetooth permission required.';
  static const String grant = 'GRANT';
  static const String locationRequired = 'Location service must be ON for device scanning on Android.';
  static const String enable = 'ENABLE';

  static const String listeningForConnections = 'Listening for incoming chat connections';
  static const String makeDiscoverable = 'MAKE DISCOVERABLE';

  static const String scanningForDevices = 'Scanning for Devices...';
  static const String scanNearbyDevices = 'Scan Nearby Devices';

  static const String pairedDevices = 'Paired Devices';
  static String discoveredDevices(int count) => 'Discovered Devices ($count)';
  static const String noDevicesFound = 'No Bluetooth devices found.\nTap "Scan Nearby Devices" to discover devices.';
  static const String connectionFailed = 'Connection failed';

  static const String pairedSuffix = ' • Paired';
  static const String pair = 'PAIR';
  static const String openChatTooltip = 'Open Chat / Outbox';

  // ---------- Chat screen ----------
  static const String deviceDisconnectedSnack = 'Device disconnected. Outbox active: messages will auto-send on reconnect.';
  static const String statusConnectedEncrypted = 'Connected • Encrypted';
  static const String statusConnecting = 'Connecting...';
  static const String statusWaitingForBluetooth = 'Waiting for Bluetooth...';
  static const String disconnectTooltip = 'Disconnect';
  static const String connectNowTooltip = 'Connect Now';

  static const String offlineBanner = 'Device is currently offline. You can compose messages now — they will auto-send when Bluetooth turns on.';
  static const String encryptedBanner = 'Messages in this chat are End-to-End Encrypted (AES-256)';

  static String connectedTo(String name) => 'Connected to $name!';
  static String chatWith(String name) => 'Chat with $name';
  static const String allMessagesEncrypted = 'All messages are end-to-end encrypted.';
  static const String typeMessagesInAdvance = 'Type messages in advance to deliver automatically.';

  static const String queued = 'Queued';
  static const String am = 'AM';
  static const String pm = 'PM';

  static const String hintEncryptedMessage = 'Type an encrypted message...';
  static const String hintAdvanceMessage = 'Compose advance message...';
  static const String sendNowTooltip = 'Send Now';
  static const String queueMessageTooltip = 'Queue Message';
}