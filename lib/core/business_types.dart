import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons_600.dart';

/// The kinds of business KBI supports — the one list the app reads.
///
/// [key] is shared with the web platform (`business_types.key`), so one account
/// has the same type in both. To add a type, add it here and in
/// `kbi/database/seeders/ReferenceDataSeeder.php`; a test keeps the two equal.
class BusinessType {
  const BusinessType(this.key, this.en, this.km, this.icon);

  final String key;
  final String en;
  final String km;
  final IconData icon;

  String label({required bool isKm}) => isKm ? km : en;

  static const all = <BusinessType>[
    BusinessType('restaurant', 'Restaurant & café', 'ភោជនីយដ្ឋាន និងហាងកាហ្វេ',
        LucideIcons600.utensils),
    BusinessType(
        'beverage', 'Beverage shop', 'ហាងភេសជ្ជៈ', LucideIcons600.cupSoda),
    BusinessType('grocery', 'Grocery & mini-mart',
        'ហាងលក់គ្រឿងទេស និងម៉ាតតូច', LucideIcons600.shoppingBasket),
    BusinessType('retail', 'Retail shop', 'ហាងលក់រាយ', LucideIcons600.store),
    BusinessType('clothing', 'Clothing store', 'ហាងសម្លៀកបំពាក់',
        LucideIcons600.shirt),
    BusinessType('electronics', 'Electronics store', 'ហាងគ្រឿងអេឡិចត្រូនិក',
        LucideIcons600.smartphone),
    BusinessType(
        'salon', 'Beauty salon', 'ហាងសម្អាងការ', LucideIcons600.scissors),
    BusinessType('services', 'Service business', 'អាជីវកម្មសេវាកម្ម',
        LucideIcons600.briefcase),
    BusinessType(
        'other', 'Other business', 'អាជីវកម្មផ្សេងៗ', LucideIcons600.ellipsis),
  ];

  static BusinessType? byKey(String? key) =>
      all.where((t) => t.key == key).firstOrNull;

  /// What to show for a saved value: the type's name, or the owner's own words
  /// from before types existed.
  static String display(String saved, {required bool isKm}) =>
      byKey(saved)?.label(isKm: isKm) ?? saved;

  /// What to save for typed text: the type's key when the text names one.
  static String toSaved(String text) {
    final t = text.trim();
    final lower = t.toLowerCase();
    return all
            .where((b) => b.en.toLowerCase() == lower || b.km == t)
            .firstOrNull
            ?.key ??
        t;
  }
}
