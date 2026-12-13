import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../state/app_controller.dart';
import '../ui/common.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.roomId, required this.roomName});
  final String roomId, roomName;
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with AsyncActions<ChatScreen> {
  final message = TextEditingController(), scroll = ScrollController();
  Stream<List<RoomMessage>>? stream;
  String? token;
  int previousLength = 0;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    stream ??= AppScope.of(context).repository.watchMessages(widget.roomId);
  }

  @override
  void dispose() {
    message.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final invalid = validateMessage(message.text);
    if (invalid != null) {
      setState(() => failure = invalid);
      return;
    }
    final repo = AppScope.of(context).repository;
    final draft = message.text;
    token ??=
        '${AppScope.of(context).profile!.id}-${DateTime.now().microsecondsSinceEpoch}';
    final ok = await act(() => repo.sendMessage(widget.roomId, draft, token!));
    if (ok && mounted) {
      if (message.text == draft) message.clear();
      token = null;
      await repo.event('message_sent');
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = AppScope.of(context).profile?.id;
    return SessionPage(
      child: Scaffold(
        appBar: AppBar(title: Text('${widget.roomName} / Chat')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Icon(Icons.lock_outline, size: 16),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Members only · Messages stay with this room',
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: StreamBuilder<List<RoomMessage>>(
                      stream: stream,
                      builder: (c, s) {
                        if (s.hasError) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: FailureNotice(
                                'Messages could not be loaded. Check your room access.',
                                retry: () => setState(
                                  () =>
                                      stream = AppScope.of(context).repository
                                          .watchMessages(widget.roomId),
                                ),
                              ),
                            ),
                          );
                        }
                        if (!s.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        if (s.data!.isEmpty) {
                          return const EmptyState(
                            title: 'Start the conversation',
                            body: 'Share a track or tell the room what you want to hear.',
                            icon: Icons.chat_bubble_outline,
                          );
                        }
                        final list = s.data!;
                        if (list.length != previousLength) {
                          final follow =
                              !scroll.hasClients ||
                              scroll.position.extentAfter < 140;
                          previousLength = list.length;
                          if (follow) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted && scroll.hasClients) {
                                scroll.animateTo(
                                  scroll.position.maxScrollExtent,
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOut,
                                );
                              }
                            });
                          }
                        }
                        return ListView.builder(
                          controller: scroll,
                          padding: const EdgeInsets.all(18),
                          itemCount: list.length,
                          itemBuilder: (c, i) {
                            final m = list[i];
                            final mine = m.authorId == uid;
                            return Align(
                              alignment: mine
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                constraints: const BoxConstraints(
                                  maxWidth: 520,
                                ),
                                margin: EdgeInsets.only(
                                  bottom: 12,
                                  left: mine ? 32 : 0,
                                  right: mine ? 0 : 32,
                                ),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: mine
                                      ? Theme.of(c).colorScheme.primaryContainer
                                      : Theme.of(c)
                                            .colorScheme
                                            .surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      mine ? 'You' : m.authorName,
                                      style: Theme.of(c).textTheme.labelLarge,
                                    ),
                                    const SizedBox(height: 6),
                                    SelectableText(m.text),
                                    const SizedBox(height: 7),
                                    Text(
                                      m.pending
                                          ? 'Waiting to sync'
                                          : TimeOfDay.fromDateTime(
                                              m.createdAt.toLocal(),
                                            ).format(c),
                                      style: Theme.of(c).textTheme.labelSmall,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                    child: Column(
                      children: [
                        FailureNotice(failure),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextField(
                                key: const Key('message-input'),
                                controller: message,
                                enabled: !busy,
                                minLines: 1,
                                maxLines: 4,
                                maxLength: 500,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                decoration: const InputDecoration(
                                  labelText: 'Message',
                                  hintText: 'Write a message',
                                ),
                                onChanged: (_) {
                                  if (token != null) token = null;
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: IconButton.filled(
                                tooltip: 'Send message',
                                onPressed: busy ? null : send,
                                icon: busy
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.send),
                              ),
                            ),
                          ],
                        ),
                        const Text(
                          'If sending fails, your draft stays here so you can retry.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
