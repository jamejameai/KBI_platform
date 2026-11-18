import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'core/services/product_photos.dart';
import 'core/services/receipts.dart';
import 'core/services/shop_photos.dart';
import 'data/store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final store = await BusinessStore.load(PrefsStorage());
  await Receipts.init();
  await ProductPhotos.ensureReady();
  await ShopPhotos.ensureReady();
  runApp(AngkorBusinessApp(store: store));
}
