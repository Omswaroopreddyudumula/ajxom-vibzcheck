import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/models.dart';
import '../domain/recommendations.dart';
import '../state/app_controller.dart';
import '../ui/common.dart';
import '../ui/preview_player.dart';
import 'search_screen.dart';
import 'chat_screen.dart';

class RoomScreen extends StatefulWidget {
  const RoomScreen({super.key, required this.roomId});
  final String roomId;
  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> with AsyncActions<RoomScreen> {
  Stream<MusicRoom?>? room;
  Stream<List<MusicTrack>>? tracks;
  MusicTrack? selected;
  bool showSuggestions = true, useRecent = false;
  int revision = 0;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    room ??= AppScope.of(context).repository.watchRoom(widget.roomId);
    tracks ??= AppScope.of(context).repository.watchTracks(widget.roomId);
  }

  void retry() => setState(() {
    final r = AppScope.of(context).repository;
    room = r.watchRoom(widget.roomId);
    tracks = r.watchTracks(widget.roomId);
    revision++;
  });
  Future<void> invite() async {
    String? code;
    final ok = await act(() async {
      code = await AppScope.of(context).repository.inviteCode(widget.roomId);
    });
    if (!ok || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Invite to this room'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Share this code with someone you want to invite.'),
            const SizedBox(height: 16),
            SelectableText(
              code!,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: code!));
              if (c.mounted) {
                ScaffoldMessenger.of(c).showSnackBar(
                  const SnackBar(content: Text('Invitation code copied.')),
                );
              }
            },
            icon: const Icon(Icons.copy),
            label: const Text('Copy code'),
          ),
        ],
      ),
    );
  }

  Future<void> members(MusicRoom r) async {
    final uid = AppScope.of(context).profile!.id;
    final removal = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Room members',
                style: Theme.of(c).textTheme.titleLarge,
              ),
            ),
            for (final id in r.memberIds)
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(
                  id == uid
                      ? 'You'
                      : 'Member ${id.length > 6 ? id.substring(id.length - 6) : id}',
                ),
                subtitle: Text(id == r.ownerId ? 'Owner' : 'Member'),
                trailing: r.isOwner(uid) && id != uid
                    ? IconButton(
                        tooltip: 'Remove member',
                        icon: const Icon(Icons.person_remove_outlined),
                        onPressed: () => Navigator.pop(c, id),
                      )
                    : null,
              ),
          ],
        ),
      ),
    );
    if (removal != null &&
        mounted &&
        await confirm(
          context,
          'Remove member?',
          'They will lose access to this room and its messages.',
        )) {
      if (mounted) {
        await act(
          () => AppScope.of(context).repository.removeMember(r.id, removal),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return SessionPage(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Shared room'),
          actions: [
            IconButton(
              tooltip: 'Refresh room',
              onPressed: retry,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: StreamBuilder<MusicRoom?>(
          key: ValueKey(revision),
          stream: room,
          builder: (c, r) {
            if (r.hasError) {
              return PageBody(
                children: [
                  FailureNotice(
                    'Room could not be loaded. Check access and connection.',
                    retry: retry,
                  ),
                ],
              );
            }
            if (!r.hasData && r.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (r.data == null || !r.data!.contains(app.profile!.id)) {
              return const EmptyState(
                title: 'Room unavailable',
                body: 'This room was removed or your membership changed.',
                icon: Icons.lock_outline,
              );
            }
            final value = r.data!;
            final owner = value.isOwner(app.profile!.id);
            return PageBody(
              width: 900,
              children: [
                Text(
                  value.name,
                  style: Theme.of(context).textTheme.headlineMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  '${value.memberIds.length} members · ${owner ? 'You own this room' : 'Member'}',
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: busy
                          ? null
                          : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    SearchScreen(roomId: widget.roomId),
                              ),
                            ),
                      icon: const Icon(Icons.add),
                      label: const Text('Add tracks'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ChatScreen(
                            roomId: value.id,
                            roomName: value.name,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: const Text('Room chat'),
                    ),
                    if (owner)
                      OutlinedButton.icon(
                        onPressed: busy ? null : invite,
                        icon: const Icon(Icons.link),
                        label: const Text('Invite'),
                      ),
                    TextButton(
                      onPressed: () => members(value),
                      child: const Text('Members'),
                    ),
                    if (!owner)
                      TextButton(
                        onPressed: busy
                            ? null
                            : () async {
                                if (await confirm(
                                  context,
                                  'Leave room?',
                                  'You will need a new invitation to rejoin.',
                                )) {
                                  if (mounted) {
                                    final ok = await act(
                                      () => app.repository.leaveRoom(value.id),
                                    );
                                    if (ok && context.mounted) {
                                      Navigator.pop(context);
                                    }
                                  }
                                }
                              },
                        child: const Text('Leave room'),
                      ),
                  ],
                ),
                FailureNotice(failure),
                const SizedBox(height: 20),
                StreamBuilder<List<MusicTrack>>(
                  stream: tracks,
                  builder: (c, s) {
                    if (s.hasError) {
                      return FailureNotice(
                        'The queue could not be loaded.',
                        retry: retry,
                      );
                    }
                    if (!s.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final items = orderedQueue(s.data!);
                    if (items.isEmpty) {
                      return const EmptyState(
                        title: 'Build your shared queue',
                        body: 'Add a track, then let the room vote on what comes next.',
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'The queue',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ),
                            const Tooltip(
                              message: 'Most votes first; ties use earliest addition, then track ID.',
                              child: Icon(Icons.info_outline, size: 20),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'One vote per member per track. Tap again to remove yours.',
                        ),
                        const SizedBox(height: 12),
                        for (final (index, t) in items.indexed)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: LayoutBuilder(
                                  builder: (c, box) {
                                    final voted = t.voterIds.contains(
                                      app.profile!.id,
                                    );
                                    final info = Row(
                                      children: [
                                        Text(
                                          '${index + 1}'.padLeft(2, '0'),
                                          style: Theme.of(c)
                                              .textTheme
                                              .labelLarge,
                                        ),
                                        const SizedBox(width: 10),
                                        TrackArtwork(t.artworkUrl),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                t.title,
                                                style: Theme.of(c)
                                                    .textTheme
                                                    .titleMedium,
                                              ),
                                              Text(t.artist),
                                            ],
                                          ),
                                        ),
                                      ],
                                    );
                                    final buttons = Wrap(
                                      spacing: 4,
                                      alignment: WrapAlignment.end,
                                      children: [
                                        IconButton(
                                          tooltip: 'Preview ${t.title}',
                                          onPressed: () =>
                                              setState(() => selected = t),
                                          icon: const Icon(
                                            Icons.play_circle_outline,
                                          ),
                                        ),
                                        FilterChip(
                                          label: Text(
                                            '${t.votes} ${t.votes == 1 ? 'vote' : 'votes'}',
                                          ),
                                          avatar: Icon(
                                            voted
                                                ? Icons.thumb_up
                                                : Icons.thumb_up_outlined,
                                            size: 18,
                                          ),
                                          selected: voted,
                                          onSelected: busy
                                              ? null
                                              : (_) => act(
                                                  () => app.repository.setVote(
                                                    value.id,
                                                    t.id,
                                                    !voted,
                                                  ),
                                                ),
                                        ),
                                        if (owner)
                                          IconButton(
                                            tooltip: 'Remove ${t.title}',
                                            onPressed: busy
                                                ? null
                                                : () async {
                                                    if (await confirm(
                                                      context,
                                                      'Remove track?',
                                                      '${t.title} and its votes will be removed from this room.',
                                                    )) {
                                                      if (mounted) {
                                                        await act(
                                                          () => app.repository
                                                              .removeTrack(
                                                                value.id,
                                                                t.id,
                                                              ),
                                                        );
                                                      }
                                                    }
                                                  },
                                            icon: const Icon(
                                              Icons.delete_outline,
                                            ),
                                          ),
                                      ],
                                    );
                                    return box.maxWidth < 580
                                        ? Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              info,
                                              const SizedBox(height: 8),
                                              buttons,
                                            ],
                                          )
                                        : Row(
                                            children: [
                                              Expanded(child: info),
                                              buttons,
                                            ],
                                          );
                                  },
                                ),
                              ),
                            ),
                          ),
                        if (app.recommendationsEnabled && showSuggestions)
                          _recommendations(items)
                        else if (app.recommendationsEnabled)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: () =>
                                  setState(() => showSuggestions = true),
                              child: const Text('Show Up next'),
                            ),
                          ),
                        if (selected != null) ...[
                          const SizedBox(height: 16),
                          PreviewPlayer(
                            key: ValueKey(selected!.id),
                            track: selected!,
                            onListened: () => app.repository.recordListen(
                              widget.roomId,
                              selected!.id,
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _recommendations(List<MusicTrack> items) {
    final result = recommendNext(items);
    final list = useRecent ? recentTracks(items) : result.tracks;
    return Card(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Up next',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Dismiss suggestions',
                  onPressed: () => setState(() => showSuggestions = false),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Text(
              useRecent
                  ? 'Recently added tracks'
                  : result.fallback
                  ? 'Suggestion with limited history'
                  : 'Based on room votes and preview listens',
            ),
            const SizedBox(height: 10),
            for (final t in list)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Text(
                  '• ${t.title} — ${t.artist}',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: const Text('Why these tracks?'),
                      content: Text(result.reason),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(c),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  ),
                  child: const Text('Why these?'),
                ),
                TextButton(
                  onPressed: () => setState(() => useRecent = !useRecent),
                  child: Text(
                    useRecent ? 'Use suggestions' : 'Use recent order',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
