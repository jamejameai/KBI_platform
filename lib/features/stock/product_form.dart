import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../core/services/ai_image_service.dart';
import '../../core/services/product_photos.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../more/plans_screen.dart';

/// Add or edit a product in Stock, with optional product photo upload and
/// plan-gated AI studio white-background cleanup.
class ProductForm extends StatefulWidget {
  const ProductForm({super.key, this.product});
  final Product? product;

  @override
  State<ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<ProductForm> {
  final _form = GlobalKey<FormState>();
  late final Product? p = widget.product;
  late final _name = TextEditingController(text: p?.name ?? '');
  late final _unit = TextEditingController(text: p?.unit ?? '');
  late final _price = TextEditingController(
      text: p == null ? '' : Money.toInput(p!.priceCents));
  late final _cost =
      TextEditingController(text: p == null ? '' : Money.toInput(p!.costCents));
  late final _stock =
      TextEditingController(text: p == null ? '' : '${p!.stock}');
  late final _low =
      TextEditingController(text: p == null ? '5' : '${p!.lowStockAt}');
  late String? _supplierId = p?.supplierId;

  late String? _photo = p?.photoFile;
  String? _rawPhoto;
  String? _aiPhoto;
  bool _isAiCleaned = false;
  bool _picking = false;
  bool _cleaning = false;
  bool _saved = false;
  final Set<String> _sessionPhotos = {};

  @override
  void dispose() {
    for (final c in [_name, _unit, _price, _cost, _stock, _low]) {
      c.dispose();
    }
    if (!_saved) {
      for (final file in _sessionPhotos) {
        ProductPhotos.delete(file);
      }
    }
    super.dispose();
  }

  Future<void> _pickPhoto(bool camera) async {
    if (_picking || _cleaning) return;
    final s = context.sRead;
    final hasAiPlan = context.storeRead.settings.plan.hasAiImageStudio;
    setState(() => _picking = true);
    try {
      final name = await ProductPhotos.pick(camera: camera);
      if (name == null) return;
      if (!mounted) {
        await ProductPhotos.delete(name);
        return;
      }
      setState(() {
        _sessionPhotos.add(name);
        _rawPhoto = name;
        _aiPhoto = null;
        _photo = name;
        _isAiCleaned = false;
      });
      if (hasAiPlan) {
        await _runAiCleanup();
      }
    } catch (_) {
      if (mounted) showSnack(context, s.photoFailed);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _runAiCleanup() async {
    if (_cleaning) return;
    final sourceName = _rawPhoto ?? _photo;
    if (sourceName == null) return;
    final s = context.sRead;
    final hasAiPlan = context.storeRead.settings.plan.hasAiImageStudio;
    if (!hasAiPlan) {
      await _showPlanGate();
      return;
    }

    setState(() => _cleaning = true);
    try {
      await ProductPhotos.ensureReady();
      final file = ProductPhotos.file(sourceName);
      if (file == null || !await file.exists()) {
        throw StateError('Source photo missing');
      }
      final inputBytes = await file.readAsBytes();
      final result = await AiImageService.cleanProductPhoto(inputBytes);
      final cleanedName = await ProductPhotos.saveBytes(result.pngBytes);
      if (!mounted) {
        await ProductPhotos.delete(cleanedName);
        return;
      }
      setState(() {
        _sessionPhotos.add(cleanedName);
        _rawPhoto ??= sourceName;
        _aiPhoto = cleanedName;
        _photo = cleanedName;
        _isAiCleaned = true;
      });
    } catch (_) {
      if (mounted) showSnack(context, s.aiCleanFailed);
    } finally {
      if (mounted) setState(() => _cleaning = false);
    }
  }

  void _revertToOriginal() {
    if (_rawPhoto == null) return;
    setState(() {
      _photo = _rawPhoto;
      _isAiCleaned = false;
    });
  }

  void _removePhoto() {
    setState(() {
      _photo = null;
      _rawPhoto = null;
      _aiPhoto = null;
      _isAiCleaned = false;
    });
  }

  Future<void> _showPhotoSourceSheet() async {
    final s = context.sRead;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(s.takeProductPhoto),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(s.chooseFromGallery),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            if (_photo != null)
              ListTile(
                leading:
                    const Icon(Icons.delete_outline, color: AngkorTheme.error),
                title: Text(s.removePhoto,
                    style: const TextStyle(color: AngkorTheme.error)),
                onTap: () => Navigator.pop(ctx, 'remove'),
              ),
          ],
        ),
      ),
    );
    switch (choice) {
      case 'camera':
        await _pickPhoto(true);
      case 'gallery':
        await _pickPhoto(false);
      case 'remove':
        _removePhoto();
    }
  }

  Future<void> _showPlanGate() async {
    final s = context.sRead;
    final tt = Theme.of(context).textTheme;
    final goToPlans = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AngkorTheme.lightGray,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.auto_awesome_outlined,
                        color: AngkorTheme.dark),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(s.aiPlanGateTitle, style: tt.headlineSmall),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(s.aiPlanGateBody, style: tt.bodyMedium),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(s.viewPlans),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(s.cancel),
              ),
            ],
          ),
        ),
      ),
    );
    if (goToPlans == true && mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const PlansScreen()),
      );
    }
  }

  void _save() {
    if (_cleaning || _picking) return;
    if (!_form.currentState!.validate()) return;
    final store = context.storeRead;
    // An unknown supplier id (deleted) is dropped.
    final supplierId =
        store.supplierById(_supplierId) == null ? null : _supplierId;
    final savedProduct = store.saveProduct(
      id: p?.id,
      name: _name.text,
      unit: _unit.text,
      stock: CountField.parse(_stock.text)!,
      lowStockAt: CountField.parse(_low.text)!,
      priceCents: Money.parseMinor(_price.text, Currency.usd)!,
      costCents: _cost.text.trim().isEmpty
          ? 0
          : Money.parseMinor(_cost.text, Currency.usd)!,
      supplierId: supplierId,
      photoFile: _photo,
      clearPhoto: _photo == null,
    );
    _saved = true;

    // Delete replaced / unused photos created or replaced during editing.
    final toCheck = <String>{
      ..._sessionPhotos,
      if (p?.photoFile != null) p!.photoFile!,
    };
    for (final file in toCheck) {
      if (file != _photo) ProductPhotos.delete(file);
    }

    final messenger = ScaffoldMessenger.of(context);
    final savedText = context.sRead.saved;
    Navigator.pop(context, savedProduct);
    messenger.showSnackBar(SnackBar(content: Text(savedText)));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final store = context.store;
    final suppliers = store.suppliers;
    final hasAiPlan = store.settings.plan.hasAiImageStudio;
    final validSupplier =
        suppliers.any((x) => x.id == _supplierId) ? _supplierId : null;

    // White page: grey input fields need a white background to be visible.
    return Scaffold(
      backgroundColor: AngkorTheme.white,
      appBar: AppBar(
        backgroundColor: AngkorTheme.white,
        title: Text(p == null ? s.addProduct : s.editProduct),
        actions: [
          TextButton(onPressed: _save, child: Text(s.save)),
          const SizedBox(width: 8),
        ],
      ),
      body: ScreenBody(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _ProductPhotoStudioCard(
                photoFile: _photo,
                hasRawPhoto: _rawPhoto != null,
                hasAiPhoto: _aiPhoto != null,
                isAiCleaned: _isAiCleaned,
                hasAiPlan: hasAiPlan,
                picking: _picking,
                cleaning: _cleaning,
                onPickCamera: () => _pickPhoto(true),
                onPickGallery: () => _pickPhoto(false),
                onChangePhoto: _showPhotoSourceSheet,
                onRemovePhoto: _removePhoto,
                onCleanWithAi: _runAiCleanup,
                onRevertOriginal: _revertToOriginal,
                onApplyExistingAi: _aiPhoto == null
                    ? null
                    : () => setState(() {
                          _photo = _aiPhoto;
                          _isAiCleaned = true;
                        }),
                onTapLockedAi: _showPlanGate,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                autofocus: p == null,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: s.productName),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? s.required : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _unit,
                decoration:
                    InputDecoration(labelText: s.unit, hintText: s.unitHint),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? s.required : null,
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: AmountField(controller: _price, label: s.salePrice),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AmountField(
                        controller: _cost,
                        label: s.costPrice,
                        allowEmpty: true),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                      child: CountField(controller: _stock, label: s.inStock)),
                  const SizedBox(width: 12),
                  Expanded(
                      child: CountField(controller: _low, label: s.lowStockAt)),
                ],
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: validSupplier,
                decoration: InputDecoration(labelText: s.supplier),
                items: [
                  DropdownMenuItem(value: null, child: Text(s.none)),
                  for (final x in suppliers)
                    DropdownMenuItem(value: x.id, child: Text(x.name)),
                ],
                onChanged: (v) => setState(() => _supplierId = v),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: (_cleaning || _picking) ? null : _save,
                  child: Text(s.save),
                ),
              ),
              if (_cleaning) ...[
                const SizedBox(height: 8),
                Text(
                  s.aiCleaning,
                  style: tt.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductPhotoStudioCard extends StatelessWidget {
  const _ProductPhotoStudioCard({
    required this.photoFile,
    required this.hasRawPhoto,
    required this.hasAiPhoto,
    required this.isAiCleaned,
    required this.hasAiPlan,
    required this.picking,
    required this.cleaning,
    required this.onPickCamera,
    required this.onPickGallery,
    required this.onChangePhoto,
    required this.onRemovePhoto,
    required this.onCleanWithAi,
    required this.onRevertOriginal,
    required this.onApplyExistingAi,
    required this.onTapLockedAi,
  });

  final String? photoFile;
  final bool hasRawPhoto;
  final bool hasAiPhoto;
  final bool isAiCleaned;
  final bool hasAiPlan;
  final bool picking;
  final bool cleaning;
  final VoidCallback onPickCamera;
  final VoidCallback onPickGallery;
  final VoidCallback onChangePhoto;
  final VoidCallback onRemovePhoto;
  final VoidCallback onCleanWithAi;
  final VoidCallback onRevertOriginal;
  final VoidCallback? onApplyExistingAi;
  final VoidCallback onTapLockedAi;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AngkorTheme.lightGray,
        borderRadius: BorderRadius.circular(AngkorTheme.radiusLarge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (photoFile == null) ...[
            Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(AngkorTheme.radiusMedium),
                  onTap: picking ? null : onChangePhoto,
                  child: Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: AngkorTheme.white,
                      borderRadius:
                          BorderRadius.circular(AngkorTheme.radiusMedium),
                      border: Border.all(color: AngkorTheme.border),
                    ),
                    child: picking
                        ? const Center(
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : const Icon(
                            Icons.add_photo_alternate_outlined,
                            size: 30,
                            color: AngkorTheme.gray,
                          ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.productPhoto, style: tt.titleMedium),
                      const SizedBox(height: 2),
                      Text(s.productPhotoHint, style: tt.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AngkorTheme.white,
                      minimumSize: const Size(0, 44),
                    ),
                    onPressed: picking ? null : onPickCamera,
                    icon: const Icon(Icons.photo_camera_outlined, size: 19),
                    label: Text(s.takeProductPhoto),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AngkorTheme.white,
                      minimumSize: const Size(0, 44),
                    ),
                    onPressed: picking ? null : onPickGallery,
                    icon: const Icon(Icons.photo_library_outlined, size: 19),
                    label: Text(s.chooseFromGallery),
                  ),
                ),
              ],
            ),
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    GestureDetector(
                      onTap: (picking || cleaning) ? null : onChangePhoto,
                      child: ProductPhoto(file: photoFile, size: 96),
                    ),
                    if (cleaning)
                      Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          color: AngkorTheme.white.withValues(alpha: 0.85),
                          borderRadius:
                              BorderRadius.circular(AngkorTheme.radiusMedium),
                        ),
                        child: const Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.2),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.productPhoto, style: tt.titleMedium),
                      if (isAiCleaned) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.auto_awesome,
                                size: 14, color: AngkorTheme.success),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                s.aiCleanedBadge,
                                style: tt.bodySmall?.copyWith(
                                  color: AngkorTheme.success,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              backgroundColor: AngkorTheme.white,
                            ),
                            onPressed:
                                (picking || cleaning) ? null : onChangePhoto,
                            child: Text(s.changePhoto),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              foregroundColor: AngkorTheme.error,
                            ),
                            onPressed:
                                (picking || cleaning) ? null : onRemovePhoto,
                            child: Text(s.delete),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          // AI Photo Assistant stand-by / action bar (plan-gated).
          InkWell(
            borderRadius: BorderRadius.circular(AngkorTheme.radiusMedium),
            onTap: cleaning
                ? null
                : !hasAiPlan
                    ? onTapLockedAi
                    : (photoFile != null && !isAiCleaned)
                        ? (hasAiPhoto ? onApplyExistingAi : onCleanWithAi)
                        : null,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AngkorTheme.white,
                borderRadius: BorderRadius.circular(AngkorTheme.radiusMedium),
                border: Border.all(color: AngkorTheme.border, width: 0.7),
              ),
              child: Row(
                children: [
                  Icon(
                    hasAiPlan ? Icons.auto_awesome : Icons.lock_outline,
                    size: 18,
                    color: hasAiPlan
                        ? AngkorTheme.success
                        : AngkorTheme.textSecondary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.aiStudioTitle,
                          style: tt.titleSmall,
                        ),
                        Text(
                          cleaning
                              ? s.aiCleaning
                              : hasAiPlan
                                  ? s.aiStandbyReady
                                  : s.aiPlanLockedHint,
                          style: tt.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (!hasAiPlan)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: AngkorTheme.dark,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        s.aiPlanRequiredBadge,
                        style: tt.labelSmall?.copyWith(
                          color: AngkorTheme.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  else if (photoFile != null && !cleaning)
                    isAiCleaned && hasRawPhoto
                        ? TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 34),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            onPressed: onRevertOriginal,
                            child: Text(s.aiRevertOriginal),
                          )
                        : !isAiCleaned
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: AngkorTheme.dark,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  s.aiCleanNow,
                                  style: tt.labelSmall?.copyWith(
                                    color: AngkorTheme.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
