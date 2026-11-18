import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../menu/menu_models.dart';
import '../../menu/menu_photos.dart';
import '../../menu/menu_store.dart';
import '../../menu/menu_strings.dart';
import 'menu_widgets.dart';

/// Create or edit one menu item, including its options.
class ItemEditorScreen extends StatefulWidget {
  const ItemEditorScreen({super.key, this.item, this.categoryId});
  final MenuItem? item;
  final String? categoryId;

  @override
  State<ItemEditorScreen> createState() => _ItemEditorScreenState();
}

class _ItemEditorScreenState extends State<ItemEditorScreen> {
  final _form = GlobalKey<FormState>();
  late final MenuItem? _orig = widget.item;
  late final _nameKm = TextEditingController(text: _orig?.name.km ?? '');
  late final _nameEn = TextEditingController(text: _orig?.name.en ?? '');
  late final _descKm =
      TextEditingController(text: _orig?.description.km ?? '');
  late final _descEn =
      TextEditingController(text: _orig?.description.en ?? '');
  late final _price = TextEditingController(
      text: _orig == null ? '' : Money.toInput(_orig.priceCents));

  late String _categoryId = _orig?.categoryId ??
      widget.categoryId ??
      (context.menuRead.categories.firstOrNull?.id ?? '');
  late bool _available = _orig?.available ?? true;
  late bool _published = _orig?.published ?? true;
  late String? _photo = _orig?.photoFile;
  late String? _productId = _orig?.productId;
  late List<OptionGroup> _groups = [...?_orig?.groups];

  /// Photos picked in this editor that are not saved yet.
  final _newPhotos = <String>{};
  bool _saved = false;

  @override
  void dispose() {
    for (final c in [_nameKm, _nameEn, _descKm, _descEn, _price]) {
      c.dispose();
    }
    if (!_saved) {
      for (final p in _newPhotos) {
        MenuPhotos.delete(p);
      }
    }
    super.dispose();
  }

  Future<void> _pickPhoto(bool camera) async {
    try {
      final name = await MenuPhotos.pick(camera: camera);
      if (name == null || !mounted) return;
      setState(() {
        _newPhotos.add(name);
        _photo = name;
      });
    } catch (_) {
      if (mounted) showSnack(context, context.msRead.photoFailed);
    }
  }

