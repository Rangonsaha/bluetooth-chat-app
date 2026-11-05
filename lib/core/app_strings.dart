/// All user-facing strings used across the app.
class AppStrings {
  AppStrings._();

  // ---------- General ----------
  static const String appTitle = 'Air Chat';
  static const String appTagline = 'Private messaging over Bluetooth. No internet needed.';
  static const String appVersion = '1.0.0';
  static const String unknownDevice = 'Unknown Device';
  static const String connectedDevice = 'Connected Device';
  static const String thisDevice = 'This Device';
  static const String addressHidden = 'Address hidden by Android';

  // ---------- Chat list ----------
  static const String chats = 'Chats';
  static const String searchHint = 'Search conversations';
  static const String noConversations = 'No conversations yet';
  static const String noConversationsBody =
      'Find a nearby phone running Air Chat and start talking — no internet or SIM required.';
  static const String findDevices = 'Find nearby devices';
  static const String newChat = 'New chat';
  static String noSearchResults(String q) => 'No chats match "$q"';
  static const String devicesTooltip = 'Devices';
  static const String settingsTooltip = 'Settings';

  // ---------- Bluetooth status ----------
  static const String bluetoothOffTitle = 'Bluetooth is off';
  static const String bluetoothOffBody = 'Turn it on to send and receive messages.';
  static const String bluetoothReady = 'Bluetooth ready';
  static const String bluetoothReadyBody = 'Waiting for a connection';
  static String connectedTo(String name) => 'Connected to $name';
  static const String connectedBody = 'Messages are end-to-end encrypted';
  static const String turnOn = 'Turn on';
  static const String connect = 'Connect';

  // ---------- Connection states ----------
  static const String statusConnected = 'Connected';
  static const String statusConnecting = 'Connecting…';
  static const String statusReconnecting = 'Reconnecting…';
  static const String statusDisconnected = 'Not connected';
  static const String statusBluetoothOff = 'Bluetooth off';

  // ---------- Devices screen ----------
  static const String devices = 'Devices';
  static const String thisPhone = 'This phone';
  static const String scan = 'Scan';
  static const String scanning = 'Scanning…';
  static const String stop = 'Stop';
  static const String scanNearbyDevices = 'Scan for nearby devices';
  static const String scanHint = 'Make sure the other phone has Air Chat open.';
  static const String scanningHint = 'Looking for phones nearby…';
  static const String pairedDevices = 'Paired devices';
  static const String nearbyDevices = 'Nearby devices';
  static const String noNearbyDevices = 'No devices found yet';
  static const String noNearbyDevicesBody =
      'Tap Scan to search. The other phone must be discoverable.';
  static const String connectionFailed = 'Connection failed';
  static const String pair = 'Pair';
  static const String chat = 'Chat';
  static const String paired = 'Paired';

  static const String permissionRequired = 'Bluetooth permission needed';
  static const String permissionBody = 'Air Chat needs permission to find and connect to nearby phones.';
  static const String grant = 'Allow';
  static const String locationRequired = 'Location is off';
  static const String locationBody = 'Android requires Location to be on while scanning for devices.';
  static const String enable = 'Turn on';

  static const String beDiscoverable = 'Let others find you';
  static const String beDiscoverableBody =
      'Make this phone visible for 2 minutes so a new phone can find it.';
  static const String makeDiscoverable = 'Make visible';

  // ---------- Chat screen ----------
  static const String offlineBanner = 'Not connected. Messages will send automatically when you reconnect.';
  static const String encryptedNotice = 'Messages are end-to-end encrypted (AES-256)';
  static String chatWith(String name) => 'Say hi to $name';
  static const String emptyChatConnected = 'You\'re connected. Messages are end-to-end encrypted.';
  static const String emptyChatOffline = 'You can write now — messages send automatically when connected.';
  static const String messageHint = 'Message';
  static const String sendTooltip = 'Send';
  static const String queueTooltip = 'Send when connected';
  static const String emojiTooltip = 'Emoji';
  static const String moreTooltip = 'More options';
  static const String disconnect = 'Disconnect';
  static const String connectNow = 'Connect';
  static const String viewDevices = 'Devices';
  static const String deletedMessage = 'This message was deleted';
  static const String yourself = 'Yourself';
  static String replyingTo(String name) => 'Replying to $name';
  static String isTyping(String name) => '$name is typing';
  static const String today = 'Today';
  static const String yesterday = 'Yesterday';
  static const String reply = 'Reply';
  static const String copy = 'Copy';
  static const String copied = 'Message copied';
  static const String deleteForMe = 'Delete for me';
  static const String deleteForEveryone = 'Delete for everyone';
  static const String quickEmojis = 'Emoji';

