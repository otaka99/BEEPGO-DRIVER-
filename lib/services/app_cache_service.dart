import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';

typedef TempDirProvider = Future<Directory> Function();
typedef DiskCacheClearFn = Future<void> Function();

/// Measures and clears temporary files and image caches without touching
/// secure storage, SharedPreferences, application documents, or alarms.
class AppCacheService {
  final TempDirProvider _tempDirProvider;
  final DiskCacheClearFn _clearImageDiskCache;

  AppCacheService({
    TempDirProvider? tempDirProvider,
    DiskCacheClearFn? clearImageDiskCache,
  })  : _tempDirProvider = tempDirProvider ?? getTemporaryDirectory,
        _clearImageDiskCache = clearImageDiskCache ??
            (() => CachedNetworkImageProvider.defaultCacheManager.emptyCache());

  /// Total size in bytes of files inside the temporary directory.
  Future<int> sizeBytes() async {
    int total = 0;
    try {
      final dir = await _tempDirProvider();
      if (!await dir.exists()) return 0;
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          try {
            total += await entity.length();
          } catch (_) {
            // Ignore per-file stat errors.
          }
        }
      }
    } catch (_) {
      // Ignore directory read errors.
    }
    return total;
  }

  /// Clears image disk cache, in-memory image cache, and the contents of the
  /// temporary directory (never deleting the directory itself).
  Future<void> clear() async {
    try {
      await _clearImageDiskCache();
    } catch (_) {
      // Ignore cache manager errors.
    }

    try {
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
    } catch (_) {
      // Ignore if painting binding is not initialized.
    }

    try {
      final dir = await _tempDirProvider();
      if (!await dir.exists()) return;
      final entries = await dir.list(followLinks: false).toList();
      for (final entity in entries) {
        try {
          await entity.delete(recursive: true);
        } catch (_) {
          // Ignore per-file delete errors.
        }
      }
    } catch (_) {
      // Ignore directory listing errors.
    }
  }

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0.0 MB';
    const oneMb = 1024 * 1024;
    if (bytes < oneMb) {
      final kb = bytes / 1024;
      return '${kb.toStringAsFixed(1)} KB';
    }
    final mb = bytes / oneMb;
    return '${mb.toStringAsFixed(1)} MB';
  }
}
