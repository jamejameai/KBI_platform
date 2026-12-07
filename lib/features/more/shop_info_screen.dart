import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/business_types.dart';
import '../../core/services/shop_photos.dart';
import '../../core/widgets/common.dart';

/// Editable owner profile, shop branding (logo + banner), details, and
/// free-form notes analyzed by Angkor Intelligence.
class ShopInfoScreen extends StatefulWidget {
  const ShopInfoScreen({super.key});

  @override
  State<ShopInfoScreen> createState() => _ShopInfoScreenState();
}

class _ShopInfoScreenState extends State<ShopInfoScreen> {
  final _form = GlobalKey<FormState>();
  late final _businessName = TextEditingController();
  late final _ownerName = TextEditingController();
  late final _businessType = TextEditingController();
  late final _shopPhone = TextEditingController();
  late final _shopAddress = TextEditingController();
  late final _shopHours = TextEditingController();
  late final _ownerNotes = TextEditingController();
  String? _logoFile;
  String? _bannerFile;
  String? _origLogo;
  String? _origBanner;
  final Set<String> _sessionPhotos = {};
  bool _initialized = false;
  bool _saved = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final settings = context.storeRead.settings;
    _businessName.text = settings.businessName;
    _ownerName.text = settings.ownerName;
    _businessType.text = BusinessType.display(
      settings.businessType,
      isKm: settings.isKhmer,
    );
    _shopPhone.text = settings.shopPhone;
    _shopAddress.text = settings.shopAddress;
    _shopHours.text = settings.shopHours;
    _ownerNotes.text = settings.ownerNotes;
    _logoFile = settings.shopLogoFile;
    _bannerFile = settings.shopBannerFile;
    _origLogo = settings.shopLogoFile;
    _origBanner = settings.shopBannerFile;
  }

  @override
  void dispose() {
    for (final c in [
      _businessName,
      _ownerName,
      _businessType,
      _shopPhone,
      _shopAddress,
      _shopHours,
      _ownerNotes,
    ]) {
      c.dispose();
    }
    if (!_saved) {
      for (final file in _sessionPhotos) {
        ShopPhotos.delete(file);
      }
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final s = context.sRead;
    context.storeRead.updateSettings(
      businessName: _businessName.text,
      ownerName: _ownerName.text,
      businessType: BusinessType.toSaved(_businessType.text),
      shopPhone: _shopPhone.text,
      shopAddress: _shopAddress.text,
      shopHours: _shopHours.text,
      ownerNotes: _ownerNotes.text,
      shopLogoFile: _logoFile,
      clearShopLogo: _logoFile == null,
      shopBannerFile: _bannerFile,
      clearShopBanner: _bannerFile == null,
    );
    _saved = true;

    final toClean = <String>{
      ..._sessionPhotos,
      ?_origLogo,
      ?_origBanner,
    };
    for (final file in toClean) {
      if (file != _logoFile && file != _bannerFile) {
        ShopPhotos.delete(file);
      }
    }

    showSnack(context, s.saved);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return LargeTitleScaffold(
      title: s.shopInfoTitle,
      subtitle: s.shopInfoSubtitle,
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                child: ShopBrandMediaPicker(
                  logoFile: _logoFile,
                  bannerFile: _bannerFile,
                  shopName: _businessName.text,
                  onLogoChanged: (v) => setState(() => _logoFile = v),
                  onBannerChanged: (v) => setState(() => _bannerFile = v),
                  onTempFileCreated: _sessionPhotos.add,
                ),
              ),
              const SizedBox(height: 16),
              AppCard(
                child: Column(
                  children: [
                    TextFormField(
                      controller: _businessName,
                      textCapitalization: TextCapitalization.words,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: s.businessName,
                        hintText: s.businessNameHint,
                      ),
                      validator: (v) =>
                          (v ?? '').trim().isEmpty ? s.required : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _ownerName,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: '${s.ownerName} (${s.optional})',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _businessType,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: '${s.businessType} (${s.optional})',
                        hintText: s.businessTypeHint,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _shopPhone,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: '${s.phone} (${s.optional})',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _shopAddress,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: '${s.shopAddress} (${s.optional})',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _shopHours,
                      decoration: InputDecoration(
                        labelText: '${s.shopHours} (${s.optional})',
                        hintText: s.shopHoursHint,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              AppCard(
                child: TextFormField(
                  controller: _ownerNotes,
                  minLines: 4,
                  maxLines: 10,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: s.ownerNotes,
                    hintText: s.ownerNotesHint,
                    alignLabelWithHint: true,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _save,
                child: Text(s.save),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
