import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Shop brand logo and banner photos stored in the app's private documents
/// directory. Only the file NAME is persisted on [BusinessSettings].
class ShopPhotos {
  ShopPhotos._();

  static Directory? _dir;
  static Future<Directory?>? _init;

  /// Prepares the folder. Safe to call multiple times.
  static Future<Directory?> ensureReady() => _init ??= () async {
        try {
          final docs = await getApplicationDocumentsDirectory();
          final dir = Directory('${docs.path}/shop_photos');
          await dir.create(recursive: true);
          return _dir = dir;
        } catch (e) {
          debugPrint('Shop photo folder unavailable: $e');
          return null;
        }
      }();

  @visibleForTesting
  static void setTestDirectory(Directory? dir) {
    _dir = dir;
    _init = Future.value(dir);
  }

  @visibleForTesting
  static Future<String?> Function(bool camera, String prefix)? pickOverride;

  static File? file(String? name) =>
      (name == null || _dir == null) ? null : File('${_dir!.path}/$name');

  /// Opens camera or gallery and copies the chosen image into `shop_photos/`.
  static Future<String?> pick({
    required bool camera,
    String prefix = 'shop',
    int maxWidth = 1400,
  }) async {
    if (pickOverride != null) return pickOverride!(camera, prefix);
    final dir = await ensureReady();
    final picked = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: maxWidth.toDouble(),
      imageQuality: 85,
    );
    if (picked == null) return null;
    if (dir == null) throw StateError('Shop photo folder unavailable');
    final name = '${prefix}_${DateTime.now().microsecondsSinceEpoch}.jpg';
    await File(picked.path).copy('${dir.path}/$name');
    return name;
  }

  /// Saves downloaded image bytes; returns the file name, or null on failure.
  static Future<String?> saveBytes(List<int> bytes, {String prefix = 'shop'}) async {
    try {
      final dir = await ensureReady();
      if (dir == null) return null;
      final name = '${prefix}_${DateTime.now().microsecondsSinceEpoch}.jpg';
      await File('${dir.path}/$name').writeAsBytes(bytes, flush: true);
      return name;
    } catch (e) {
      debugPrint('Shop photo save: $e');
      return null;
    }
  }

  static Future<void> delete(String? name) async {
    final f = file(name);
    try {
      if (f != null && await f.exists()) await f.delete();
    } catch (_) {}
  }
}
