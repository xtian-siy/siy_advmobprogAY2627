import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../services/chat_service.dart';

class ChatDetailScreen extends StatefulWidget {
  const ChatDetailScreen({super.key, required this.tappedUser});

  final Map<String, dynamic> tappedUser;

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  final ChatService _chatService = ChatService();
  final TextEditingController _messageController = TextEditingController();
  final FocusNode _messageFocus = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final Set<String> _requestedSeenIds = <String>{};

  // Stream of messages between the current user and the tapped user
  Stream<QuerySnapshot<Map<String, dynamic>>>? _messagesStream;
  Object? _roomError;
  bool _messageStreamFailed = false;
  bool _isSending = false;

  String get _otherUserId => (widget.tappedUser['uid'] ?? '').toString();

  String get _otherUserName {
    //get the name of the other user
    final fullName =
        '${widget.tappedUser['firstName'] ?? ''} ${widget.tappedUser['lastName'] ?? ''}'
            .trim();
    if (fullName.isNotEmpty) return fullName;
    final username = (widget.tappedUser['username'] ?? '').toString().trim();
    return username.isNotEmpty ? username : 'Chat';
  }

  @override
  void initState() { //initilize other conversation
    super.initState();
    if (_chatService.currentUser != null && _otherUserId.isNotEmpty) {
      _openConversation();
    }
  }

  Future<void> _openConversation() async { //open the conversation with the other user
    setState(() => _roomError = null);
    try {
      await _chatService.ensureRoom(_otherUserId);
      if (!mounted) return;
      if (_messagesStream != null) return;
      setState(() {
        _messagesStream = _chatService.getMessages(_otherUserId);
        _messageStreamFailed = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _roomError = error);
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _messageFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    // Send a message to the other user
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending) return;

    _messageController.clear();
    setState(() => _isSending = true);
    try {
      await _chatService.sendMessage(_otherUserId, text);
      if (mounted && (_messagesStream == null || _messageStreamFailed)) {
        setState(() {
          _roomError = null;
          _messageStreamFailed = false;
          _messagesStream = _chatService.getMessages(_otherUserId);
        });
      }
      if (mounted) _messageFocus.requestFocus();
    } catch (error) {
      if (!mounted) return;
      if (_messageController.text.isEmpty) {
        _messageController.text = text;
        _messageController.selection = TextSelection.collapsed(
          offset: text.length,
        );
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Message not sent: $error')));
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _markIncomingMessagesAsSeen(
    //mark incoming messages as seen
    List<QueryDocumentSnapshot<Map<String, dynamic>>> documents,
    String currentUserId,
  ) {
    final unseenIds = documents
        .where((document) {
          final data = document.data();
          final seenBy = List<String>.from(data['seenBy'] as List? ?? const []);
          return data['receiverId'] == currentUserId &&
              !seenBy.contains(currentUserId) &&
              !_requestedSeenIds.contains(document.id);
        })
        .map((document) => document.id)
        .toList();

    if (unseenIds.isEmpty) return;
    _requestedSeenIds.addAll(unseenIds);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await _chatService.markMessagesAsSeen(_otherUserId, unseenIds);
      } catch (_) {
        _requestedSeenIds.removeAll(unseenIds);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = _chatService.currentUser;
    if (currentUser == null || _otherUserId.isEmpty) {
      return Scaffold(
        appBar:
            AppBar(), // Show an empty app bar if the current user is not available or the other user ID is empty
        body: const Center(child: Text('This conversation is unavailable.')),
      );
    }

    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18.r,
              backgroundColor: colors.primaryContainer,
              child: Text(
                _otherUserName[0].toUpperCase(),
                style: TextStyle(
                  color: colors.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _otherUserName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    (widget.tappedUser['email'] ?? '').toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: 10.sp,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            // Display the list of messages in the chat
            child: _messagesStream == null
                ? Center(
                    child: _roomError == null
                        ? const CircularProgressIndicator.adaptive()
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Could not open this conversation.'),
                              TextButton(
                                onPressed: _openConversation,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                  )
                : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _messagesStream,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: CircularProgressIndicator.adaptive(),
                        );
                      }
                      if (snapshot.hasError) {
                        _messageStreamFailed = true;
                        //
                        final error = snapshot.error;
                        final denied =
                            error is FirebaseException &&
                            error.code == 'permission-denied';
                        return Center(
                          child: Padding(
                            padding: EdgeInsets.all(24.r),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(// Show an error message if the message stream fails to load
                                  denied
                                      ? 'Chat access is blocked by Firestore rules. Ask the app administrator to publish the updated rules.'
                                      : 'Could not load messages. Please check your connection and try again.',
                                  textAlign: TextAlign.center,
                                ),
                                TextButton(
                                  onPressed: () {
                                    setState(() => _messagesStream = null);
                                    _openConversation();
                                  },
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      // Get the list of message documents from the snapshot
                      _messageStreamFailed = false;
                      final documents = snapshot.data?.docs ?? const [];
                      _markIncomingMessagesAsSeen(documents, currentUser.uid);
                      if (documents.isEmpty) {
                        return _EmptyConversation(name: _otherUserName);
                      }

                      return ListView.builder(
                        controller: _scrollController,
                        reverse: true,
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: EdgeInsets.fromLTRB(12.w, 16.h, 12.w, 10.h),
                        itemCount: documents.length,
                        itemBuilder: (context, index) {
                          final document = documents[index];
                          final data = document.data();
                          return _AnimatedMessageBubble(
                            key: ValueKey(document.id),
                            data: data,
                            isMine: data['senderId'] == currentUser.uid,
                            isPending: document.metadata.hasPendingWrites,
                            otherUserId: _otherUserId,
                          );
                        },
                      );
                    },
                  ),
          ),
          // Message composer widget for sending new messages
          _MessageComposer(
            controller: _messageController,
            focusNode: _messageFocus,
            isSending: _isSending,
            onSend: _sendMessage,
          ),
        ],
      ),
    );
  }
}

// Widget to display an animated message bubble in the chat
class _AnimatedMessageBubble extends StatefulWidget {
  const _AnimatedMessageBubble({
    super.key,
    required this.data,
    required this.isMine,
    required this.isPending,
    required this.otherUserId,
  });

  final Map<String, dynamic> data;
  final bool isMine;
  final bool isPending;
  final String otherUserId;

  @override
  State<_AnimatedMessageBubble> createState() => _AnimatedMessageBubbleState();
}

// State class for the animated message bubble widget
class _AnimatedMessageBubbleState extends State<_AnimatedMessageBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: Offset(widget.isMine ? 0.10 : -0.10, 0.12),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _controller.forward();
  }

  // Initialize the animation for the message bubble
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final seenBy = List<String>.from(
      widget.data['seenBy'] as List? ?? const [],
    );
    final timestamp = widget.data['timestamp'];
    final time = timestamp is Timestamp
        ? TimeOfDay.fromDateTime(timestamp.toDate().toLocal()).format(context)
        : '';

    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _slide,
        child: Align(
          alignment: widget.isMine
              ? Alignment.centerRight
              : Alignment.centerLeft,
          child: Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.78,
            ),
            margin: EdgeInsets.only(bottom: 8.h),
            padding: EdgeInsets.fromLTRB(13.w, 9.h, 11.w, 7.h),
            decoration: BoxDecoration(
              color: widget.isMine
                  ? colors.primary
                  : colors.surfaceContainerHighest,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(18.r),
                topRight: Radius.circular(18.r),
                bottomLeft: Radius.circular(widget.isMine ? 18.r : 4.r),
                bottomRight: Radius.circular(widget.isMine ? 4.r : 18.r),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    (widget.data['message'] ?? '').toString(),
                    style: TextStyle(
                      color: widget.isMine
                          ? colors.onPrimary
                          : colors.onSurfaceVariant,
                      fontSize: 14.sp,
                      height: 1.35,
                    ),
                  ),
                ),
                SizedBox(height: 3.h),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      time,
                      style: TextStyle(
                        color: widget.isMine
                            ? colors.onPrimary.withValues(alpha: 0.72)
                            : colors.onSurfaceVariant.withValues(alpha: 0.72),
                        fontSize: 9.sp,
                      ),
                    ),
                    if (widget.isMine) ...[
                      SizedBox(width: 5.w),
                      _MessageStatus(
                        pending: widget.isPending,
                        seen: seenBy.contains(widget.otherUserId),
                        color: colors.onPrimary.withValues(alpha: 0.82),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Widget to display the status of a message (sending, delivered, seen)
class _MessageStatus extends StatelessWidget {
  const _MessageStatus({
    required this.pending,
    required this.seen,
    required this.color,
  });

  final bool pending;
  final bool seen;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (pending) {
      return Text(
        'Sending…',
        style: TextStyle(color: color, fontSize: 9.sp),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.done_all_rounded, size: 13.sp, color: color),
        SizedBox(width: 2.w),
        Text(
          seen ? 'Seen' : 'Delivered',
          style: TextStyle(color: color, fontSize: 9.sp),
        ),
      ],
    );
  }
}

