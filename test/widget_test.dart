import 'package:bluetooth_chat_app/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('DeviceScanScreen renders correctly', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: BluetoothChatApp(),
      ),
    );

    expect(find.text('Bluetooth Chat'), findsOneWidget);
    expect(find.text('Scan Nearby Devices'), findsOneWidget);
  });
}
