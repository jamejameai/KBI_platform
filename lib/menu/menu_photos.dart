import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Menu item photos, stored either as bundled sample assets (`asset:...`) or
/// files in the app's private documents folder. Only the file name / asset key
/// is saved on the item, because the documents folder path can change on update.
class MenuPhotos {
  MenuPhotos._();

  static const String assetPrefix = 'asset:';

  /// Bundled minimalist café & dish studio photos for testing and quick setup.
  static const List<({String file, String km, String en})> samples = [
    (
      file: '${assetPrefix}assets/images/menu_iced_milk_coffee.jpg',
      km: 'កាហ្វេទឹកដោះគោទឹកកក',
      en: 'Iced milk coffee',
    ),
    (
      file: '${assetPrefix}assets/images/menu_black_coffee.jpg',
      km: 'កាហ្វេខ្មៅ',
      en: 'Black coffee',
    ),
    (
      file: '${assetPrefix}assets/images/menu_latte.jpg',
      km: 'ឡាតេ',
      en: 'Latte',
    ),
    (
      file: '${assetPrefix}assets/images/menu_green_milk_tea.jpg',
      km: 'តែបៃតងទឹកដោះគោ',
      en: 'Green milk tea',
    ),
    (
      file: '${assetPrefix}assets/images/menu_lemon_tea.jpg',
      km: 'តែក្រូចឆ្មា',
      en: 'Lemon tea',
    ),
    (
      file: '${assetPrefix}assets/images/menu_num_pang.jpg',
      km: 'នំបុ័ងសាច់',
      en: 'Num pang sandwich',
    ),
    (
      file: '${assetPrefix}assets/images/menu_bai_sach_chrouk.jpg',
      km: 'បាយសាច់ជ្រូក',
      en: 'Bai sach chrouk',
    ),
  ];

  static Directory? _dir;
  static Future<Directory?>? _init;

  @visibleForTesting
  static void setTestDirectory(Directory? dir) {
    _dir = dir;
    _init = Future.value(dir);
  }

  static bool get isReady => _dir != null;

  static bool isAsset(String? name) =>
      name != null && name.startsWith(assetPrefix);

  static String assetPath(String name) => name.substring(assetPrefix.length);

  static bool get _inTest =>
      Platform.environment.containsKey('FLUTTER_TEST') ||
      Platform.resolvedExecutable.contains('flutter_tester') ||
      Platform.script.path.contains('_test.dart');

  /// Prepares the folder. Safe to call many times.
  static Future<Directory?> ensureReady() async {
    if (_dir != null) return _dir;
    if (_init != null) return _init;
    return _init = () async {
      if (_dir != null) return _dir;
      if (_inTest) {
        final temp = Directory.systemTemp.createTempSync('menu_photos_test_');
        return _dir = temp;
      }
      try {
        final docs = await getApplicationDocumentsDirectory();
        final dir = Directory('${docs.path}/menu_photos');
        await dir.create(recursive: true);
        return _dir = dir;
      } catch (e) {
        debugPrint('Menu photo folder unavailable: $e');
        return null;
      }
    }();
  }

  static File? file(String? name) =>
      (name == null || isAsset(name) || _dir == null)
          ? null
          : File('${_dir!.path}/$name');

  static String _mimeFor(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  /// Reads raw bytes + MIME type for uploading a photo (asset or local file).
  static Future<({Uint8List bytes, String mime})?> readBytes(
      String? name) async {
    if (name == null || name.isEmpty) return null;
    final mime = _mimeFor(name);
    if (isAsset(name)) {
      try {
        final data = await rootBundle.load(assetPath(name));
        final bytes = data.buffer
            .asUint8List(data.offsetInBytes, data.lengthInBytes);
        return bytes.isEmpty ? null : (bytes: bytes, mime: mime);
      } catch (_) {
        return null;
      }
    }
    try {
      await ensureReady();
      final f = file(name);
      if (f == null || !f.existsSync()) return null;
      final bytes = f.readAsBytesSync();
      return bytes.isEmpty ? null : (bytes: bytes, mime: mime);
    } catch (_) {
      return null;
    }
  }

  /// Opens the camera or gallery. Returns the saved file name, or null if
  /// cancelled. Throws if the photo could not be saved.
  static Future<String?> pick({required bool camera}) async {
    final dir = await ensureReady();
    final picked = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1200,
      imageQuality: 80,
    );
    if (picked == null) return null;
    if (dir == null) throw StateError('Menu photo folder unavailable');
    final name = 'item_${DateTime.now().microsecondsSinceEpoch}.jpg';
    await File(picked.path).copy('${dir.path}/$name');
    return name;
  }

  static Future<void> delete(String? name) async {
    if (name == null || isAsset(name)) return;
    final f = file(name);
    try {
      if (f != null && await f.exists()) await f.delete();
    } catch (_) {}
  }
}
