import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../menu/menu_models.dart';
import '../../menu/menu_strings.dart';
import '../../menu/order_engine.dart';
import '../../menu/remote/menu_remote.dart';
import 'menu_widgets.dart';

enum OrderMenuMode {
  /// Staff take an order on this device.
  staff,

  /// Owner sees what customers see; ordering is disabled.
  preview,
}

/// One cart line as the customer chose it (no prices: those come from the
/// engine).
class _CartLine {
  _CartLine(this.itemId, this.choices, this.note, this.quantity);
  final String itemId;
  final Map<String, List<String>> choices;
  final String note;
  int quantity;

  LineRequest get request => LineRequest(
      itemId: itemId, quantity: quantity, choices: choices, note: note);
}

class _Cart extends ChangeNotifier {
  final lines = <_CartLine>[];

  /// One key per checkout: a double tap or retry can never create two orders.
  String key = OrderEngine.newToken();

  int get count => lines.fold(0, (a, l) => a + l.quantity);

  void add(_CartLine line) {
    lines.add(line);
    notifyListeners();
  }

  void setQty(_CartLine l, int q) {
    if (q <= 0) {
      lines.remove(l);
    } else {
      l.quantity = q.clamp(1, OrderEngine.maxQuantity);
    }
    notifyListeners();
  }
}

/// The digital menu as customers see it. Staff use the same screen to take
/// orders, so every channel shares one ordering experience.
class OrderMenuScreen extends StatefulWidget {
  const OrderMenuScreen({super.key, required this.mode, this.tableId});
  final OrderMenuMode mode;
  final String? tableId;

  @override
  State<OrderMenuScreen> createState() => _OrderMenuScreenState();
}

class _OrderMenuScreenState extends State<OrderMenuScreen> {
  final _cart = _Cart();
  final _search = TextEditingController();
  String? _categoryId;
  late bool _km = context.storeRead.settings.isKhmer;

  @override
  void dispose() {
    _cart.dispose();
    _search.dispose();
    super.dispose();
  }

  int _priceOf(_CartLine l) {
    try {
      return OrderEngine.priceLine(context.menuRead, l.request).totalCents;
    } on OrderException {
      return 0;
    }
  }

  Future<void> _openItem(MenuItem item) async {
    final line = await showMenuSheet<_CartLine>(
      context,
      _ItemSheet(item: item, km: _km),
    );
    if (line != null) _cart.add(line);
  }

