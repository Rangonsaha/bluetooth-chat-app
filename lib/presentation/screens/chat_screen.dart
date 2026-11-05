import 'dart:io';

import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:bluetooth_chat_app/domain/entities/chat_message.dart';
import 'package:bluetooth_chat_app/presentation/navigation/app_navigator.dart';
import 'package:bluetooth_chat_app/presentation/providers/bluetooth_provider.dart';
import 'package:bluetooth_chat_app/presentation/providers/call_provider.dart';
import 'package:bluetooth_chat_app/presentation/utils/peer_connection.dart';
import 'package:bluetooth_chat_app/presentation/utils/time_format.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/attachment_picker_sheet.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/chat_header.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/connection_status_banner.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/date_separator.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/empty_chat_view.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/message_action_sheet.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/message_appear.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/message_bubble.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/message_input_bar.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/reply_preview_bar.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/typing_indicator.dart';
import 'package:bluetooth_chat_app/presentation/widgets/common/error_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  /// Messages within this many minutes from the same sender are grouped.
  static const int _groupGapMinutes = 5;

  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _showJumpToLatest = ValueNotifier(false);

  /// Ids already on screen; only messages not in here animate in.
  final Set<String> _seenIds = {};
  bool _historyReady = false;

  ChatMessage? _replyingMessage;
  bool _isTypingSent = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (widget.deviceAddress != null) {
        await ref.read(bluetoothProvider.notifier).setActiveChatAddress(widget.deviceAddress);
      }
      if (!mounted) return;
      final loaded = ref.read(bluetoothProvider).getMessagesFor(widget.deviceAddress);
      setState(() {
        _seenIds.addAll(loaded.map((m) => m.id));
        _historyReady = true;
      });
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _messageController.dispose();
    _scrollController.dispose();
    _showJumpToLatest.dispose();
    super.dispose();
  }

  void _onScroll() {
    // List is reversed: offset 0 is the latest message.
    _showJumpToLatest.value = _scrollController.hasClients && _scrollController.offset > 400;
  }

  bool get _isNearLatest => !_scrollController.hasClients || _scrollController.offset < 160;

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(0, duration: AppDurations.slow, curve: Curves.easeOutCubic);
      }
    });
  }

  void _sendMessage() {
    final text = _messageController.text;
    if (text.trim().isEmpty) return;
    final notifier = ref.read(bluetoothProvider.notifier);
    notifier.sendMessage(
      text,
      targetAddress: widget.deviceAddress,
      replyToId: _replyingMessage?.id,
      replyToText: _replyingMessage?.previewText,
      replyToSender: _replyingMessage?.isMe == true ? AppStrings.yourself : widget.deviceName,
    );
    _messageController.clear();
    if (_replyingMessage != null) setState(() => _replyingMessage = null);
    _isTypingSent = false;
    notifier.sendTypingStatus(false, targetAddress: widget.deviceAddress);
    _scrollToLatest();
  }

  Future<void> _showMore() async {
    final source = await AttachmentPicker.showMore(context);
    if (source != null) await _pickAndSend(source);
  }

  Future<void> _pickAndSend(AttachmentSource source) async {
    final List<PickedAttachment> picked;
    try {
      picked = await AttachmentPicker.pick(source);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not pick file: $e')));
      }
      return;
    }
    await _sendPicked(picked);
  }

  Future<void> _sendVoice(String path, Duration duration) async {
    final voice = await PickedAttachment.voice(path, duration);
    await _sendPicked([voice]);
  }

  void _sendLike() {
    _messageController.text = '👍';
    _sendMessage();
  }

  Future<void> _sendPicked(List<PickedAttachment> picked) async {
    if (picked.isEmpty || !mounted) return;

    final notifier = ref.read(bluetoothProvider.notifier);
    final reply = _replyingMessage;
    if (reply != null) setState(() => _replyingMessage = null);
    _scrollToLatest();
    for (final file in picked) {
      await notifier.sendAttachment(
        source: file.open(),
        name: file.name,
        size: file.size,
        kind: file.kind,
        durationMs: file.durationMs,
        targetAddress: widget.deviceAddress,
        replyToId: reply?.id,
        replyToText: reply?.previewText,
        replyToSender: reply == null ? null : (reply.isMe ? AppStrings.yourself : widget.deviceName),
      );
      // Recordings live in the temp dir; sendAttachment has copied them.
      if (file.tempPath != null) {
        try {
          await File(file.tempPath!).delete();
        } catch (_) {}
      }
    }
  }

  void _onTextChanged(String text) {
    final notifier = ref.read(bluetoothProvider.notifier);
    if (text.isNotEmpty && !_isTypingSent) {
      _isTypingSent = true;
      notifier.sendTypingStatus(true, targetAddress: widget.deviceAddress);
    } else if (text.isEmpty && _isTypingSent) {
      _isTypingSent = false;
      notifier.sendTypingStatus(false, targetAddress: widget.deviceAddress);
    }
  }

  void _connect() {
    if (widget.deviceAddress == null) return;
    ref.read(bluetoothProvider.notifier).connect(
          BluetoothDeviceEntity(
            name: widget.deviceName,
            address: widget.deviceAddress!,
            isPaired: true,
          ),
        );
  }

  Future<void> _startCall() async {
    final address = widget.deviceAddress;
    if (address == null) return;
    final error = await ref.read(callProvider.notifier).startCall(address, widget.deviceName);
    if (error != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  void _showActionSheet(ChatMessage message) {
    final notifier = ref.read(bluetoothProvider.notifier);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MessageActionSheet(
        message: message,
        onReactionSelected: (emoji) => notifier.sendReaction(message.id, emoji, targetAddress: widget.deviceAddress),
        onReply: () => setState(() => _replyingMessage = message),
        onDeleteLocal: () => notifier.deleteMessage(message.id, false, targetAddress: widget.deviceAddress),
        onDeleteForEveryone: () => notifier.deleteMessage(message.id, true, targetAddress: widget.deviceAddress),
      ),
    );
  }

  bool _joins(ChatMessage a, ChatMessage b) =>
      a.isMe == b.isMe &&
      TimeFormat.isSameDay(a.timestamp, b.timestamp) &&
      b.timestamp.difference(a.timestamp).inMinutes.abs() < _groupGapMinutes;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bluetoothProvider);
    final notifier = ref.read(bluetoothProvider.notifier);
    final messages = state.getMessagesFor(widget.deviceAddress);
    final connection = resolvePeerConnection(state, widget.deviceAddress);
    final isConnected = connection == PeerConnection.connected;
    final isPeerTyping = state.isPeerTyping(widget.deviceAddress);
    final hasPeer = widget.deviceAddress != null;

    // Follow new messages only when the user is already at the latest ones.
    ref.listen(bluetoothProvider, (previous, next) {
      final prevLen = previous?.getMessagesFor(widget.deviceAddress).length ?? 0;
      final nextLen = next.getMessagesFor(widget.deviceAddress).length;
      if (nextLen > prevLen && _isNearLatest) _scrollToLatest();
    });

    // Messages that appeared after the history loaded get an entrance animation.
    final freshIds = <String>{};
    if (_historyReady) {
      for (final m in messages) {
        if (_seenIds.add(m.id)) freshIds.add(m.id);
      }
    }

    final extra = isPeerTyping ? 1 : 0;

    return PopScope(
      onPopInvokedWithResult: (_, _) => notifier.setActiveChatAddress(null),
      child: Scaffold(
        appBar: ChatHeader(
          name: widget.deviceName,
          connection: connection,
          onConnect: (widget.deviceAddress != null && !state.isConnecting && state.isBluetoothEnabled) ? _connect : null,
          onDisconnect: notifier.disconnect,
          onOpenDevices: () => AppNavigator.openDevices(context),
          onCall: (hasPeer && state.isBluetoothEnabled && ref.read(callProvider.notifier).isSupported)
              ? _startCall
              : null,
        ),
        body: Column(
          children: [
            ConnectionStatusBanner(connection: connection, onTurnOnBluetooth: notifier.enableBluetooth),
            if (state.error != null) ErrorBanner(message: state.error!, onClose: notifier.clearError),
            Expanded(
              child: messages.isEmpty && !isPeerTyping
                  ? EmptyChatView(deviceName: widget.deviceName, isConnected: isConnected)
                  : Stack(
                      children: [
                        ListView.builder(
                          controller: _scrollController,
                          // Reversed so the chat opens at the latest messages.
                          reverse: true,
                          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.md),
                          itemCount: messages.length + extra,
                          itemBuilder: (context, reversedIndex) {
                            if (isPeerTyping && reversedIndex == 0) {
                              return const TypingIndicator(key: ValueKey('typing'));
                            }
                            final index = messages.length - 1 - (reversedIndex - extra);
                            final message = messages[index];
                            final prev = index > 0 ? messages[index - 1] : null;
                            final next = index < messages.length - 1 ? messages[index + 1] : null;
                            final showDate = prev == null || !TimeFormat.isSameDay(message.timestamp, prev.timestamp);

                            return MessageAppear(
                              key: ValueKey(message.id),
                              animate: freshIds.contains(message.id),
                              fromRight: message.isMe,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (showDate) DateSeparator(date: message.timestamp),
                                  MessageBubble(
                                    message: message,
                                    isFirstInGroup: showDate || !_joins(prev, message),
                                    isLastInGroup: next == null || !_joins(message, next),
                                    onLongPress: () => _showActionSheet(message),
                                    transferProgress: state.transferProgress[message.id],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        Positioned(
                          right: AppSpacing.lg,
                          bottom: AppSpacing.lg,
                          child: ValueListenableBuilder<bool>(
                            valueListenable: _showJumpToLatest,
                            builder: (context, show, _) => AnimatedScale(
                              scale: show ? 1 : 0,
                              duration: AppDurations.normal,
                              curve: Curves.easeOutBack,
                              child: _JumpToLatestButton(onTap: _scrollToLatest),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
            AnimatedSize(
              duration: AppDurations.normal,
              curve: Curves.easeOut,
              child: _replyingMessage == null
                  ? const SizedBox(width: double.infinity)
                  : ReplyPreviewBar(
                      replyMessage: _replyingMessage!,
                      peerName: widget.deviceName,
                      onCancel: () => setState(() => _replyingMessage = null),
                    ),
            ),
            MessageInputBar(
              controller: _messageController,
              isConnected: isConnected,
              onSend: _sendMessage,
              onChanged: _onTextChanged,
              onMore: hasPeer ? _showMore : null,
              onCamera: hasPeer ? () => _pickAndSend(AttachmentSource.camera) : null,
              onGallery: hasPeer ? () => _pickAndSend(AttachmentSource.gallery) : null,
              onVoiceRecorded: hasPeer ? _sendVoice : null,
              onLike: _sendLike,
            ),
          ],
        ),
      ),
    );
  }
}

class _JumpToLatestButton extends StatelessWidget {
  final VoidCallback onTap;
  const _JumpToLatestButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    return Material(
      color: air.surface,
      shape: CircleBorder(side: BorderSide(color: air.border)),
      elevation: 2,
      shadowColor: Colors.black26,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(Icons.keyboard_arrow_down_rounded, color: air.textPrimary),
        ),
      ),
    );
  }
}