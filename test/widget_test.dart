import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/app_theme.dart';
import 'package:bluetooth_chat_app/domain/entities/chat_message.dart';
import 'package:bluetooth_chat_app/domain/entities/conversation.dart';
import 'package:bluetooth_chat_app/presentation/utils/peer_connection.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/message_bubble.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/message_input_bar.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat_list/conversation_tile.dart';
import 'package:bluetooth_chat_app/presentation/widgets/common/empty_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child, {required ThemeData theme}) {
  return MaterialApp(theme: theme, home: Scaffold(body: child));
}

void main() {
  for (final entry in {'light': AppTheme.light, 'dark': AppTheme.dark}.entries) {
    group('${entry.key} theme', () {
      testWidgets('message bubbles render text, reply and reaction', (tester) async {
        final now = DateTime(2026, 11, 4, 10, 30);
        await tester.pumpWidget(_wrap(
          ListView(
            children: [
              MessageBubble(
                message: ChatMessage(
                  id: '1',
                  conversationAddress: 'AA',
                  text: 'Hello there',
                  isMe: false,
                  timestamp: now,
                ),
                onLongPress: () {},
              ),
              MessageBubble(
                message: ChatMessage(
                  id: '2',
                  conversationAddress: 'AA',
                  text: 'Hi!',
                  isMe: true,
                  timestamp: now,
                  status: MessageDeliveryStatus.read,
                  reaction: '❤️',
                  replyToText: 'Hello there',
                  replyToSender: 'Rahim',
                ),
                onLongPress: () {},
              ),
            ],
          ),
          theme: entry.value,
        ));

        expect(find.text('Hi!'), findsOneWidget);
        expect(find.text('Hello there'), findsNWidgets(2)); // message + reply quote
        expect(find.text('❤️'), findsOneWidget);
        expect(find.byIcon(Icons.done_all_rounded), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('conversation tile shows unread badge and status', (tester) async {
        await tester.pumpWidget(_wrap(
          ConversationTile(
            conversation: ConversationEntity(
              address: 'AA',
              name: 'Rahim Uddin',
              lastMessage: 'See you',
              lastTimestamp: DateTime.now(),
              unreadCount: 3,
            ),
            connection: PeerConnection.connecting,
            onTap: () {},
          ),
          theme: entry.value,
        ));
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Rahim Uddin'), findsOneWidget);
        expect(find.text('RU'), findsOneWidget);
        expect(find.text('3'), findsOneWidget);
        expect(find.text(AppStrings.statusConnecting), findsOneWidget);
      });

      testWidgets('send button only fires with text', (tester) async {
        var sent = 0;
        var liked = 0;
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(_wrap(
          Column(
            children: [
              const Spacer(),
              MessageInputBar(controller: controller, isConnected: true, onSend: () => sent++, onLike: () => liked++),
            ],
          ),
          theme: entry.value,
        ));

        // Empty composer shows the like button (Messenger style), not send.
        expect(find.byIcon(Icons.send_rounded), findsNothing);
        await tester.tap(find.byIcon(Icons.thumb_up_alt_rounded));
        expect(liked, 1);
        expect(sent, 0);

        await tester.enterText(find.byType(TextField), 'hey');
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.send_rounded));
        expect(sent, 1);
      });

      testWidgets('empty state shows call to action', (tester) async {
        var tapped = false;
        await tester.pumpWidget(_wrap(
          EmptyState(
            icon: Icons.forum_outlined,
            title: AppStrings.noConversations,
            message: AppStrings.noConversationsBody,
            actionLabel: AppStrings.findDevices,
            onAction: () => tapped = true,
          ),
          theme: entry.value,
        ));
        await tester.tap(find.text(AppStrings.findDevices));
        expect(tapped, isTrue);
      });
    });
  }
}
