import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vibzcheck/domain/models.dart';
import 'package:vibzcheck/services/preview_cache.dart';

void main() {
  late Directory dir;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('vibz-preview-test');
  });
  tearDown(() async {
    await dir.delete(recursive: true);
  });
  MusicTrack track({
    bool permitted = true,
    String? url = syntheticPreviewUrl,
    String id = 'fixture',
  }) => MusicTrack(
    id: id,
    title: 'Test',
    artist: 'Synthetic',
    addedAt: DateTime.utc(2026),
    previewUrl: url,
    cachePermitted: permitted,
  );
  test('bundled permitted preview is persisted atomically and readable after a new cache instance', () async {
    final cache = PreviewCache(
      directory: () async => dir,
      asset: () async => Uint8List.fromList([1, 2, 3]),
    );
    addTearDown(cache.dispose);
    final file = await cache.save(track());
    expect(await file.readAsBytes(), [1, 2, 3]);
    final reopened = PreviewCache(directory: () async => dir);
    addTearDown(reopened.dispose);
    expect(await (await reopened.fileFor(track())).exists(), true);
    expect(dir.listSync().where((f) => f.path.endsWith('.part')), isEmpty);
  });
  test('unpermitted preview is rejected before any fetch', () async {
    var fetched = false;
    final cache = PreviewCache(
      directory: () async => dir,
      client: MockClient((_) async {
        fetched = true;
        return http.Response('audio', 200);
      }),
    );
    addTearDown(cache.dispose);
    await expectLater(
      cache.save(
        track(permitted: false, url: 'https://example.test/audio.mp3'),
      ),
      throwsA(isA<ServiceFailure>()),
    );
    expect(fetched, false);
  });
  test('insecure and arbitrary asset URLs are rejected', () async {
    final cache = PreviewCache(directory: () async => dir);
    addTearDown(cache.dispose);
    for (final url in ['http://example.test/a', 'asset://private-file']) {
      await expectLater(
        cache.save(track(url: url)),
        throwsA(isA<ServiceFailure>()),
      );
    }
  });
  test(
    'empty and oversized downloads leave no completed or partial file',
    () async {
      for (final bytes in [
        Uint8List(0),
        Uint8List(PreviewCache.maxBytes + 1),
      ]) {
        final cache = PreviewCache(
          directory: () async => dir,
          client: MockClient((_) async => http.Response.bytes(bytes, 200)),
        );
        addTearDown(cache.dispose);
        await expectLater(
          cache.save(track(url: 'https://example.test/audio.mp3')),
          throwsA(isA<ServiceFailure>()),
        );
        expect(dir.listSync(), isEmpty);
      }
    },
  );
  test(
    'failed response and invalid identifier never create a cached preview',
    () async {
      final cache = PreviewCache(
        directory: () async => dir,
        client: MockClient((_) async => http.Response('failed', 503)),
      );
      addTearDown(cache.dispose);
      await expectLater(
        cache.save(track(url: 'https://example.test/audio.mp3')),
        throwsA(isA<ServiceFailure>()),
      );
      await expectLater(
        cache.fileFor(track(id: '../outside')),
        throwsA(isA<ServiceFailure>()),
      );
      expect(dir.listSync(), isEmpty);
    },
  );
}
