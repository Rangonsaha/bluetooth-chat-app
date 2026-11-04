import 'package:bluetooth_chat_app/core/app_colors.dart';
import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:bluetooth_chat_app/domain/entities/chat_message.dart';
import 'package:bluetooth_chat_app/presentation/providers/bluetooth_provider.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/chat_app_bar_title.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/chat_connection_action.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/connection_status_banner.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/empty_chat_view.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/message_action_sheet.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/message_bubble.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/message_input_bar.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/reply_preview_bar.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/typing_indicator.dart';
import 'package:bluetooth_chat_app/presentation/widgets/common/error_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final String deviceName;
  final String? deviceAddress;

  const ChatScreen({
    super.key,
    required this.deviceName,
    this.deviceAddress,
  });

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  ChatMessage? _replyingMessage;
  bool _isTypingSent = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.deviceAddress != null) {
        ref.read(bluetoothProvider.notifier).setActiveChatAddress(widget.deviceAddress);
      }
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        // List is reversed, so offset 0 is the latest message.
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _sendMessage() {
    final text = _messageController.text;
    if (text.trim().isNotEmpty) {
      ref.read(bluetoothProvider.notifier).sendMessage(
            text,
            targetAddress: widget.deviceAddress,
            replyToId: _replyingMessage?.id,
            replyToText: _replyingMessage?.text,
            replyToSender: _replyingMessage?.isMe == true ? 'Yourself' : widget.deviceName,
          );
      _messageController.clear();
      setState(() {
        _replyingMessage = null;
        _isTypingSent = false;
      });
      ref.read(bluetoothProvider.notifier).sendTypingStatus(false, targetAddress: widget.deviceAddress);
      _scrollToBottom();
    }
  }

  void _onTextChanged(String text) {
    if (text.isNotEmpty && !_isTypingSent) {
      _isTypingSent = true;
      ref.read(bluetoothProvider.notifier).sendTypingStatus(true, targetAddress: widget.deviceAddress);
    } else if (text.isEmpty && _isTypingSent) {
      _isTypingSent = false;
      ref.read(bluetoothProvider.notifier).sendTypingStatus(false, targetAddress: widget.deviceAddress);
    }
  }

  void _connect() {
    if (widget.deviceAddress == null) return;
    final entity = BluetoothDeviceEntity(
      name: widget.deviceName,
      address: widget.deviceAddress!,
      isPaired: true,
    );
    ref.read(bluetoothProvider.notifier).connect(entity);
  }

  void _showActionSheet(ChatMessage message) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => MessageActionSheet(
        message: message,
        onReactionSelected: (emoji) {
          ref.read(bluetoothProvider.notifier).sendReaction(
                message.id,
                emoji,
                targetAddress: widget.deviceAddress,
              );
        },
        onReply: () {
          setState(() {
            _replyingMessage = message;
          });
        },
        onDeleteLocal: () {
          ref.read(bluetoothProvider.notifier).deleteMessage(
                message.id,
                false,
                targetAddress: widget.deviceAddress,
              );
        },
        onDeleteForEveryone: () {
          ref.read(bluetoothProvider.notifier).deleteMessage(
                message.id,
                true,
                targetAddress: widget.deviceAddress,
              );
        },
      ),
    );
  }

  Widget _buildDateSeparator(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date).inDays;
    String label;

    if (difference == 0 && now.day == date.day) {
      label = 'Today';
    } else if (difference == 1 || (difference == 0 && now.day != date.day)) {
      label = 'Yesterday';
    } else {
      label = DateFormat('MMMM d, yyyy').format(date);
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.grey.shade300,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bluetoothProvider);
    final notifier = ref.read(bluetoothProvider.notifier);
    final deviceMessages = state.getMessagesFor(widget.deviceAddress);
    final isDeviceConnected = state.isConnected && state.connectedDevice?.address == widget.deviceAddress;
    final isConnectingToThis = state.isConnecting && state.connectingDeviceAddress == widget.deviceAddress;
    final isPeerTyping = state.isPeerTyping(widget.deviceAddress);

    // Auto scroll on new messages
    ref.listen(bluetoothProvider, (previous, next) {
      final prevLen = previous?.getMessagesFor(widget.deviceAddress).length ?? 0;
      final nextLen = next.getMessagesFor(widget.deviceAddress).length;
      if (nextLen > prevLen) {
        _scrollToBottom();
      }
    });

    return PopScope(
      onPopInvokedWithResult: (_, _) {
        notifier.setActiveChatAddress(null);
      },
      child: Scaffold(
        appBar: AppBar(
          title: ChatAppBarTitle(
            deviceName: widget.deviceName,
            isConnected: isDeviceConnected,
            isConnecting: isConnectingToThis,
          ),
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: AppColors.white,
          actions: [
            ChatConnectionAction(
              isConnected: isDeviceConnected,
              isConnecting: isConnectingToThis,
              onDisconnect: notifier.disconnect,
              onConnect: (widget.deviceAddress != null && !state.isConnecting) ? _connect : null,
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              ConnectionStatusBanner(isConnected: isDeviceConnected),

              if (state.error != null)
                ErrorBanner(
                  message: state.error!,
                  onClose: notifier.clearError,
                  backgroundColor: AppColors.errorSurface,
                  showIcon: false,
                ),

              Expanded(
                child: deviceMessages.isEmpty
                    ? EmptyChatView(
                        deviceName: widget.deviceName,
                        isConnected: isDeviceConnected,
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        // Reversed so the chat opens at the latest messages.
                        reverse: true,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        itemCount: deviceMessages.length,
                        itemBuilder: (context, reversedIndex) {
                          final index = deviceMessages.length - 1 - reversedIndex;
                          final message = deviceMessages[index];
                          final showDate = index == 0 ||
                              !_isSameDay(message.timestamp, deviceMessages[index - 1].timestamp);

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (showDate) _buildDateSeparator(message.timestamp),
                              MessageBubble(
                                message: message,
                                onLongPress: () => _showActionSheet(message),
                              ),
                            ],
                          );
                        },
                      ),
              ),

              if (isPeerTyping) TypingIndicator(peerName: widget.deviceName),

              if (_replyingMessage != null)
                ReplyPreviewBar(
                  replyMessage: _replyingMessage!,
                  onCancel: () {
                    setState(() {
                      _replyingMessage = null;
                    });
                  },
                ),

              MessageInputBar(
                controller: _messageController,
                isConnected: isDeviceConnected,
                onSend: _sendMessage,
                onChanged: _onTextChanged,
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}
