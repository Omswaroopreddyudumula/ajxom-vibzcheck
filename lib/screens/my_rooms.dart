import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../domain/repository.dart';
import '../state/app_controller.dart';
import '../ui/common.dart';
import 'room_screen.dart';
import 'profile_screen.dart';

class MyRoomsScreen extends StatefulWidget {
  const MyRoomsScreen({super.key});
  @override
  State<MyRoomsScreen> createState() => _MyRoomsScreenState();
}

class _MyRoomsScreenState extends State<MyRoomsScreen> {
  Stream<List<MusicRoom>>? rooms;
  String? uid;
  final filters = <String>{};
  String query = '';
  int revision = 0;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    if (app.profile?.id != uid) {
      uid = app.profile?.id;
      rooms = uid == null ? null : app.repository.watchRooms(uid!);
    }
  }

  void retry() => setState(() {
    rooms = AppScope.of(context).repository.watchRooms(uid!);
    revision++;
  });
  Future<void> roomDialog(bool join) async {
    final id = await showDialog<String>(
      context: context,
      builder: (c) => RoomFormDialog(
        join: join,
        repository: AppScope.of(context).repository,
      ),
    );
    if (id != null && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => RoomScreen(roomId: id)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vibzcheck'),
        actions: [
          IconButton(
            tooltip: 'Profile & settings',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            ),
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      body: PageBody(
        width: 900,
        children: [
          Text(
            'Welcome, ${app.profile?.name ?? 'Listener'}',
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text('Choose where you want to listen.'),
          FailureNotice(app.error),
          const SizedBox(height: 24),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              FilledButton.icon(
                onPressed: () => roomDialog(false),
                icon: const Icon(Icons.add),
                label: const Text('Create room'),
              ),
              OutlinedButton.icon(
                onPressed: () => roomDialog(true),
                icon: const Icon(Icons.group_add_outlined),
                label: const Text('Join with code'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          TextField(
            key: const Key('room-search'),
            decoration: const InputDecoration(
              labelText: 'Find your rooms',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (v) => setState(() => query = v.trim().toLowerCase()),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final tag in ['All', ...moods])
                ChoiceChip(
                  label: Text(tag),
                  selected: tag == 'All'
                      ? filters.isEmpty
                      : filters.contains(tag),
                  onSelected: (_) => setState(() {
                    if (tag == 'All') {
                      filters.clear();
                    } else if (!filters.add(tag)) {
                      filters.remove(tag);
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          StreamBuilder<List<MusicRoom>>(
            key: ValueKey(revision),
            stream: rooms,
            builder: (c, s) {
              if (s.hasError) {
                return FailureNotice(
                  'Your rooms could not be loaded. Check your connection or permissions.',
                  retry: retry,
                );
              }
              if (!s.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final items = s.data!
                  .where(
                    (r) =>
                        r.name.toLowerCase().contains(query) &&
                        (filters.isEmpty || filters.every(r.tags.contains)),
                  )
                  .toList();
              if (items.isEmpty) {
                return EmptyState(
                  title: s.data!.isEmpty
                      ? 'Your first room starts here'
                      : 'No matching rooms',
                  body: s.data!.isEmpty
                      ? 'Create a room or join with an invitation code.'
                      : 'Try another name or mood filter.',
                  action: TextButton(
                    onPressed: () => roomDialog(false),
                    child: const Text('Create room'),
                  ),
                );
              }
              return Column(
                children: [
                  for (final room in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(18),
                          leading: CircleAvatar(
                            child: Icon(
                              room.isOwner(uid!)
                                  ? Icons.headphones
                                  : Icons.groups_outlined,
                            ),
                          ),
                          title: Text(
                            room.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              '${room.memberIds.length} members · ${room.trackCount} tracks\n${room.isOwner(uid!) ? 'Owner' : 'Member'}${room.tags.isEmpty ? '' : ' · ${room.tags.join(' / ')}'}',
                            ),
                          ),
                          isThreeLine: true,
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => RoomScreen(roomId: room.id),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class RoomFormDialog extends StatefulWidget {
  const RoomFormDialog({
    super.key,
    required this.join,
    required this.repository,
  });
  final bool join;
  final VibzRepository repository;
  @override
  State<RoomFormDialog> createState() => _RoomFormDialogState();
}

class _RoomFormDialogState extends State<RoomFormDialog>
    with AsyncActions<RoomFormDialog> {
  final text = TextEditingController();
  final form = GlobalKey<FormState>();
  final tags = <String>{};
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    String? id;
    final ok = await act(() async {
      id = widget.join
          ? await widget.repository.joinRoom(text.text)
          : await widget.repository.createRoom(text.text, tags.toList());
    });
    if (ok && mounted) {
      widget.repository.event(widget.join ? 'room_joined' : 'room_created');
      Navigator.pop(context, id);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.join ? 'Join a room' : 'Create a room'),
    content: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              key: const Key('room-form-input'),
              controller: text,
              enabled: !busy,
              maxLength: widget.join ? 12 : 60,
              textCapitalization: widget.join
                  ? TextCapitalization.characters
                  : TextCapitalization.words,
              decoration: InputDecoration(
                labelText: widget.join ? 'Invitation code' : 'Room name',
              ),
              validator: (v) => widget.join
                  ? (RegExp(r'^[A-Za-z0-9]{6,12}$').hasMatch((v ?? '').trim())
                        ? null
                        : 'Enter the 6–12 character invitation code.')
                  : validateName(v ?? ''),
            ),
            if (!widget.join) ...[
              const SizedBox(height: 12),
              const Text('Room moods'),
              MoodPicker(
                selected: tags,
                changed: (v) => setState(
                  () => tags.contains(v) ? tags.remove(v) : tags.add(v),
                ),
              ),
            ],
            FailureNotice(failure),
            if (busy) const LinearProgressIndicator(),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: busy ? null : save,
        child: Text(widget.join ? 'Join room' : 'Create room'),
      ),
    ],
  );
}
