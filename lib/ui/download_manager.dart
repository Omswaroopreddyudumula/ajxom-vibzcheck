import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'common.dart';

class DownloadManager extends StatefulWidget {
  const DownloadManager({super.key});
  @override
  State<DownloadManager> createState() => _DownloadManagerState();
}

class _DownloadManagerState extends State<DownloadManager>
    with AsyncActions<DownloadManager> {
  List<File> files = [];
  bool loaded = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    await act(() async {
      final found = <File>[];
      if (!kIsWeb) {
        final directory = await getApplicationSupportDirectory();
        await for (final entry in directory.list()) {
          if (entry is File &&
              entry.uri.pathSegments.last.startsWith('vibz-preview-') &&
              (entry.path.endsWith('.mp3') || entry.path.endsWith('.wav'))) {
            found.add(entry);
          }
        }
      }
      if (mounted) {
        setState(() {
          files = found;
          loaded = true;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Saved previews')),
    body: PageBody(
      children: [
        const Text(
          'Only previews permitted for download are stored here. Removing one frees device storage.',
        ),
        FailureNotice(failure, retry: load),
        if (!loaded && busy) const Center(child: CircularProgressIndicator()),
        if (loaded && files.isEmpty)
          const EmptyState(
            title: 'No saved previews',
            body: 'Save an available, permitted preview from the shared queue to listen offline.',
            icon: Icons.download_outlined,
          ),
        for (final file in files)
          ListTile(
            leading: const Icon(Icons.audio_file_outlined),
            title: Text(
              file.uri.pathSegments.last
                  .replaceFirst('vibz-preview-', '')
                  .replaceFirst(RegExp(r'\.(mp3|wav)$'), ''),
            ),
            trailing: IconButton(
              tooltip: 'Remove saved preview',
              icon: const Icon(Icons.delete_outline),
              onPressed: busy
                  ? null
                  : () async {
                      if (await confirm(
                        context,
                        'Remove saved preview?',
                        'This removes the downloaded audio from this device.',
                      )) {
                        final ok = await act(() => file.delete());
                        if (ok) await load();
                      }
                    },
            ),
          ),
      ],
    ),
  );
}
