import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app_scope.dart';
import '../../core/services/shop_photos.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';

/// First-run screen: language + shop name (required) + optional brand logo,
/// banner, and expandable shop details. One screen, no account required.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _ownerName = TextEditingController();
  final _businessType = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _hours = TextEditingController();

  String? _logoFile;
  String? _bannerFile;
  bool _showDetails = false;
  bool _completed = false;
  final Set<String> _sessionPhotos = {};

  @override
  void dispose() {
    for (final c in [
      _name,
      _ownerName,
      _businessType,
      _phone,
      _address,
      _hours,
    ]) {
      c.dispose();
    }
    if (!_completed) {
      for (final file in _sessionPhotos) {
        ShopPhotos.delete(file);
      }
    }
    super.dispose();
  }

  void _start() {
    if (!_form.currentState!.validate()) return;
    final store = context.storeRead;
    _completed = true;
    for (final file in _sessionPhotos) {
      if (file != _logoFile && file != _bannerFile) {
        ShopPhotos.delete(file);
      }
    }
    store.completeOnboarding(
      businessName: _name.text,
      languageCode: store.settings.languageCode,
      ownerName: _ownerName.text,
      businessType: _businessType.text,
      shopPhone: _phone.text,
      shopAddress: _address.text,
      shopHours: _hours.text,
      shopLogoFile: _logoFile,
      shopBannerFile: _bannerFile,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final store = context.store;
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AngkorTheme.white,
      body: SafeArea(
        child: ScreenBody(
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              children: [
                const Center(child: AngkorLogo(size: 56)),
                const SizedBox(height: 16),
                Text(
                  s.welcomeTitle,
                  style: tt.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  s.welcomeBody,
                  style: tt.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                Text(s.chooseLanguage, style: tt.titleSmall),
                const SizedBox(height: 6),
                AppSegmented<String>(
                  segments: const {'km': 'ខ្មែរ', 'en': 'English'},
                  selected: store.settings.languageCode,
                  onChanged: (v) => store.updateSettings(languageCode: v),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _start(),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: s.businessName,
                    hintText: s.businessNameHint,
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? s.required : null,
                ),
                const SizedBox(height: 12),
                ShopBrandMediaPicker(
                  logoFile: _logoFile,
                  bannerFile: _bannerFile,
                  shopName: _name.text,
                  onLogoChanged: (v) => setState(() => _logoFile = v),
                  onBannerChanged: (v) => setState(() => _bannerFile = v),
                  onTempFileCreated: _sessionPhotos.add,
                ),
                const SizedBox(height: 10),
                Container(
                  decoration: BoxDecoration(
                    color: AngkorTheme.lightGray,
                    borderRadius:
                        BorderRadius.circular(AngkorTheme.radiusMedium),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      InkWell(
                        key: const ValueKey('onboarding_more_details_toggle'),
                        onTap: () =>
                            setState(() => _showDetails = !_showDetails),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  s.moreShopDetails,
                                  style: tt.titleSmall,
                                ),
                              ),
                              Icon(
                                _showDetails
                                    ? LucideIcons.chevronUp
                                    : LucideIcons.chevronDown,
                                size: 20,
                                color: AngkorTheme.gray,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_showDetails) ...[
                        const Divider(),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                          child: Column(
                            children: [
                              TextFormField(
                                controller: _ownerName,
                                textCapitalization: TextCapitalization.words,
                                decoration: InputDecoration(
                                  fillColor: AngkorTheme.white,
                                  labelText: '${s.ownerName} (${s.optional})',
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: _businessType,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                decoration: InputDecoration(
                                  fillColor: AngkorTheme.white,
                                  labelText:
                                      '${s.businessType} (${s.optional})',
                                  hintText: s.businessTypeHint,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: _phone,
                                keyboardType: TextInputType.phone,
                                decoration: InputDecoration(
                                  fillColor: AngkorTheme.white,
                                  labelText: '${s.phone} (${s.optional})',
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: _address,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                decoration: InputDecoration(
                                  fillColor: AngkorTheme.white,
                                  labelText: '${s.shopAddress} (${s.optional})',
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: _hours,
                                decoration: InputDecoration(
                                  fillColor: AngkorTheme.white,
                                  labelText: '${s.shopHours} (${s.optional})',
                                  hintText: s.shopHoursHint,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                ElevatedButton(onPressed: _start, child: Text(s.start)),
                const SizedBox(height: 8),
                SizedBox(
                  height: 48,
                  child: TextButton(
                    onPressed: () => context.storeRead.loadSampleData(),
                    child: Text(s.trySample),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      LucideIcons.lock,
                      size: 16,
                      color: AngkorTheme.gray,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(s.dataStaysOnPhone, style: tt.bodySmall),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
