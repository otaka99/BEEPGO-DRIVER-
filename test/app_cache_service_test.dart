import 'dart:io';

import 'package:beepgo_driver/services/app_cache_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppCacheService', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('beepgo_cache_test_');
      SharedPreferences.setMockInitialValues({
        'currentUser': '{"id":1}',
        'otpRequired': false,
        'workingStatus': 'active',
        'tokenStorageInstalled': true,
        'beepgo_trip_readiness_state_42': '{"ready":true}',
      });
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('sizeBytes sums nested files in temp directory', () async {
      final subDir = Directory('${tempDir.path}/images');
      await subDir.create(recursive: true);
      await File('${tempDir.path}/a.tmp').writeAsBytes(List<int>.filled(100, 1));
      await File('${subDir.path}/b.jpg').writeAsBytes(List<int>.filled(250, 2));

      final service = AppCacheService(
        tempDirProvider: () async => tempDir,
        clearImageDiskCache: () async {},
      );

      expect(await service.sizeBytes(), equals(350));
    });

    test('clear empties temp dir contents while preserving dir and SharedPreferences',
        () async {
      final subDir = Directory('${tempDir.path}/cached_images');
      await subDir.create(recursive: true);
      final fileA = File('${tempDir.path}/temp1.bin');
      final fileB = File('${subDir.path}/img1.jpg');
      await fileA.writeAsBytes(List<int>.filled(512, 3));
      await fileB.writeAsBytes(List<int>.filled(1024, 4));

      var diskCacheCleared = false;
      final service = AppCacheService(
        tempDirProvider: () async => tempDir,
        clearImageDiskCache: () async {
          diskCacheCleared = true;
        },
      );

      await service.clear();

      expect(diskCacheCleared, isTrue);
      expect(await tempDir.exists(), isTrue);
      expect(await tempDir.list().toList(), isEmpty);
      expect(await service.sizeBytes(), equals(0));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('currentUser'), equals('{"id":1}'));
      expect(prefs.getBool('otpRequired'), isFalse);
      expect(prefs.getString('workingStatus'), equals('active'));
      expect(prefs.getBool('tokenStorageInstalled'), isTrue);
      expect(prefs.getString('beepgo_trip_readiness_state_42'), equals('{"ready":true}'));
    });

    test('formatBytes formats zero, KB, and MB cleanly', () {
      expect(AppCacheService.formatBytes(0), equals('0.0 MB'));
      expect(AppCacheService.formatBytes(2048), equals('2.0 KB'));
      expect(AppCacheService.formatBytes((24.3 * 1024 * 1024).round()), equals('24.3 MB'));
    });
  });
}
