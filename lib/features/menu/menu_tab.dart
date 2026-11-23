import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app_scope.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../menu/menu_models.dart';
import '../../menu/menu_photos.dart';
import '../../menu/menu_strings.dart';
import 'item_editor_screen.dart';
import 'menu_widgets.dart';

/// Menu builder: categories and their items.
class MenuTab extends StatelessWidget {
  const MenuTab({super.key});

  static void addItem(BuildContext context, {String? categoryId}) {
    if (context.menuRead.categories.isEmpty) {
      showSnack(context, context.msRead.needCategoryFirst);
      return;
    }
    pushMenuPage(context, ItemEditorScreen(categoryId: categoryId),
        fullscreenDialog: true);
  }

  static Future<void> editCategory(BuildContext context,
      [MenuCategory? existing]) async {
    final name = await showDialog<LocalText>(
      context: context,
      builder: (_) => _CategoryDialog(initial: existing?.name, ms: context.msRead),
    );
    if (name == null || !context.mounted) return;
    context.menuRead.saveCategory(id: existing?.id, name: name);
  }

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    final store = context.menu;
    final cats = store.categories;

    if (cats.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EmptyState(
            icon: LucideIcons.utensils,
            title: ms.emptyMenuTitle,
            body: ms.emptyMenuBody,
            actionLabel: ms.addCategory,
            onAction: () => editCategory(context),
          ),
          Center(
            child: TextButton(
              onPressed: store.loadSampleMenu,
              child: Text(ms.loadSample),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < cats.length; i++)
          _CategorySection(
              category: cats[i], isFirst: i == 0, isLast: i == cats.length - 1),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () => editCategory(context),
          icon: const Icon(LucideIcons.plus, size: 20),
          label: Text(ms.addCategory),
        ),
      ],
    );
  }
}

enum _CatAction { rename, toggle, up, down, delete }

enum _ItemAction { duplicate, up, down, delete }

class _CategorySection extends StatelessWidget {
  const _CategorySection(
      {required this.category, required this.isFirst, required this.isLast});
  final MenuCategory category;
  final bool isFirst;
  final bool isLast;

