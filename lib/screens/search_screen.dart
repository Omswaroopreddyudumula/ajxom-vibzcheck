import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../state/app_controller.dart';
import '../ui/common.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.roomId});
  final String roomId;
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final query = TextEditingController();
  Timer? debounce;
  int request = 0;
  bool loading = false, searched = false;
  String? error;
  final filters = <String>{};
  List<MusicTrack> results = [];
  Set<String> added = {}, adding = {};
  StreamSubscription<List<MusicTrack>>? sub;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sub ??= AppScope.of(context).repository
        .watchTracks(widget.roomId)
        .listen(
          (tracks) {
            if (mounted) {
              setState(() => added = tracks.map((t) => t.id).toSet());
            }
          },
          onError: (Object e) {
            if (mounted) {
              setState(
                () => error = 'Room membership or queue could not be checked.',
              );
            }
          },
        );
  }

  @override
  void dispose() {
    request++;
    debounce?.cancel();
    query.dispose();
    sub?.cancel();
    super.dispose();
  }

  void changed(String value) {
    debounce?.cancel();
    request++;
    setState(() {
      loading = false;
      searched = false;
      results = [];
      error = null;
    });
    if (value.trim().length >= 2) {
      debounce = Timer(const Duration(milliseconds: 450), search);
    }
  }

  Future<void> search() async {
    debounce?.cancel();
    final value = query.text.trim();
    if (value.length < 2) {
      setState(() => error = 'Enter at least 2 characters.');
      return;
    }
    final token = ++request;
    setState(() {
      loading = true;
      error = null;
      searched = true;
    });
    try {
      final list = await AppScope.of(context).repository.searchTracks(value);
      if (mounted && token == request) setState(() => results = list);
    } catch (e) {
      if (mounted && token == request) setState(() => error = errorText(e));
    } finally {
      if (mounted && token == request) setState(() => loading = false);
    }
  }

  Future<void> add(MusicTrack t) async {
    if (adding.contains(t.id) || added.contains(t.id)) return;
    setState(() {
      adding.add(t.id);
      error = null;
    });
    final repo = AppScope.of(context).repository;
    try {
      await repo.addTrack(widget.roomId, t);
      if (mounted) {
        setState(() => added.add(t.id));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${t.title} added to the room.')),
        );
      }
      await repo.event('track_added');
    } catch (e) {
      if (mounted) setState(() => error = errorText(e));
    } finally {
      if (mounted) setState(() => adding.remove(t.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = results
        .where((t) => filters.isEmpty || filters.every(t.tags.contains))
        .toList();
    return SessionPage(
      child: Scaffold(
        appBar: AppBar(title: const Text('Search & add tracks')),
        body: PageBody(
          children: [
            Text(
              'Find the next track',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            const Text('Search tracks and artists on Spotify.'),
            const SizedBox(height: 24),
            TextField(
              key: const Key('track-search'),
              controller: query,
              onChanged: changed,
              onSubmitted: (_) => search(),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: 'Search Spotify',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: 'Search tracks',
                  onPressed: search,
                  icon: const Icon(Icons.arrow_forward),
                ),
              ),
            ),
            const SizedBox(height: 14),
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
            FailureNotice(error, retry: error == null ? null : search),
            if (loading)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (!searched)
              const EmptyState(
                title: 'Music starts with a search',
                body: 'Enter at least two characters to discover tracks.',
                icon: Icons.search,
              )
            else if (items.isEmpty && error == null)
              const EmptyState(
                title: 'No tracks found',
                body: 'Try another title, artist or mood filter.',
                icon: Icons.search_off,
              )
            else ...[
              for (final t in items)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        TrackArtwork(t.artworkUrl),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.title,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(t.artist),
                              if (t.previewUrl == null)
                                const Text(
                                  'No preview available',
                                  style: TextStyle(fontSize: 12),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed:
                              added.contains(t.id) || adding.contains(t.id)
                              ? null
                              : () => add(t),
                          child: Text(
                            added.contains(t.id)
                                ? 'Added'
                                : adding.contains(t.id)
                                ? 'Adding…'
                                : 'Add',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 14),
            const Text(
              'Tracks return to the shared queue. Duplicate selections are prevented.',
            ),
          ],
        ),
      ),
    );
  }
}
