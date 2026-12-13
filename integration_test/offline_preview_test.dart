import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:vibzcheck/domain/models.dart';
import 'package:vibzcheck/services/preview_cache.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'permitted 30-second preview plays from persistent storage with device network disabled',
    (tester) async {
      const reopen = bool.fromEnvironment('VIBZCHECK_VERIFY_CACHE_ONLY');
      final track = MusicTrack(
        id: 'offline-verification',
        title: 'Original synthetic signal',
        artist: 'Vibzcheck test fixture',
        addedAt: DateTime.utc(2026),
        previewUrl: syntheticPreviewUrl,
        cachePermitted: true,
      );
      final cache = PreviewCache();
      final player = AudioPlayer();
      try {
        if (!reopen) await cache.save(track);
        final file = await cache.fileFor(track);
        expect(await file.exists(), true);
        final header = await file.openRead(0, 4).first;
        expect(String.fromCharCodes(header), 'RIFF');
        await player.play(DeviceFileSource(file.path));
        await Future<void>.delayed(const Duration(milliseconds: 1200));
        expect(
          (await player.getCurrentPosition())!.inMilliseconds,
          greaterThan(0),
        );
        expect((await player.getDuration())!.inSeconds, 30);
        final completed = player.onPlayerComplete.first.timeout(
          const Duration(seconds: 8),
        );
        await player.seek(const Duration(seconds: 29));
        await completed;
        if (reopen) {
          await file.delete();
          expect(await file.exists(), false);
        }
      } finally {
        await player.dispose();
        cache.dispose();
      }
    },
  );
}