  Future<void> _openCart() async {
    final placed = await showMenuSheet<MenuOrder>(
      context,
      _CartSheet(
        cart: _cart,
        km: _km,
        preview: widget.mode == OrderMenuMode.preview,
        initialTableId: widget.tableId,
        priceOf: _priceOf,
      ),
    );
    if (placed != null && mounted) {
      showSnack(context, context.msRead.orderPlaced(placed.ticket));
      Navigator.pop(context, placed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ms = MS(_km);
    final tt = Theme.of(context).textTheme;
    final store = context.menu;
    final cats = store.customerCategories;
    final q = _search.text.trim().toLowerCase();
    final preview = widget.mode == OrderMenuMode.preview;
    final table =
        widget.tableId == null ? null : store.tableById(widget.tableId!);

    bool matches(MenuItem i) =>
        q.isEmpty ||
        i.name.searchable.contains(q) ||
        i.description.searchable.contains(q);

    final sections = [
      for (final c in cats)
        if (_categoryId == null || _categoryId == c.id)
          (c, store.customerItemsIn(c.id).where(matches).toList()),
    ].where((s) => s.$2.isNotEmpty).toList();

    return Scaffold(
      backgroundColor: AngkorTheme.lightGray,
      appBar: AppBar(
        backgroundColor: AngkorTheme.white,
        surfaceTintColor: AngkorTheme.white,
        title: Text(table != null
            ? '${ms.newOrder} · ${ms.table(table.name)}'
            : preview
                ? (context.store.settings.businessName.isEmpty
                    ? ms.preview
                    : context.store.settings.businessName)
                : ms.newOrder),
        actions: [
          TextButton(
            onPressed: () => setState(() => _km = !_km),
            child: Text(_km ? 'EN' : 'ខ្មែរ'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ScreenBody(
        child: Column(children: [
          if (preview)
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: AngkorTheme.white,
                border: Border(
                  top: BorderSide(color: AngkorTheme.border),
                  bottom: BorderSide(color: AngkorTheme.border),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.visibility_outlined,
                      size: 18, color: AngkorTheme.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(ms.previewBanner,
                        style: tt.bodySmall?.copyWith(color: AngkorTheme.dark)),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: ms.search,
                filled: true,
                fillColor: AngkorTheme.white,
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius:
                      BorderRadius.circular(AngkorTheme.radiusMedium),
                  borderSide: const BorderSide(color: AngkorTheme.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius:
                      BorderRadius.circular(AngkorTheme.radiusMedium),
                  borderSide: const BorderSide(color: AngkorTheme.border),
                ),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: context.s.cancel,
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(_search.clear),
                      ),
              ),
            ),
          ),
          if (cats.length > 1)
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final c in [null, ...cats])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(c == null ? ms.all : c.name.of(_km)),
                        showCheckmark: false,
                        selectedColor: AngkorTheme.dark,
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: _categoryId == c?.id
                              ? AngkorTheme.white
                              : AngkorTheme.dark,
                        ),
                        selected: _categoryId == c?.id,
                        onSelected: (_) =>
                            setState(() => _categoryId = c?.id),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: cats.isEmpty
                ? EmptyState(
                    icon: Icons.restaurant_menu,
                    title: ms.emptyCustomerMenu,
                    body: '')
                : sections.isEmpty
                    ? Center(child: Text(ms.noResults, style: tt.bodyMedium))
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
                        children: [
                          for (final (cat, items) in sections) ...[
                            SectionTitle(cat.name.of(_km)),
                            ListenableBuilder(
                              listenable: _cart,
                              builder: (context, _) => _CardGrid(children: [
                                for (final item in items)
                                  _MenuItemCard(
                                    item: item,
                                    km: _km,
                                    inCart: _cart.lines
                                        .where((l) => l.itemId == item.id)
                                        .fold(0, (a, l) => a + l.quantity),
                                    onTap: item.available
                                        ? () => _openItem(item)
                                        : null,
                                  ),
                              ]),
                            ),
                          ],
                        ],
                      ),
          ),
        ]),
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: _cart,
        builder: (context, _) {
          if (_cart.count == 0) return const SizedBox.shrink();
          final total = _cart.lines.fold(0, (a, l) => a + _priceOf(l));
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: ElevatedButton(
                onPressed: _openCart,
                style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56)),
                child: Row(children: [
                  Expanded(child: Text(ms.viewCart(_cart.count))),
                  Text(Money.usd(total)),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Two photo cards per row (three on wide screens), rows sized to content.
class _CardGrid extends StatelessWidget {
  const _CardGrid({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth >= 560 ? 3 : 2;
      const gap = 12.0;
      final w = (box.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final c in children) SizedBox(width: w, child: c)],
      );
    });
  }
}

/// Photo first, then name and price — nothing else, so the menu stays
/// easy to scan. Details live in the item sheet.
class _MenuItemCard extends StatelessWidget {
  const _MenuItemCard({
    required this.item,
    required this.km,
    required this.inCart,
    this.onTap,
  });
  final MenuItem item;
  final bool km;
  final int inCart;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ms = MS(km);
    final tt = Theme.of(context).textTheme;
    final soldOut = !item.available;
    final rate = context.store.settings.khrPerUsd;
    return Semantics(
      button: onTap != null,
      label: [
        item.name.of(km),
        Money.usd(item.priceCents),
        if (soldOut) ms.soldOut,
        if (inCart > 0) '× $inCart',
      ].join(', '),
      excludeSemantics: true,
      child: Material(
        color: AngkorTheme.white,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Stack(fit: StackFit.expand, children: [
                  LayoutBuilder(
                    builder: (context, c) => Opacity(
                      opacity: soldOut ? 0.45 : 1,
                      child: ItemPhoto(
                          file: item.photoFile, size: c.maxWidth, radius: 0),
                    ),
                  ),
                  if (soldOut)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AngkorTheme.dark.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(ms.soldOut,
                            style: tt.labelSmall
                                ?.copyWith(color: AngkorTheme.white)),
                      ),
                    )
                  else if (onTap != null)
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: inCart > 0
                              ? AngkorTheme.dark
                              : AngkorTheme.white,
                          shape: BoxShape.circle,
                          boxShadow: const [
                            BoxShadow(
                                color: Color(0x2E171A18),
                                blurRadius: 10,
                                offset: Offset(0, 2)),
                          ],
                        ),
                        child: inCart > 0
                            ? Text('$inCart',
                                style: tt.labelLarge?.copyWith(
                                    color: AngkorTheme.white,
                                    fontWeight: FontWeight.w700))
                            : const Icon(Icons.add_rounded,
                                size: 20, color: AngkorTheme.dark),
                      ),
                    ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name.of(km),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tt.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: soldOut
                                ? AngkorTheme.textSecondary
                                : AngkorTheme.dark)),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      children: [
                        Text(Money.usd(item.priceCents),
                            style: tt.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: soldOut
                                    ? AngkorTheme.textSecondary
                                    : AngkorTheme.dark)),
                        Text(
                            Money.khr(
                                Money.centsToKhr(item.priceCents, rate)),
                            style: tt.bodySmall),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Choose options, quantity and instructions for one item.
class _ItemSheet extends StatefulWidget {
  const _ItemSheet({required this.item, required this.km});
  final MenuItem item;
  final bool km;

