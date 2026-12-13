import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../domain/models.dart';

const syntheticPreviewUrl = 'asset://vibzcheck-demo';
const syntheticPreviewAsset = 'assets/audio/vibzcheck-demo.wav';

/// Downloads only explicitly permitted sources. Spotify metadata defaults to
/// cachePermitted=false; the bundled tone is an original synthetic test source.
class PreviewCache {
  PreviewCache({
    Future<Directory> Function()? directory,
    http.Client? client,
    Future<Uint8List> Function()? asset,
  }) : directory = directory ?? getApplicationSupportDirectory,
       client = client ?? http.Client(),
       asset =
           asset ??
           (() => rootBundle
               .load(syntheticPreviewAsset)
               .then((b) => b.buffer.asUint8List()));
  final Future<Directory> Function() directory;
  final http.Client client;
  final Future<Uint8List> Function() asset;
  static const maxBytes = 5 * 1024 * 1024;
  Future<File> fileFor(MusicTrack track) async {
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(track.id)) {
      throw const ServiceFailure('Invalid preview identifier.');
    }
    final dir = await directory();
    await dir.create(recursive: true);
    final suffix = track.previewUrl == syntheticPreviewUrl ? 'wav' : 'mp3';
    return File('${dir.path}/vibz-preview-${track.id}.$suffix');
  }

  Future<File> save(MusicTrack track) async {
    if (!track.cachePermitted) {
      throw const ServiceFailure('This preview is not licensed for download.');
    }
    final file = await fileFor(track);
    final partial = File('${file.path}.part');
    try {
      final bytes = <int>[];
      if (track.previewUrl == syntheticPreviewUrl) {
        bytes.addAll(await asset());
      } else {
        final uri = Uri.tryParse(track.previewUrl ?? '');
        if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
          throw const ServiceFailure('No downloadable preview is available.');
        }
        final response = await client
            .send(http.Request('GET', uri))
            .timeout(const Duration(seconds: 15));
        if (response.statusCode != 200) {
          throw const ServiceFailure(
            'Preview download failed. Please try again.',
          );
        }
        if ((response.contentLength ?? 0) > maxBytes) {
          throw const ServiceFailure(
            'Preview exceeds the 5 MB download limit.',
          );
        }
        await for (final chunk in response.stream.timeout(
          const Duration(seconds: 15),
        )) {
          bytes.addAll(chunk);
          if (bytes.length > maxBytes) {
            throw const ServiceFailure(
              'Preview exceeds the 5 MB download limit.',
            );
          }
        }
      }
      if (bytes.isEmpty || bytes.length > maxBytes) {
        throw const ServiceFailure(
          'Preview is empty or exceeds the 5 MB download limit.',
        );
      }
      await partial.writeAsBytes(bytes, flush: true);
      await partial.rename(file.path);
      return file;
    } finally {
      if (await partial.exists()) await partial.delete();
    }
  }

  void dispose() => client.close();
}