  Future<void> _onAction(BuildContext context, _CatAction a) async {
    final store = context.menuRead;
    final ms = context.msRead;
    final s = context.sRead;
    switch (a) {
      case _CatAction.rename:
        await MenuTab.editCategory(context, category);
      case _CatAction.toggle:
        store.setCategoryVisible(category.id, !category.visible);
      case _CatAction.up:
        store.moveCategory(category.id, -1);
      case _CatAction.down:
        store.moveCategory(category.id, 1);
      case _CatAction.delete:
        if (store.itemsIn(category.id).isNotEmpty) {
          showSnack(context, ms.categoryNotEmpty);
          return;
        }
        final ok = await confirmAction(context,
            title: s.confirmDelete,
            body: ms.name(category.name),
            confirmLabel: s.delete);
        if (ok) store.deleteCategory(category.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final items = context.menu.itemsIn(category.id);

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(ms.name(category.name),
                      style: tt.headlineSmall?.copyWith(
                          color: category.visible
                              ? AngkorTheme.dark
                              : AngkorTheme.textSecondary)),
                ),
              ),
              if (!category.visible) ...[
                Tag(ms.hidden),
                const SizedBox(width: 4),
              ],
              IconButton(
                tooltip: ms.addItem,
                icon: const Icon(LucideIcons.plus, size: 20),
                onPressed: () =>
                    MenuTab.addItem(context, categoryId: category.id),
              ),
              PopupMenuButton<_CatAction>(
                icon: const Icon(LucideIcons.ellipsis, size: 20),
                onSelected: (a) => _onAction(context, a),
                itemBuilder: (_) => [
                  PopupMenuItem(value: _CatAction.rename, child: Text(ms.rename)),
                  PopupMenuItem(
                      value: _CatAction.toggle,
                      child: Text(
                          category.visible ? ms.hideFromMenu : ms.showOnMenu)),
                  if (!isFirst)
                    PopupMenuItem(value: _CatAction.up, child: Text(ms.moveUp)),
                  if (!isLast)
                    PopupMenuItem(
                        value: _CatAction.down, child: Text(ms.moveDown)),
                  PopupMenuItem(value: _CatAction.delete, child: Text(s.delete)),
                ],
              ),
            ],
          ),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(ms.noItemsInCategory, style: tt.bodyMedium),
            )
          else
            GroupSection(
              dividerIndent: 96,
              children: [
                for (var i = 0; i < items.length; i++)
                  _ItemRow(
                      item: items[i],
                      isFirst: i == 0,
                      isLast: i == items.length - 1),
              ],
            ),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow(
      {required this.item, required this.isFirst, required this.isLast});
  final MenuItem item;
  final bool isFirst;
  final bool isLast;

  Future<void> _onAction(BuildContext context, _ItemAction a) async {
    final store = context.menuRead;
    final ms = context.msRead;
    final s = context.sRead;
    switch (a) {
      case _ItemAction.duplicate:
        store.duplicateItem(item.id);
        showSnack(context, ms.duplicated);
      case _ItemAction.up:
        store.moveItem(item.id, -1);
      case _ItemAction.down:
        store.moveItem(item.id, 1);
      case _ItemAction.delete:
        final ok = await confirmAction(context,
            title: s.confirmDelete,
            body: ms.name(item.name),
            confirmLabel: s.delete);
        if (!ok) return;
        final removed = store.deleteItem(item.id);
        // Keep the photo only if a duplicate still uses it.
        if (removed?.photoFile != null &&
            !store.items.any((i) => i.photoFile == removed!.photoFile)) {
          await MenuPhotos.delete(removed!.photoFile);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final dim = !item.published || !item.available;
    final options = item.groups.map((g) => ms.name(g.name)).join(' · ');

    return InkWell(
      onTap: () => pushMenuPage(context, ItemEditorScreen(item: item),
          fullscreenDialog: true),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
        child: Row(
          children: [
            Opacity(
                opacity: dim ? 0.5 : 1,
                child: ItemPhoto(file: item.photoFile, size: 68)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ms.name(item.name),
                      style: tt.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: dim
                              ? AngkorTheme.textSecondary
                              : AngkorTheme.dark),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(dualPrice(context, item.priceCents),
                      style: tt.bodyMedium?.copyWith(
                          color: dim
                              ? AngkorTheme.textSecondary
                              : AngkorTheme.dark)),
                  if (options.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(options,
                        style: tt.bodySmall
                            ?.copyWith(color: AngkorTheme.textSecondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ],
                  if (!item.published || !item.available)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(spacing: 4, children: [
                        if (!item.published)
                          Tag(ms.draft, textColor: AngkorTheme.textSecondary),
                        if (!item.available)
                          Tag(ms.soldOut,
                              textColor: AngkorTheme.textSecondary),
                      ]),
                    ),
                ],
              ),
            ),
            Semantics(
              label: ms.available,
              child: Switch(
                value: item.available,
                onChanged: (v) =>
                    context.menuRead.setItemAvailable(item.id, v),
              ),
            ),
            PopupMenuButton<_ItemAction>(
              icon: const Icon(LucideIcons.ellipsis, size: 20),
              onSelected: (a) => _onAction(context, a),
              itemBuilder: (_) => [
                PopupMenuItem(
                    value: _ItemAction.duplicate, child: Text(ms.duplicate)),
                if (!isFirst)
                  PopupMenuItem(value: _ItemAction.up, child: Text(ms.moveUp)),
                if (!isLast)
                  PopupMenuItem(
                      value: _ItemAction.down, child: Text(ms.moveDown)),
                PopupMenuItem(value: _ItemAction.delete, child: Text(s.delete)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog({this.initial, required this.ms});
  final LocalText? initial;
  final MS ms;

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  final _form = GlobalKey<FormState>();
  late final _km = TextEditingController(text: widget.initial?.km ?? '');
  late final _en = TextEditingController(text: widget.initial?.en ?? '');

  @override
  void dispose() {
    _km.dispose();
    _en.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(context, LocalText(km: _km.text, en: _en.text).trimmed());
  }

  @override
  Widget build(BuildContext context) {
    final ms = widget.ms;
    final s = context.s;
    String? atLeastOne(String? _) =>
        _km.text.trim().isEmpty && _en.text.trim().isEmpty
            ? ms.nameOneLanguage
            : null;
    return AlertDialog(
      title: Text(widget.initial == null ? ms.addCategory : ms.rename),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _km,
              autofocus: true,
              decoration: InputDecoration(labelText: ms.nameKm),
              validator: atLeastOne,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _en,
              decoration: InputDecoration(labelText: ms.nameEn),
              onFieldSubmitted: (_) => _save(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        TextButton(onPressed: _save, child: Text(s.save)),
      ],
    );
  }
}
