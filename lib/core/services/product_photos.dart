import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Product photos for Stock, stored in the app's private documents folder.
/// Only the file NAME is stored on [Product.photoFile], because the documents
/// directory path can change across app updates.
class ProductPhotos {
  ProductPhotos._();

  static Directory? _dir;
  static Future<Directory?>? _init;

  /// Prepares the folder. Safe to call many times.
  static Future<Directory?> ensureReady() => _init ??= () async {
        try {
          final docs = await getApplicationDocumentsDirectory();
          final dir = Directory('${docs.path}/product_photos');
          await dir.create(recursive: true);
          return _dir = dir;
        } catch (e) {
          debugPrint('Product photo folder unavailable: $e');
          return null;
        }
      }();

  @visibleForTesting
  static void setTestDirectory(Directory? dir) {
    _dir = dir;
    _init = Future.value(dir);
  }

  static File? file(String? name) =>
      (name == null || _dir == null) ? null : File('${_dir!.path}/$name');

  @visibleForTesting
  static Future<String?> Function(bool camera)? pickOverride;

  /// Opens the camera or gallery. Returns the saved file name, or null if
  /// cancelled. Throws if the photo could not be saved.
  static Future<String?> pick({required bool camera}) async {
    if (pickOverride != null) return pickOverride!(camera);
    final dir = await ensureReady();
    final picked = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1200,
      imageQuality: 85,
    );
    if (picked == null) return null;
    if (dir == null) throw StateError('Product photo folder unavailable');
    final name = 'prod_${DateTime.now().microsecondsSinceEpoch}.jpg';
    await File(picked.path).copy('${dir.path}/$name');
    return name;
  }

  /// Saves raw image bytes (for example from AI cleanup) into product_photos.
  static Future<String> saveBytes(
    Uint8List bytes, {
    String prefix = 'prod_ai',
    String ext = 'png',
  }) async {
    final dir = await ensureReady();
    if (dir == null) throw StateError('Product photo folder unavailable');
    final name = '${prefix}_${DateTime.now().microsecondsSinceEpoch}.$ext';
    await File('${dir.path}/$name').writeAsBytes(bytes, flush: true);
    return name;
  }

  static Future<void> delete(String? name) async {
    final f = file(name);
    try {
      if (f != null && await f.exists()) await f.delete();
    } catch (_) {}
  }
}