// Widget for composing and sending messages in the chat
class _MessageComposer extends StatelessWidget {
  const _MessageComposer({
    required this.controller,
    required this.focusNode,
    required this.isSending,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isSending;
  final VoidCallback onSend;

  // Widget for composing and sending messages in the chat
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Container(
        padding: EdgeInsets.fromLTRB(12.w, 9.h, 12.w, 9.h),
        decoration: BoxDecoration(
          color: colors.surface,
          boxShadow: [
            BoxShadow(
              color: colors.shadow.withValues(alpha: 0.08),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),

        // Row containing the text field for message input and the send button
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                minLines: 1,
                maxLines: 5,
                onSubmitted: (_) => onSend(),
                decoration: InputDecoration(
                  hintText: 'Write a message…',
                  filled: true,
                  fillColor: colors.surfaceContainerHighest,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 16.w,
                    vertical: 11.h,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22.r),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22.r),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            SizedBox(width: 8.w),
            SizedBox.square(
              dimension: 46.r,
              child: FilledButton(
                onPressed: isSending ? null : onSend,
                style: FilledButton.styleFrom(
                  padding: EdgeInsets.zero,
                  shape: const CircleBorder(),
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: isSending
                      ? SizedBox.square(
                          key: const ValueKey('sending'),
                          dimension: 19.r,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2.4,
                          ),
                        )
                      : const Icon(
                          Icons.arrow_upward_rounded,
                          key: ValueKey('send'),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Widget to display when there are no messages in the conversation
class _EmptyConversation extends StatelessWidget {
  const _EmptyConversation({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(30.r),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.waving_hand_rounded, size: 46.sp, color: colors.primary),
            SizedBox(height: 14.h),
            Text(
              'Start a conversation with $name',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17.sp, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 5.h),
            Text(
              'Messages you send will appear here.',
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
