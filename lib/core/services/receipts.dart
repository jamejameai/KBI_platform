import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Stores receipt photos inside the app's private documents folder.
/// Only the file NAME is saved in records, because the folder path can
/// change when the app is updated.
class Receipts {
  Receipts._();

  static Directory? _dir;

  static Future<void> init() async {
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/receipts');
      await dir.create(recursive: true);
      _dir = dir;
    } catch (e) {
      debugPrint('Receipts folder unavailable: $e');
    }
  }

  static File? file(String? name) =>
      (name == null || _dir == null) ? null : File('${_dir!.path}/$name');

  /// Opens the camera or gallery. Returns the saved file name, or null if
  /// the owner cancelled. Throws if the photo could not be saved.
  static Future<String?> pick({required bool camera}) async {
    final picked = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 80,
    );
    if (picked == null) return null;
    if (_dir == null) throw StateError('Receipts folder unavailable');
    final name = 'receipt_${DateTime.now().microsecondsSinceEpoch}.jpg';
    await File(picked.path).copy('${_dir!.path}/$name');
    return name;
  }

  static Future<void> delete(String? name) async {
    final f = file(name);
    try {
      if (f != null && await f.exists()) await f.delete();
    } catch (_) {}
  }
}
