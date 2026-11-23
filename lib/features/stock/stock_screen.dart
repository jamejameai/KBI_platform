import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../core/services/product_photos.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../logic/insights.dart';
import 'product_form.dart';

/// Inventory: products, stock levels, sell and restock.
class StockScreen extends StatelessWidget {
  const StockScreen({super.key});

  static Future<Product?> openForm(BuildContext context, [Product? p]) {
    return Navigator.of(context).push<Product>(
      MaterialPageRoute(
        builder: (_) => ProductForm(product: p),
        fullscreenDialog: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final products = store.products;
    final lowCount = Insights.lowStock(products).length;

    return LargeTitleScaffold(
      title: s.stockTitle,
      actions: [
        IconButton(
          tooltip: s.addProduct,
          icon: const Icon(LucideIcons.plus, size: 20),
          onPressed: () => openForm(context),
        ),
      ],
      children: [
        if (products.isEmpty)
          EmptyState(
            icon: LucideIcons.package,
            title: s.noProducts,
            body: s.noProductsBody,
            actionLabel: s.addProduct,
            onAction: () => openForm(context),
          )
        else ...[
          StatsCard(
            stats: [
              StatTile(
                label: s.navStock,
                value: s.productsCount(products.length),
              ),
              StatTile(
                label: s.stockValue,
                value: Money.usdShort(
                  Insights.inventoryValue(products).retailValueCents,
                ),
                valueColor: AngkorTheme.success,
              ),
              StatTile(
                label: s.lowStockTitle,
                value: '$lowCount',
              ),
            ],
          ),
          const SizedBox(height: 20),
          GroupSection(
            dividerIndent: 76,
            children: [
              for (final p in products)
                InkWell(
                  onTap: () => _showProduct(context, p.id),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Row(
                      children: [
                        ProductPhoto(file: p.photoFile, size: 46),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.name, style: tt.titleMedium),
                              Text(
                                '${Money.usd(p.priceCents)} / ${p.unit}',
                                style: tt.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('${p.stock} ${p.unit}', style: tt.titleMedium),
                            if (p.isLow) LowBadge(label: s.low),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  void _showProduct(BuildContext context, String id) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => _ProductSheet(
        productId: id,
        onEdit: (p) {
          Navigator.pop(sheetContext);
          openForm(context, p);
        },
      ),
    );
  }
}

/// "Low" marker: a small orange dot plus text (colour is never alone).
class LowBadge extends StatelessWidget {
  const LowBadge({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(
              color: AngkorTheme.warning,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _ProductSheet extends StatelessWidget {
  const _ProductSheet({required this.productId, required this.onEdit});
  final String productId;
  final ValueChanged<Product> onEdit;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final p = store.productById(productId);
    if (p == null) return const SizedBox(height: 120);
    final supplier = store.supplierById(p.supplierId);
    final margin = p.priceCents - p.costCents;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (p.photoFile != null) ...[
                ProductPhoto(file: p.photoFile, size: 60),
                const SizedBox(width: 14),
              ],
              Expanded(child: Text(p.name, style: tt.headlineMedium)),
              TextButton(onPressed: () => onEdit(p), child: Text(s.edit)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${p.stock}', style: tt.displayMedium),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('${p.unit} · ${s.inStock}', style: tt.bodyMedium),
              ),
              const SizedBox(width: 8),
              if (p.isLow)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: LowBadge(label: s.low),
                ),
            ],
          ),
          const SizedBox(height: 16),
          StatsCard(
            color: AngkorTheme.lightGray,
            stats: [
              StatTile(
                label: s.salePrice,
                value: Money.usd(p.priceCents),
                valueColor: AngkorTheme.success,
              ),
              StatTile(label: s.costPrice, value: Money.usd(p.costCents)),
              StatTile(
                label: s.profitPerUnit,
                value: Money.usd(margin),
                valueColor: margin > 0
                    ? AngkorTheme.success
                    : (margin < 0 ? AngkorTheme.error : AngkorTheme.dark),
              ),
            ],
          ),
          if (supplier != null) ...[
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(supplier.name),
              subtitle: Text(s.supplier),
              trailing: supplier.phone.isEmpty
                  ? null
                  : IconButton(
                      tooltip: s.call,
                      icon: const Icon(LucideIcons.phone, size: 20),
                      onPressed: () =>
                          launchUrl(Uri(scheme: 'tel', path: supplier.phone)),
                    ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: p.stock == 0 ? null : () => _sell(context, p),
                  child: Text(s.sell),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _restock(context, p),
                  child: Text(s.restock),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: AngkorTheme.error,
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: () => _delete(context, p),
            child: Text(s.deleteProduct),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(BuildContext context, Product p) async {
    final s = context.sRead;
    final store = context.storeRead;
    final navigator = Navigator.of(context);
    final ok = await confirmAction(
      context,
      title: s.deleteProduct,
      body: '${p.name}\n${s.cannotUndo}',
      confirmLabel: s.delete,
    );
    if (!ok) return;
    store.deleteProduct(p.id);
    await ProductPhotos.delete(p.photoFile);
    navigator.pop();
  }

  Future<void> _sell(BuildContext context, Product p) async {
    final s = context.sRead;
    final store = context.storeRead;
    final messenger = ScaffoldMessenger.of(context);
    final result = await showModalBottomSheet<(int, int)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => QuantitySheet(
        title: '${s.sell} · ${p.name}',
        max: p.stock,
        totalFor: (q) => Money.usd(p.priceCents * q),
      ),
    );
    if (result == null) return;
    try {
      store.sellProduct(p.id, result.$1);
      messenger.showSnackBar(
        SnackBar(content: KbiSnackContent(s.soldItem(p.name, result.$1))),
      );
    } on StateError {
      messenger
          .showSnackBar(SnackBar(content: KbiSnackContent(s.notEnoughStock)));
    }
  }

  Future<void> _restock(BuildContext context, Product p) async {
    final s = context.sRead;
    final store = context.storeRead;
    final messenger = ScaffoldMessenger.of(context);
    final result = await showModalBottomSheet<(int, int)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => QuantitySheet(
        title: '${s.restock} · ${p.name}',
        unitCost: p.costCents,
      ),
    );
    if (result == null) return;
    store.restockProduct(p.id, result.$1, totalCostCents: result.$2);
    messenger.showSnackBar(
      SnackBar(content: KbiSnackContent(s.restockedItem(p.name, result.$1))),
    );
  }
}

/// Asks for a quantity, and optionally a total cost.
class QuantitySheet extends StatefulWidget {
  const QuantitySheet({
    super.key,
    required this.title,
    this.max,
    this.totalFor,
    this.unitCost,
  });
  final String title;
  final int? max;
  final String Function(int qty)? totalFor;
  final int? unitCost;

  @override
  State<QuantitySheet> createState() => _QuantitySheetState();
}

class _QuantitySheetState extends State<QuantitySheet> {
  final _form = GlobalKey<FormState>();
  final _qty = TextEditingController(text: '1');
  final _cost = TextEditingController();
  bool _costEdited = false;

  @override
  void initState() {
    super.initState();
    _syncCost();
    _qty.addListener(_syncCost);
  }

  @override
  void dispose() {
    _qty.dispose();
    _cost.dispose();
    super.dispose();
  }

  int get _q => CountField.parse(_qty.text) ?? 0;

  void _syncCost() {
    final unit = widget.unitCost;
    if (unit == null || _costEdited) return;
    _cost.text = _q > 0 && unit > 0 ? Money.toInput(unit * _q) : '';
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final cost = widget.unitCost == null || _cost.text.trim().isEmpty
        ? 0
        : Money.parseMinor(_cost.text, Currency.usd)!;
    Navigator.pop(context, (_q, cost));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: tt.headlineSmall),
            const SizedBox(height: 16),
            CountField(
              controller: _qty,
              label: s.quantity,
              min: 1,
              autofocus: true,
              helper:
                  widget.max == null ? null : '${s.inStock}: ${widget.max}',
              extraValidator: (n) => widget.max != null && n > widget.max!
                  ? s.notEnoughStock
                  : null,
            ),
            if (widget.unitCost != null) ...[
              const SizedBox(height: 12),
              Focus(
                onFocusChange: (f) {
                  if (f) _costEdited = true;
                },
                child: AmountField(
                  controller: _cost,
                  label: s.totalCost,
                  allowEmpty: true,
                  helper: s.totalCostHelp,
                ),
              ),
            ],
            if (widget.totalFor != null) ...[
              const SizedBox(height: 16),
              ListenableBuilder(
                listenable: _qty,
                builder: (_, _) => Text(
                  '${s.total}: ${widget.totalFor!(_q)}',
                  style: tt.titleLarge,
                ),
              ),
            ],
            const SizedBox(height: 20),
            ElevatedButton(onPressed: _submit, child: Text(s.save)),
          ],
        ),
      ),
    );
  }
}