  Future<void> _pickSamplePhoto() async {
    final km = context.store.settings.isKhmer;
    final ms = context.msRead;
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AngkorTheme.white,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(ms.chooseSamplePhoto,
                style: Theme.of(ctx).textTheme.titleMedium),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: MenuPhotos.samples.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.8,
              ),
              itemBuilder: (ctx, i) {
                final sample = MenuPhotos.samples[i];
                return InkWell(
                  borderRadius:
                      BorderRadius.circular(AngkorTheme.radiusMedium),
                  onTap: () => Navigator.pop(ctx, sample.file),
                  child: Column(children: [
                    ItemPhoto(file: sample.file, size: 84, radius: 14),
                    const SizedBox(height: 6),
                    Text(
                      km ? sample.km : sample.en,
                      style: Theme.of(ctx).textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ]),
                );
              },
            ),
          ],
        ),
      ),
    );
    if (chosen != null && mounted) {
      setState(() => _photo = chosen);
    }
  }

  Future<void> _photoMenu() async {
    final ms = context.msRead;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(ms.camera),
              onTap: () => Navigator.pop(ctx, 'camera')),
          ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(ms.gallery),
              onTap: () => Navigator.pop(ctx, 'gallery')),
          ListTile(
              leading: const Icon(Icons.auto_awesome_outlined),
              title: Text(ms.samplePhotos),
              onTap: () => Navigator.pop(ctx, 'sample')),
          if (_photo != null)
            ListTile(
                leading: const Icon(Icons.delete_outline,
                    color: AngkorTheme.error),
                title: Text(ms.removePhoto,
                    style: const TextStyle(color: AngkorTheme.error)),
                onTap: () => Navigator.pop(ctx, 'remove')),
        ]),
      ),
    );
    switch (choice) {
      case 'camera':
        await _pickPhoto(true);
      case 'gallery':
        await _pickPhoto(false);
      case 'sample':
        await _pickSamplePhoto();
      case 'remove':
        setState(() => _photo = null);
    }
  }

  void _addPreset(OptionGroup Function(MenuStore) make) {
    setState(() => _groups = [..._groups, make(context.menuRead)]);
  }

  Future<void> _editGroup([int? index]) async {
    final store = context.menuRead;
    final g = await showMenuSheet<OptionGroup>(
      context,
      OptionGroupEditor(
        initial: index == null ? null : _groups[index],
        newId: store.newOptionId,
      ),
    );
    if (g == null) return;
    setState(() {
      _groups = [..._groups];
      if (index == null) {
        _groups.add(g);
      } else {
        _groups[index] = g;
      }
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final store = context.menuRead;
    final ms = context.msRead;
    try {
      store.saveItem(
        id: _orig?.id,
        categoryId: _categoryId,
        name: LocalText(km: _nameKm.text, en: _nameEn.text),
        description: LocalText(km: _descKm.text, en: _descEn.text),
        priceCents: Money.parseMinor(_price.text, Currency.usd)!,
        available: _available,
        published: _published,
        photoFile: _photo,
        productId: _productId,
        groups: _groups,
      );
    } on ArgumentError catch (e) {
      showSnack(context, '${e.message}');
      return;
    }
    _saved = true;
    // Clean up photos no longer used by any item.
    final used = store.items.map((i) => i.photoFile).toSet();
    for (final p in {..._newPhotos, ?_orig?.photoFile}) {
      if (!used.contains(p)) await MenuPhotos.delete(p);
    }
    if (!mounted) return;
    showSnack(context, ms.itemSaved);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final store = context.menu;
    final products = context.store.products;
    // A linked product may have been deleted from Stock.
    if (_productId != null && !products.any((p) => p.id == _productId)) {
      _productId = null;
    }
    String? atLeastOne(String? _) =>
        _nameKm.text.trim().isEmpty && _nameEn.text.trim().isEmpty
            ? ms.nameOneLanguage
            : null;

    // White page: grey input fields need a white background to be visible.
    return Scaffold(
      backgroundColor: AngkorTheme.white,
      appBar: AppBar(
        backgroundColor: AngkorTheme.white,
        title: Text(_orig == null ? ms.newItem : ms.editItem),
        actions: [
          TextButton(onPressed: _save, child: Text(s.save)),
          const SizedBox(width: 8),
        ],
      ),
      body: ScreenBody(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Center(
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: _photoMenu,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 4),
                    child: Column(children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          ItemPhoto(file: _photo, size: 136, radius: 22),
                          Positioned(
                            right: -4,
                            bottom: -4,
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: AngkorTheme.white,
                                shape: BoxShape.circle,
                                border: Border.all(color: AngkorTheme.border),
                              ),
                              child: const Icon(
                                Icons.photo_camera_outlined,
                                size: 18,
                                color: AngkorTheme.dark,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(_photo == null ? ms.addPhoto : ms.changePhoto,
                          style: tt.titleSmall),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nameKm,
                decoration: InputDecoration(labelText: ms.nameKm),
                validator: atLeastOne,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameEn,
                decoration: InputDecoration(labelText: ms.nameEn),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              AmountField(controller: _price, label: ms.price),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _categoryId,
                decoration: InputDecoration(labelText: ms.category),
                items: [
                  for (final c in store.categories)
                    DropdownMenuItem(value: c.id, child: Text(ms.name(c.name))),
                ],
                onChanged: (v) => setState(() => _categoryId = v!),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descKm,
                decoration: InputDecoration(
                    labelText: ms.descKm, helperText: s.optional),
                maxLines: 2,
                maxLength: 200,
              ),
              TextFormField(
                controller: _descEn,
                decoration: InputDecoration(
                    labelText: ms.descEn, helperText: s.optional),
                maxLines: 2,
                maxLength: 200,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(ms.available),
                subtitle: Text(ms.availableHelp),
                value: _available,
                onChanged: (v) => setState(() => _available = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(ms.published),
                subtitle: Text(ms.publishedHelp),
                value: _published,
                onChanged: (v) => setState(() => _published = v),
              ),
              if (products.isNotEmpty) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  initialValue: _productId,
                  isExpanded: true,
                  decoration: InputDecoration(
                      labelText: ms.linkStock,
                      helperText: ms.linkStockHelp,
                      helperMaxLines: 3),
                  items: [
                    DropdownMenuItem(value: null, child: Text(ms.notLinked)),
                    for (final p in products)
                      DropdownMenuItem(
                          value: p.id,
                          child: Text('${p.name} (${p.stock} ${p.unit})',
                              overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (v) => setState(() => _productId = v),
                ),
              ],
              SectionTitle(ms.options),
              Text(ms.optionsHelp, style: tt.bodySmall),
              const SizedBox(height: 8),
              for (var i = 0; i < _groups.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    color: AngkorTheme.lightGray,
                    padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
                    onTap: () => _editGroup(i),
                    child: Row(children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(ms.name(_groups[i].name),
                                style: tt.titleMedium),
                            Text(
                              '${_groups[i].isRequired ? ms.requiredTag : ms.optionalTag} · '
                              '${ms.pickUpTo(_groups[i].maxSelect)}',
                              style: tt.bodySmall,
                            ),
                            Text(
                              _groups[i]
                                  .choices
                                  .map((c) => c.priceDeltaCents > 0
                                      ? '${ms.name(c.name)} +${Money.usdShort(c.priceDeltaCents)}'
                                      : ms.name(c.name))
                                  .join(', '),
                              style: tt.bodySmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: ms.removeOption,
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() =>
                            _groups = [..._groups]..removeAt(i)),
                      ),
                    ]),
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: PopupMenuButton<String>(
                  onSelected: (v) => switch (v) {
                    'size' => _addPreset((m) => m.sizeGroup()),
                    'sugar' => _addPreset((m) => m.sugarGroup()),
                    'ice' => _addPreset((m) => m.iceGroup()),
                    'extras' => _addPreset((m) => m.extrasGroup()),
                    _ => _editGroup(),
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'size', child: Text(ms.presetSize)),
                    PopupMenuItem(value: 'sugar', child: Text(ms.presetSugar)),
                    PopupMenuItem(value: 'ice', child: Text(ms.presetIce)),
                    PopupMenuItem(
                        value: 'extras', child: Text(ms.presetExtras)),
                    PopupMenuItem(
                        value: 'custom', child: Text(ms.customOption)),
                  ],
                  child: IgnorePointer(
                    child: OutlinedButton.icon(
                      onPressed: () {},
                      icon: const Icon(Icons.add),
                      label: Text(ms.addOption),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet for one option group (e.g. "Size") and its choices.
class OptionGroupEditor extends StatefulWidget {
  const OptionGroupEditor({super.key, this.initial, required this.newId});
  final OptionGroup? initial;
  final String Function(String prefix) newId;

  @override
  State<OptionGroupEditor> createState() => _OptionGroupEditorState();
}

class _ChoiceDraft {
  _ChoiceDraft(this.id, OptionChoice? c)
      : km = TextEditingController(text: c?.name.km ?? ''),
        en = TextEditingController(text: c?.name.en ?? ''),
        price = TextEditingController(
            text: (c == null || c.priceDeltaCents == 0)
                ? ''
                : Money.toInput(c.priceDeltaCents)),
        available = c?.available ?? true,
        isDefault = c?.isDefault ?? false;

  final String id;
  final TextEditingController km, en, price;
  bool available;
  bool isDefault;

  void dispose() {
    km.dispose();
    en.dispose();
    price.dispose();
  }
}

class _OptionGroupEditorState extends State<OptionGroupEditor> {
  final _form = GlobalKey<FormState>();
  late final _nameKm =
      TextEditingController(text: widget.initial?.name.km ?? '');
  late final _nameEn =
      TextEditingController(text: widget.initial?.name.en ?? '');
  late bool _required = widget.initial?.isRequired ?? false;
  late int _max = widget.initial?.maxSelect ?? 1;
  late final List<_ChoiceDraft> _choices = widget.initial == null
      ? [_ChoiceDraft(widget.newId('oc'), null)]
      : [for (final c in widget.initial!.choices) _ChoiceDraft(c.id, c)];

  @override
  void dispose() {
    _nameKm.dispose();
    _nameEn.dispose();
    for (final c in _choices) {
      c.dispose();
    }
    super.dispose();
  }

  void _setDefault(_ChoiceDraft c, bool v) {
    setState(() {
      if (v && _max == 1) {
        for (final o in _choices) {
          o.isDefault = false;
        }
      }
      c.isDefault = v;
    });
  }

  void _save() {
    final ms = context.msRead;
    if (!_form.currentState!.validate()) return;
    if (_choices.isEmpty) {
      showSnack(context, ms.atLeastOneChoice);
      return;
    }
    final max = _max.clamp(1, _choices.length);
    if (_choices.where((c) => c.isDefault).length > max) {
      showSnack(context, ms.tooManyDefaults);
      return;
    }
    final group = OptionGroup(
      id: widget.initial?.id ?? widget.newId('og'),
      name: LocalText(km: _nameKm.text, en: _nameEn.text).trimmed(),
      minSelect: _required ? 1 : 0,
      maxSelect: max,
      choices: [
        for (final c in _choices)
          OptionChoice(
            id: c.id,
            name: LocalText(km: c.km.text, en: c.en.text).trimmed(),
            priceDeltaCents: c.price.text.trim().isEmpty
                ? 0
                : Money.parseMinor(c.price.text, Currency.usd)!,
            available: c.available,
            isDefault: c.isDefault,
          ),
      ],
    );
    try {
      MenuStore.validateGroups([group]);
    } on ArgumentError catch (e) {
      showSnack(context, '${e.message}');
      return;
    }
    Navigator.pop(context, group);
  }

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    String? nameRule(TextEditingController a, TextEditingController b) =>
        a.text.trim().isEmpty && b.text.trim().isEmpty
            ? ms.nameOneLanguage
            : null;

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _form,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Row(children: [
              Expanded(child: Text(ms.options, style: tt.headlineSmall)),
              TextButton(onPressed: _save, child: Text(s.save)),
            ]),
            const SizedBox(height: 8),
            TextFormField(
              controller: _nameKm,
              decoration: InputDecoration(labelText: '${ms.optionName} (ខ្មែរ)'),
              validator: (_) => nameRule(_nameKm, _nameEn),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nameEn,
              decoration:
                  InputDecoration(labelText: '${ms.optionName} (English)'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(ms.requiredChoice),
              value: _required,
              onChanged: (v) => setState(() => _required = v),
            ),
            Row(children: [
              Expanded(child: Text(ms.maxChoices, style: tt.bodyLarge)),
              IconButton(
                tooltip: '−',
                onPressed: _max > 1 ? () => setState(() => _max--) : null,
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text('$_max', style: tt.titleLarge),
              IconButton(
                tooltip: '+',
                onPressed: _max < _choices.length
                    ? () => setState(() => _max++)
                    : null,
                icon: const Icon(Icons.add_circle_outline),
              ),
            ]),
            SectionTitle(ms.choices),
            for (final c in _choices)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  borderColor: AngkorTheme.border,
                  padding: const EdgeInsets.fromLTRB(12, 12, 4, 4),
                  child: Column(children: [
                    Row(children: [
                      Expanded(
                        child: TextFormField(
                          controller: c.km,
                          decoration: InputDecoration(labelText: ms.nameKm),
                          validator: (_) => nameRule(c.km, c.en),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: c.en,
                          decoration: InputDecoration(labelText: ms.nameEn),
                        ),
                      ),
                      IconButton(
                        tooltip: s.delete,
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          setState(() {
                            _choices.remove(c);
                            if (_max > _choices.length && _choices.isNotEmpty) {
                              _max = _choices.length;
                            }
                          });
                          WidgetsBinding.instance
                              .addPostFrameCallback((_) => c.dispose());
                        },
                      ),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      SizedBox(
                        width: 120,
                        child: TextFormField(
                          controller: c.price,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9០-៩.,]')),
                          ],
                          decoration: InputDecoration(
                              labelText: ms.extraPrice, prefixText: '\$ '),
                          validator: (v) {
                            if ((v ?? '').trim().isEmpty) return null;
                            return Money.parseMinor(v!, Currency.usd) == null
                                ? s.invalidAmount
                                : null;
                          },
                        ),
                      ),
                      const Spacer(),
                      Text(ms.defaultChoice, style: tt.bodySmall),
                      Checkbox(
                          value: c.isDefault,
                          onChanged: (v) => _setDefault(c, v ?? false)),
                      Text(ms.available, style: tt.bodySmall),
                      Switch(
                          value: c.available,
                          onChanged: (v) => setState(() => c.available = v)),
                    ]),
                  ]),
                ),
              ),
            OutlinedButton.icon(
              onPressed: () => setState(
                  () => _choices.add(_ChoiceDraft(widget.newId('oc'), null))),
              icon: const Icon(Icons.add),
              label: Text(ms.addChoice),
            ),
          ],
        ),
      ),
    );
  }
}