  @override
  State<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<_ItemSheet> {
  late final Map<String, List<String>> _sel = {
    for (final g in widget.item.groups)
      g.id: g.choices
          .where((c) => c.isDefault && c.available)
          .map((c) => c.id)
          .take(g.maxSelect)
          .toList(),
  };
  final _note = TextEditingController();
  int _qty = 1;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _toggle(OptionGroup g, OptionChoice c) {
    setState(() {
      final list = _sel[g.id]!;
      if (g.isSingle) {
        _sel[g.id] = [c.id];
      } else if (list.contains(c.id)) {
        list.remove(c.id);
      } else if (list.length < g.maxSelect) {
        list.add(c.id);
      }
    });
  }

  int get _unit {
    var cents = widget.item.priceCents;
    for (final g in widget.item.groups) {
      for (final id in _sel[g.id]!) {
        cents += g.choiceById(id)?.priceDeltaCents ?? 0;
      }
    }
    return cents;
  }

  bool get _complete => widget.item.groups
      .every((g) => _sel[g.id]!.length >= g.minSelect);

  @override
  Widget build(BuildContext context) {
    final km = widget.km;
    final ms = MS(km);
    final tt = Theme.of(context).textTheme;
    final item = widget.item;
    final desc = item.description.of(km);

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              children: [
                if (item.photoFile != null) ...[
                  Center(
                    child: ItemPhoto(
                        file: item.photoFile, size: 180, radius: 20),
                  ),
                  const SizedBox(height: 16),
                ],
                Text(item.name.of(km), style: tt.headlineSmall),
                if (desc.isNotEmpty) Text(desc, style: tt.bodyMedium),
                const SizedBox(height: 4),
                Text(dualPrice(context, item.priceCents), style: tt.titleMedium),
                for (final g in item.groups) ...[
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(child: Text(g.name.of(km), style: tt.titleMedium)),
                    Text(
                      '${g.isRequired ? ms.requiredTag : ms.optionalTag} · ${ms.pickUpTo(g.maxSelect)}',
                      style: tt.bodySmall?.copyWith(
                          color: g.isRequired &&
                                  _sel[g.id]!.length < g.minSelect
                              ? AngkorTheme.dark
                              : AngkorTheme.textSecondary,
                          fontWeight: g.isRequired &&
                                  _sel[g.id]!.length < g.minSelect
                              ? FontWeight.w600
                              : null),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in g.choices)
                        FilterChip(
                          showCheckmark: !g.isSingle,
                          label: Text(c.priceDeltaCents > 0
                              ? '${c.name.of(km)} +${Money.usdShort(c.priceDeltaCents)}'
                              : c.name.of(km)),
                          selected: _sel[g.id]!.contains(c.id),
                          onSelected: c.available
                              ? (_) => _toggle(g, c)
                              : null,
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                TextField(
                  controller: _note,
                  maxLength: OrderEngine.maxNoteLength,
                  decoration: InputDecoration(
                    labelText: ms.specialInstructions,
                    hintText: ms.instructionsHint,
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Row(children: [
                IconButton.outlined(
                  tooltip: '−',
                  onPressed: _qty > 1 ? () => setState(() => _qty--) : null,
                  icon: const Icon(Icons.remove),
                ),
                SizedBox(
                  width: 44,
                  child: Text('$_qty',
                      textAlign: TextAlign.center, style: tt.titleLarge),
                ),
                IconButton.outlined(
                  tooltip: '+',
                  onPressed: _qty < OrderEngine.maxQuantity
                      ? () => setState(() => _qty++)
                      : null,
                  icon: const Icon(Icons.add),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _complete
                        ? () => Navigator.pop(
                            context,
                            _CartLine(
                              item.id,
                              {
                                for (final e in _sel.entries)
                                  if (e.value.isNotEmpty) e.key: [...e.value]
                              },
                              _note.text.trim(),
                              _qty,
                            ))
                        : null,
                    child: Text(_complete
                        ? ms.addToOrderPrice(Money.usd(_unit * _qty))
                        : ms.chooseRequired),
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

/// Review the order, choose table / takeaway and place it.
class _CartSheet extends StatefulWidget {
  const _CartSheet({
    required this.cart,
    required this.km,
    required this.preview,
    required this.priceOf,
    this.initialTableId,
  });

  final _Cart cart;
  final bool km;
  final bool preview;
  final String? initialTableId;
  final int Function(_CartLine) priceOf;

  @override
  State<_CartSheet> createState() => _CartSheetState();
}

class _CartSheetState extends State<_CartSheet> {
  late Fulfillment _fulfillment = widget.initialTableId != null
      ? Fulfillment.dineIn
      : Fulfillment.takeaway;
  late String? _tableId = widget.initialTableId;
  final _name = TextEditingController();
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _place() async {
    if (_busy) return;
    final ms = MS(widget.km);
    final req = OrderRequest(
      source: OrderSource.staff,
      fulfillment: _fulfillment,
      idempotencyKey: widget.cart.key,
      tableId: _fulfillment == Fulfillment.dineIn ? _tableId : null,
      lines: [for (final l in widget.cart.lines) l.request],
      note: _note.text,
      customerName: _name.text,
    );
    setState(() => _busy = true);
    try {
      final sync = context.syncRead;
      final r = sync != null
          ? await sync.placeStaffOrder(req)
          : context.menuRead.submitOrder(req);
      if (!mounted) return;
      if (r.duplicate) showSnack(context, ms.alreadyPlaced);
      Navigator.pop(context, r.order);
    } on OrderException catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, ms.error(e));
      }
    } on RemoteError catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (e.isNetwork) {
        final saveLocal = await confirmAction(
          context,
          title: ms.saveOfflineTitle,
          body: ms.saveOfflineBody,
          confirmLabel: ms.saveOnPhoneOnly,
          destructive: false,
        );
        if (!mounted) return;
        if (saveLocal) {
          try {
            final local = context.menuRead.submitOrder(req);
            if (local.duplicate) showSnack(context, ms.alreadyPlaced);
            Navigator.pop(context, local.order);
            return;
          } on OrderException catch (le) {
            showSnack(context, ms.error(le));
          }
        }
      } else {
        showSnack(context, ms.remoteError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ms = MS(widget.km);
    final tt = Theme.of(context).textTheme;
    final store = context.menu;
    final tables = store.tables.where((t) => t.active).toList();
    if (_tableId != null && !tables.any((t) => t.id == _tableId)) {
      _tableId = null;
    }

    return ListenableBuilder(
      listenable: widget.cart,
      builder: (context, _) {
        final lines = widget.cart.lines;
        final total = lines.fold(0, (a, l) => a + widget.priceOf(l));
        return Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              Text(ms.cart, style: tt.headlineSmall),
              const SizedBox(height: 8),
              if (lines.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(ms.emptyCart,
                      style: tt.bodyMedium, textAlign: TextAlign.center),
                ),
              for (final l in lines) _cartRow(context, ms, l),
              const Divider(height: 24),
              Row(children: [
                Expanded(child: Text(ms.total, style: tt.titleLarge)),
                Text(dualPrice(context, total),
                    style:
                        tt.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              ]),
              if (!widget.preview) ...[
                const SizedBox(height: 16),
                AppSegmented<Fulfillment>(
                  segments: {
                    Fulfillment.dineIn: ms.dineIn,
                    Fulfillment.takeaway: ms.takeaway,
                  },
                  selected: _fulfillment,
                  onChanged: (v) => setState(() => _fulfillment = v),
                ),
                if (_fulfillment == Fulfillment.dineIn && tables.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    initialValue: _tableId,
                    decoration: InputDecoration(labelText: ms.chooseTable),
                    items: [
                      DropdownMenuItem(value: null, child: Text(ms.noTable)),
                      for (final t in tables)
                        DropdownMenuItem(
                            value: t.id, child: Text(ms.table(t.name))),
                    ],
                    onChanged: (v) => setState(() => _tableId = v),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _name,
                  maxLength: 60,
                  decoration: InputDecoration(
                      labelText: ms.customerName,
                      helperText: context.s.optional),
                ),
                TextField(
                  controller: _note,
                  maxLength: OrderEngine.maxNoteLength,
                  decoration: InputDecoration(labelText: ms.orderNote),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: lines.isEmpty || _busy ? null : _place,
                  child: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AngkorTheme.white,
                          ),
                        )
                      : Text(ms.placeOrder),
                ),
              ] else ...[
                const SizedBox(height: 12),
                Text(ms.previewBanner, style: tt.bodySmall),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _cartRow(BuildContext context, MS ms, _CartLine l) {
    final tt = Theme.of(context).textTheme;
    final item = context.menuRead.itemById(l.itemId);
    final opts = item == null
        ? ''
        : [
            for (final g in item.groups)
              for (final id in l.choices[g.id] ?? const <String>[])
                g.choiceById(id)?.name.of(widget.km) ?? '',
          ].where((s) => s.isNotEmpty).join(', ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ItemPhoto(file: item?.photoFile, size: 56),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item?.name.of(widget.km) ?? '—',
                  style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
              if (opts.isNotEmpty)
                Text(opts,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tt.bodySmall),
              if (l.note.isNotEmpty)
                Row(children: [
                  const Icon(Icons.sticky_note_2_outlined,
                      size: 13, color: AngkorTheme.textSecondary),
                  const SizedBox(width: 4),
                  Expanded(child: Text(l.note, style: tt.bodySmall)),
                ]),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                  child: Text(Money.usd(widget.priceOf(l)),
                      style: tt.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700)),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: AngkorTheme.lightGray,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: '−',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => widget.cart.setQty(l, l.quantity - 1),
                      icon: Icon(
                          l.quantity == 1
                              ? Icons.delete_outline
                              : Icons.remove_rounded,
                          size: 18),
                    ),
                    Text('${l.quantity}',
                        style: tt.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    IconButton(
                      tooltip: '+',
                      visualDensity: VisualDensity.compact,
                      onPressed: l.quantity < OrderEngine.maxQuantity
                          ? () => widget.cart.setQty(l, l.quantity + 1)
                          : null,
                      icon: const Icon(Icons.add_rounded, size: 18),
                    ),
                  ]),
                ),
              ]),
            ],
          ),
        ),
      ]),
    );
  }
}