  // ---------- Attachments ----------
  static const String attachTooltip = 'Attach';
  static const String attachTitle = 'Send a file';
  static const String attachPhoto = 'Photo';
  static const String attachCamera = 'Camera';
  static const String attachVideo = 'Video';
  static const String attachDocument = 'Document';
  static const String attachHint = 'Files go directly over Bluetooth (max 25 MB). Large files take a while.';
  static const String sending = 'Sending';
  static const String receiving = 'Receiving';
  static const String waitingToSend = 'Waiting to send';
  static const String notReceived = 'Not received — will retry when the sender reconnects';
  static const String cannotOpenFile = 'No app found to open this file';
  static const String fileMissing = 'File not found on this device';
  static const String cameraTooltip = 'Camera';
  static const String galleryTooltip = 'Photos & videos';
  static const String voiceTooltip = 'Record voice message';
  static const String moreTooltip2 = 'More';
  static const String likeTooltip = 'Send a like';
  static const String cancel = 'Cancel';
  static const String micPermissionDenied = 'Microphone permission is needed to record voice messages.';
  static const String recordFailed = 'Could not start recording';
  static const String voiceTooShort = 'Too short — tap the mic and speak a bit longer.';

  // ---------- Voice calls ----------
  static const String callTooltip = 'Voice call';
  static const String callConnecting = 'Connecting…';
  static const String callCalling = 'Calling…';
  static const String callIncoming = 'Incoming voice call';
  static const String callEnded = 'Call ended';
  static const String callEncrypted = 'End-to-end encrypted';
  static const String callMute = 'Mute';
  static const String callUnmute = 'Unmute';
  static const String callSpeaker = 'Speaker';
  static const String callEnd = 'End';
  static const String callAccept = 'Accept';
  static const String callDecline = 'Decline';
  static const String callReturn = 'Tap to return to call';
  static const String callIncomingNotification = '📞 Incoming voice call';
  static const String callUnsupported = 'Voice calls are only available on Android.';
  static const String callAlreadyActive = 'You are already in a call.';
  static const String callMicPermission = 'Microphone permission is needed for voice calls.';
  static String callCouldNotReach(String name) => 'Couldn\'t reach $name. Make sure Air Chat is open on their phone.';
  static const String callNoAnswer = 'No answer';
  static const String callDeclinedByPeer = 'Call declined';
  static const String callBusy = 'On another call';
  static const String callConnectionLost = 'Connection lost';
  static const String callMicUnavailable = 'Microphone unavailable';
  static const String callFailed = 'Call failed';
  static String callLogTalked(String duration) => '📞 Voice call · $duration';
  static const String callLogNoAnswer = '📞 Voice call · No answer';
  static const String callLogDeclinedByPeer = '📞 Voice call · Declined';
  static const String callLogBusy = '📞 Voice call · Busy';
  static const String callLogCancelled = '📞 Cancelled voice call';
  static const String callLogFailed = '📞 Voice call · Failed';
  static const String callLogMissed = '📞 Missed voice call';
  static const String callLogDeclined = '📞 Declined voice call';

  // ---------- Settings ----------
  static const String settings = 'Settings';
  static const String appearance = 'Appearance';
  static const String theme = 'Theme';
  static const String themeSystem = 'System';
  static const String themeLight = 'Light';
  static const String themeDark = 'Dark';
  static const String bluetooth = 'Bluetooth';
  static const String bluetoothStatus = 'Bluetooth';
  static const String on = 'On';
  static const String off = 'Off';
  static const String visibility = 'Visibility';
  static const String visibilityBody = 'Make this phone discoverable for 2 minutes';
  static const String manageDevices = 'Paired & nearby devices';
  static const String notifications = 'Notifications';
  static const String notificationsBody = 'Manage alerts in Android settings';
  static const String permissions = 'App permissions';
  static const String permissionsBody = 'Bluetooth, location and notification access';
  static const String privacy = 'Privacy & security';
  static const String encryption = 'End-to-end encryption';
  static const String encryptionBody = 'Every message is encrypted with AES-256 before it leaves your phone.';
  static const String localStorage = 'Stored on this device';
  static const String localStorageBody = 'Chats are saved only on your phone. No servers, no cloud.';
  static const String about = 'About';
  static const String version = 'Version';
  static const String aboutBody = 'Offline, peer-to-peer messaging over Bluetooth.';
  static const String visibilityRequested = 'Visibility requested — confirm on the system prompt.';
}
