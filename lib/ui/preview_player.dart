import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/models.dart';
import '../services/preview_cache.dart';
import 'common.dart';

class PreviewPlayer extends StatefulWidget {
  const PreviewPlayer({
    super.key,
    required this.track,
    required this.onListened,
  });
  final MusicTrack track;
  final Future<void> Function() onListened;
  @override
  State<PreviewPlayer> createState() => _PreviewPlayerState();
}

class _PreviewPlayerState extends State<PreviewPlayer>
    with AsyncActions<PreviewPlayer> {
  final player = AudioPlayer();
  final cache = PreviewCache();
  StreamSubscription<Duration>? positionSub;
  StreamSubscription<PlayerState>? stateSub;
  StreamSubscription<void>? completeSub;
  Duration position = Duration.zero;
  bool playing = false, cached = false, recorded = false;
  Timer? limit;
  @override
  void initState() {
    super.initState();
    positionSub = player.onPositionChanged.listen((p) {
      if (!mounted) return;
      setState(() => position = p);
      if (p >= const Duration(seconds: 30)) {
        player.stop();
        recordListen();
      }
    });
    stateSub = player.onPlayerStateChanged.listen((s) {
      if (mounted) setState(() => playing = s == PlayerState.playing);
    });
    completeSub = player.onPlayerComplete.listen((_) {
      limit?.cancel();
      recordListen();
    });
    checkCache();
  }

  void recordListen() {
    if (recorded) return;
    recorded = true;
    widget.onListened().catchError((Object _) {
      if (mounted) {
        setState(
          () => failure =
              'Preview played, but the listening event could not be saved.',
        );
      }
    });
  }

  Future<void> checkCache() async {
    if (kIsWeb) return;
    try {
      final file = await cache.fileFor(widget.track);
      final exists = await file.exists();
      if (mounted) setState(() => cached = exists);
    } catch (_) {
      if (mounted) {
        setState(() => failure = 'Offline preview storage is unavailable.');
      }
    }
  }

  @override
  void dispose() {
    limit?.cancel();
    positionSub?.cancel();
    stateSub?.cancel();
    completeSub?.cancel();
    player.dispose();
    cache.dispose();
    super.dispose();
  }

  Future<void> play() async {
    await act(() async {
      if (playing) {
        await player.pause();
        limit?.cancel();
        return;
      }
      if (player.state == PlayerState.paused) {
        await player.resume();
        limit?.cancel();
        limit = Timer(const Duration(seconds: 30) - position, () {
          player.stop();
          recordListen();
        });
        return;
      }
      final file = kIsWeb ? null : await cache.fileFor(widget.track);
      if (file != null && await file.exists()) {
        await player.play(DeviceFileSource(file.path));
      } else if (widget.track.previewUrl == syntheticPreviewUrl) {
        await player.play(
          AssetSource(syntheticPreviewAsset.replaceFirst('assets/', '')),
        );
      } else {
        final url = widget.track.previewUrl;
        final uri = url == null ? null : Uri.tryParse(url);
        if (uri == null || uri.scheme != 'https') {
          throw const ServiceFailure(
            'No preview is available for this track. Open it in Spotify.',
          );
        }
        await player.play(UrlSource(url!));
      }
      limit?.cancel();
      limit = Timer(const Duration(seconds: 30), () {
        player.stop();
        recordListen();
      });
    });
  }

  Future<void> download() async {
    await act(() async {
      await cache.save(widget.track);
      if (mounted) setState(() => cached = true);
    });
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '30-second preview',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text('${widget.track.title} — ${widget.track.artist}'),
          if (widget.track.previewUrl == syntheticPreviewUrl)
            const Text(
              'Original synthetic test tone · 30 seconds · Download permitted',
            ),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: (position.inMilliseconds / 30000).clamp(0, 1),
          ),
          const SizedBox(height: 8),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              IconButton.filled(
                tooltip: playing ? 'Pause preview' : 'Play preview',
                onPressed: busy ? null : play,
                icon: Icon(playing ? Icons.pause : Icons.play_arrow),
              ),
              Text('${position.inSeconds.clamp(0, 30)} / 30 sec'),
              if (cached) const Chip(label: Text('Saved for offline')),
              if (widget.track.cachePermitted && !kIsWeb)
                TextButton.icon(
                  onPressed: busy
                      ? null
                      : cached
                      ? () async {
                          await act(() async {
                            await player.stop();
                            await (await cache.fileFor(widget.track)).delete();
                            if (mounted) setState(() => cached = false);
                          });
                        }
                      : download,
                  icon: Icon(cached ? Icons.delete_outline : Icons.download),
                  label: Text(cached ? 'Remove download' : 'Save preview'),
                ),
              if (widget.track.spotifyUrl != null)
                TextButton(
                  onPressed: () async {
                    await act(() async {
                      final uri = Uri.tryParse(widget.track.spotifyUrl!);
                      if (uri == null ||
                          uri.scheme != 'https' ||
                          uri.host != 'open.spotify.com' ||
                          !await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          )) {
                        throw const ServiceFailure(
                          'Spotify could not be opened.',
                        );
                      }
                    });
                  },
                  child: const Text('Open Spotify'),
                ),
            ],
          ),
          if (widget.track.previewUrl == null && !cached)
            const Text('Preview unavailable for this track.'),
          FailureNotice(failure),
        ],
      ),
    ),
  );
}
