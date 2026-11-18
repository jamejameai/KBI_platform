import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../core/services/receipts.dart';
import '../../core/services/voice_input.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../../logic/record_parser.dart';
import '../stock/stock_screen.dart';

/// Opens the "New record" sheet. Shows a brief auto-dismissing confirmation
/// snackbar after saving.
Future<void> showRecordSheet(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final s = context.sRead;
  final savedIds = await showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _RecordSheet(),
  );
  if (savedIds == null || savedIds.isEmpty) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    content: Text(s.recordedN(savedIds.length)),
    duration: const Duration(milliseconds: 2500),
    persist: false,
  ));
}

/// Saves parsed voice/text entries. Returns the new record ids.
List<String> saveParsedEntries(
    BuildContext context, List<ParsedEntry> entries, String sentence) {
  final store = context.storeRead;
  final note = sentence.trim();
  return [
    for (final e in entries)
      store
          .addTxn(
            type: e.type,
            originalMinor: e.originalMinor,
            currency: e.currency,
            note: note.length > 120 ? '${note.substring(0, 117)}…' : note,
          )
          .id,
  ];
}

class _RecordSheet extends StatefulWidget {
  const _RecordSheet();

  @override
  State<_RecordSheet> createState() => _RecordSheetState();
}

class _RecordSheetState extends State<_RecordSheet> {
  // Default to Form -> Sale (connected to Stock) so owners can quickly select
  // sold items without manually typing products and prices.
  bool _formMode = true;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.92,
        minChildSize: 0.55,
        maxChildSize: 0.96,
        builder: (context, scroll) {
          final header = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s.newRecord, style: tt.headlineMedium),
              const SizedBox(height: 16),
              AppSegmented<bool>(
                segments: {true: s.form, false: s.speakOrType},
                selected: _formMode,
                onChanged: (v) => setState(() => _formMode = v),
              ),
              const SizedBox(height: 20),
            ],
          );
          return _formMode
              ? _FormMode(scroll: scroll, header: header)
              : _SpeakMode(scroll: scroll, header: header);
        },
      ),
    );
  }
}

/// Scrollable content with the main button pinned at the bottom, so
/// "Collect money" / "Save" is always visible (also above the keyboard).
class _SheetLayout extends StatelessWidget {
  const _SheetLayout({
    required this.scroll,
    required this.children,
    required this.button,
    this.footerSummary,
  });

  final ScrollController scroll;
  final List<Widget> children;
  final Widget button;
  final Widget? footerSummary;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            children: children,
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (footerSummary != null) ...[
                footerSummary!,
                const SizedBox(height: 10),
              ],
              SizedBox(height: 52, width: double.infinity, child: button),
            ],
          ),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------- speak

class _SpeakMode extends StatefulWidget {
  const _SpeakMode({required this.scroll, required this.header});
  final ScrollController scroll;
  final Widget header;

  @override
  State<_SpeakMode> createState() => _SpeakModeState();
}

class _SpeakModeState extends State<_SpeakMode> {
  final _text = TextEditingController();
  final _voice = VoiceInput();
  List<ParsedEntry> _entries = const [];
  bool _listening = false;
  String? _voiceMessage;

  @override
  void dispose() {
    _voice.dispose();
    _text.dispose();
    super.dispose();
  }

  void _parse() => setState(() => _entries = RecordParser.parse(_text.text));

  Future<void> _toggleMic() async {
    final s = context.sRead;
    if (_listening) {
      await _voice.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    setState(() {
      _listening = true;
      _voiceMessage = null;
    });
    final result = await _voice.start(
      khmer: context.storeRead.settings.isKhmer,
      onText: (t) {
        if (!mounted) return;
        _text.text = t;
        _parse();
      },
      onDone: () {
        if (mounted) setState(() => _listening = false);
      },
    );
    if (!mounted) return;
    setState(() {
      switch (result) {
        case VoiceStart.ok:
          break;
        case VoiceStart.khmerMissing:
          _voiceMessage = s.khmerVoiceUnavailable;
        case VoiceStart.unavailable:
          _listening = false;
          _voiceMessage = s.voiceUnavailable;
      }
    });
  }

  void _save() {
    if (_entries.isEmpty) return;
    final ids = saveParsedEntries(context, _entries, _text.text);
    Navigator.pop(context, ids);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final hasText = _text.text.trim().isNotEmpty;
    return _SheetLayout(
      scroll: widget.scroll,
      button: ElevatedButton(
        onPressed: _entries.isEmpty ? null : _save,
        child: Text(_entries.isEmpty ? s.save : s.saveN(_entries.length)),
      ),
      children: [
        widget.header,
        Center(
          child: Semantics(
            button: true,
            label: _listening ? s.listening : s.tapToSpeak,
            excludeSemantics: true,
            child: InkResponse(
              onTap: _toggleMic,
              radius: 48,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 84,
                height: 84,
                // Black mic; red only while recording (like Voice Memos).
                decoration: BoxDecoration(
                  color: _listening ? AngkorTheme.error : AngkorTheme.dark,
                  shape: BoxShape.circle,
                ),
                child: Icon(_listening ? Icons.stop : Icons.mic,
                    size: 38, color: AngkorTheme.white),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          _listening ? s.listening : s.tapToSpeak,
          textAlign: TextAlign.center,
          style: tt.titleSmall,
        ),
        if (_voiceMessage != null) ...[
          const SizedBox(height: 12),
          InfoBox(text: _voiceMessage!),
        ],
        const SizedBox(height: 20),
        TextField(
          controller: _text,
          minLines: 2,
          maxLines: 4,
          textInputAction: TextInputAction.done,
          onChanged: (_) => _parse(),
          decoration: InputDecoration(hintText: s.speakHint),
        ),
        const SizedBox(height: 12),
        if (!hasText) ...[
          Text(s.examples, style: tt.labelMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final ex in s.recordExamples)
                ActionChip(
                  label: Text(ex),
                  onPressed: () {
                    _text.text = ex;
                    _parse();
                  },
                ),
            ],
          ),
        ] else if (_entries.isEmpty)
          InfoBox(text: s.notUnderstood)
        else ...[
          Text(s.weUnderstood, style: tt.titleMedium),
          const SizedBox(height: 8),
          for (var i = 0; i < _entries.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ParsedEntryCard(
                entry: _entries[i],
                onChanged: (e) => setState(() {
                  _entries = [..._entries]..[i] = e;
                }),
                onRemove: () => setState(() {
                  _entries = [..._entries]..removeAt(i);
                }),
              ),
            ),
        ],
      ],
    );
  }
}

/// One understood entry: type and currency can be corrected before saving.
class ParsedEntryCard extends StatelessWidget {
  const ParsedEntryCard({
    super.key,
    required this.entry,
    required this.onChanged,
    this.onRemove,
  });

  final ParsedEntry entry;
  final ValueChanged<ParsedEntry> onChanged;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final color = moneyColor(entry.type);
    final rate = context.store.settings.khrPerUsd;
    final amount = entry.currency == Currency.usd
        ? Money.usd(entry.originalMinor)
        : Money.khr(entry.originalMinor);
    final usdEq = entry.currency == Currency.khr
        ? ' ≈ ${Money.usd(Money.khrToCents(entry.originalMinor, rate))}'
        : '';
    final sign = entry.type == TxnType.sale ? '+' : '−';
    return AppCard(
      color: AngkorTheme.lightGray,
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.typeLabel(entry.type), style: tt.bodySmall),
                    Text('$sign$amount$usdEq',
                        style: tt.headlineSmall?.copyWith(color: color)),
                  ],
                ),
              ),
              if (onRemove != null)
                IconButton(
                  tooltip: s.delete,
                  icon: const Icon(Icons.close, color: AngkorTheme.gray),
                  onPressed: onRemove,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: AppSegmented<TxnType>(
                    segments: {
                      TxnType.sale: s.sale,
                      TxnType.expense: s.expense,
                    },
                    selected: entry.type,
                    onChanged: (v) => onChanged(entry.withType(v)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: AppSegmented<Currency>(
                    segments: const {Currency.usd: '\$', Currency.khr: '៛'},
                    selected: entry.currency,
                    onChanged: (v) => onChanged(entry.withCurrency(v)),
                  ),
                ),
              ],
            ),
          ),
          if (entry.currencyGuessed)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(children: [
                const Icon(Icons.info_outline,
                    size: 16, color: AngkorTheme.warning),
                const SizedBox(width: 4),
                Text(s.checkCurrency,
                    style: tt.bodySmall?.copyWith(color: AngkorTheme.dark)),
              ]),
            ),
        ],
      ),
    );
  }
}

class InfoBox extends StatelessWidget {
  const InfoBox({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AngkorTheme.lightGray,
        borderRadius: BorderRadius.circular(AngkorTheme.radiusMedium),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 18, color: AngkorTheme.dark),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: AngkorTheme.dark)),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ form

class _FormMode extends StatefulWidget {
  const _FormMode({required this.scroll, required this.header});
  final ScrollController scroll;
  final Widget header;

  @override
  State<_FormMode> createState() => _FormModeState();
}

class _FormModeState extends State<_FormMode> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final _search = TextEditingController();
  TxnType _type = TxnType.sale;
  Currency _currency = Currency.usd;
  late DateTime _date = context.storeRead.now();
  String? _receipt;
  bool _saved = false;
  bool _picking = false;

  /// When true on a Sale, allows manual amount entry without Stock items.
  bool _manualSale = false;

  /// Selected Stock quantities keyed by `Product.id`.
  final Map<String, int> _cart = {};

  @override
  void dispose() {
    // A photo taken but never saved is removed so it doesn't waste space.
    if (!_saved && _receipt != null) Receipts.delete(_receipt);
    _amount.dispose();
    _note.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = context.storeRead.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
    );
    if (picked == null || !mounted) return;
    final isToday = picked.year == now.year &&
        picked.month == now.month &&
        picked.day == now.day;
    setState(() {
      _date =
          isToday ? now : DateTime(picked.year, picked.month, picked.day, 12);
    });
  }

  Future<void> _pickPhoto(bool camera) async {
    final s = context.sRead;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _picking = true);
    try {
      final name = await Receipts.pick(camera: camera);
      if (name != null) {
        if (_receipt != null) await Receipts.delete(_receipt);
        if (mounted) {
          setState(() => _receipt = name);
        } else {
          await Receipts.delete(name);
        }
      }
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(s.photoFailed)));
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _openAddProduct() async {
    final created = await StockScreen.openForm(context);
    if (!mounted || created == null) return;
    setState(() {
      _manualSale = false;
      if (created.stock > 0 && created.priceCents > 0) {
        _cart[created.id] = 1;
      }
    });
  }

  void _setQty(Product p, int nextQty) {
    setState(() {
      if (nextQty <= 0) {
        _cart.remove(p.id);
      } else {
        _cart[p.id] = math.min(nextQty, p.stock);
      }
    });
  }

  List<(Product, int)> _resolvedCart(BusinessStore store) {
    final items = <(Product, int)>[];
    for (final e in _cart.entries) {
      final p = store.productById(e.key);
      if (p == null || p.stock <= 0 || p.priceCents <= 0) continue;
      final q = math.min(e.value, p.stock);
      if (q > 0) items.add((p, q));
    }
    return items;
  }

  int _cartTotalCents(List<(Product, int)> items) {
    var total = 0;
    for (final (p, q) in items) {
      total += p.priceCents * q;
    }
    return total;
  }

  String _formatTotal(int cents, Currency currency, int khrPerUsd) {
    if (currency == Currency.khr) {
      return Money.khr(Money.centsToKhr(cents, khrPerUsd));
    }
    return Money.usd(cents);
  }

  void _saveStockSale(List<(Product, int)> items) {
    if (items.isEmpty) return;
    final store = context.storeRead;
    final s = context.sRead;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final txn = store.sellCart(
        [
          for (final (p, q) in items)
            SaleCartLine(productId: p.id, quantity: q),
        ],
        currency: _currency,
        note: _note.text,
        date: _date,
      );
      if (_receipt != null) Receipts.delete(_receipt);
      _saved = true;
      Navigator.pop(context, [txn.id]);
    } on StateError {
      messenger.showSnackBar(SnackBar(content: Text(s.notEnoughStock)));
    }
  }

  void _saveManualOrExpense() {
    if (!_form.currentState!.validate()) return;
    final minor = Money.parseMinor(_amount.text, _currency)!;
    final keepReceipt = _type == TxnType.expense ? _receipt : null;
    final txn = context.storeRead.addTxn(
      type: _type,
      originalMinor: minor,
      currency: _currency,
      note: _note.text,
      date: _date,
      receiptFile: keepReceipt,
    );
    if (keepReceipt == null && _receipt != null) Receipts.delete(_receipt);
    _saved = true;
    Navigator.pop(context, [txn.id]);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final store = context.store;
    final products = store.products;
    final rate = store.settings.khrPerUsd;
    final isStockSale = _type == TxnType.sale && !_manualSale;

    final cartItems = _resolvedCart(store);
    final totalCents = _cartTotalCents(cartItems);
    final totalUnits = cartItems.fold<int>(0, (sum, e) => sum + e.$2);
    final query = _search.text.trim().toLowerCase();
    final filteredProducts = query.isEmpty
        ? products
        : products
            .where((p) =>
                p.name.toLowerCase().contains(query) ||
                p.unit.toLowerCase().contains(query))
            .toList();

    final receiptFile = Receipts.file(_receipt);

    final ButtonStyle collectStyle = ElevatedButton.styleFrom(
      backgroundColor: AngkorTheme.success,
      foregroundColor: AngkorTheme.white,
      disabledBackgroundColor: AngkorTheme.border,
      disabledForegroundColor: AngkorTheme.gray,
    );

    final Widget submitButton;
    if (_type == TxnType.sale) {
      final String label;
      final VoidCallback? onPressed;
      if (isStockSale) {
        label = totalCents > 0
            ? s.collectMoneyAmount(_formatTotal(totalCents, _currency, rate))
            : s.collectMoney;
        onPressed =
            totalCents > 0 ? () => _saveStockSale(cartItems) : null;
      } else {
        label = s.collectMoney;
        onPressed = _saveManualOrExpense;
      }
      submitButton = ElevatedButton(
        style: collectStyle,
        onPressed: onPressed,
        child: Text(label),
      );
    } else {
      submitButton = ElevatedButton(
        onPressed: _saveManualOrExpense,
        child: Text(s.save),
      );
    }

    final Widget? footerSummary = isStockSale && cartItems.isNotEmpty
        ? Row(
            children: [
              Expanded(
                child: Text(
                  '${s.selectedItemsCount(cartItems.length)} · $totalUnits',
                  style: tt.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    '${Money.usd(totalCents)} · ≈ ${Money.khr(Money.centsToKhr(totalCents, rate))}',
                    style: tt.titleSmall?.copyWith(color: AngkorTheme.success),
                  ),
                ),
              ),
            ],
          )
        : null;

    return Form(
      key: _form,
      child: _SheetLayout(
        scroll: widget.scroll,
        footerSummary: footerSummary,
        button: submitButton,
        children: [
          widget.header,
          AppSegmented<TxnType>(
            segments: {TxnType.sale: s.sale, TxnType.expense: s.expense},
            selected: _type,
            onChanged: (v) => setState(() => _type = v),
          ),
          const SizedBox(height: 16),
          if (isStockSale) ...[
            if (products.isEmpty)
              _EmptyStockPrompt(
                onAddProduct: _openAddProduct,
                onSwitchManual: () => setState(() => _manualSale = true),
              )
            else ...[
              Row(
                children: [
                  Expanded(
                    child: Text(s.selectSoldItems, style: tt.titleMedium),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: _openAddProduct,
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(s.newItem),
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: AngkorTheme.textSecondary,
                  ),
                  onPressed: () => setState(() => _manualSale = true),
                  child: Text(s.manualAmount),
                ),
              ),
              if (products.length > 4) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: s.searchProducts,
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () {
                              _search.clear();
                              setState(() {});
                            },
                          ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              if (filteredProducts.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    s.noMatchingProducts,
                    style: tt.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    color: AngkorTheme.lightGray,
                    borderRadius:
                        BorderRadius.circular(AngkorTheme.radiusLarge),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < filteredProducts.length; i++) ...[
                        if (i > 0) const Divider(indent: 72),
                        _StockSaleProductRow(
                          product: filteredProducts[i],
                          quantity: _cart[filteredProducts[i].id] ?? 0,
                          onChanged: (q) => _setQty(filteredProducts[i], q),
                        ),
                      ],
                    ],
                  ),
                ),
              if (cartItems.isNotEmpty) ...[
                const SizedBox(height: 14),
                _CartTotalCard(
                  items: cartItems,
                  totalCents: totalCents,
                  currency: _currency,
                  khrPerUsd: rate,
                  onCurrencyChanged: (c) => setState(() => _currency = c),
                ),
              ],
              const SizedBox(height: 14),
              TextFormField(
                controller: _note,
                maxLength: 120,
                decoration: InputDecoration(
                    labelText: '${s.note} (${s.optional})', counterText: ''),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_outlined),
                title: Text(s.date),
                subtitle: Text(s.dayLabel(_date, context.store.now())),
                trailing: const Icon(Icons.chevron_right),
                onTap: _pickDate,
              ),
            ],
          ] else ...[
            if (_type == TxnType.sale && _manualSale) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  onPressed: () => setState(() => _manualSale = false),
                  icon: const Icon(Icons.inventory_2_outlined, size: 18),
                  label: Text(s.pickFromStock),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AmountField(
                    key: ValueKey(_currency),
                    controller: _amount,
                    label: s.amount,
                    currency: _currency,
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 112,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: AppSegmented<Currency>(
                      segments: const {Currency.usd: '\$', Currency.khr: '៛'},
                      selected: _currency,
                      onChanged: (v) => setState(() => _currency = v),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _note,
              maxLength: 120,
              decoration: InputDecoration(
                  labelText: '${s.note} (${s.optional})', counterText: ''),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_outlined),
              title: Text(s.date),
              subtitle: Text(s.dayLabel(_date, context.store.now())),
              trailing: const Icon(Icons.chevron_right),
              onTap: _pickDate,
            ),
            if (_type == TxnType.expense) ...[
              const Divider(),
              const SizedBox(height: 8),
              Text(s.receipt, style: tt.titleMedium),
              const SizedBox(height: 4),
              Text(s.receiptHelp, style: tt.bodySmall),
              const SizedBox(height: 8),
              if (receiptFile != null)
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius:
                          BorderRadius.circular(AngkorTheme.radiusMedium),
                      child: Image.file(
                        receiptFile,
                        height: 180,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox(height: 48),
                      ),
                    ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: IconButton.filled(
                        tooltip: s.removePhoto,
                        style: IconButton.styleFrom(
                            backgroundColor: AngkorTheme.dark),
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          Receipts.delete(_receipt);
                          setState(() => _receipt = null);
                        },
                      ),
                    ),
                  ],
                )
              else
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _picking ? null : () => _pickPhoto(true),
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: Text(s.takePhoto),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _picking ? null : () => _pickPhoto(false),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(s.fromGallery),
                    ),
                  ),
                ]),
            ],
          ],
        ],
      ),
    );
  }
}

class _EmptyStockPrompt extends StatelessWidget {
  const _EmptyStockPrompt({
    required this.onAddProduct,
    required this.onSwitchManual,
  });

  final VoidCallback onAddProduct;
  final VoidCallback onSwitchManual;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    return AppCard(
      color: AngkorTheme.lightGray,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(
            child: Icon(Icons.inventory_2_outlined,
                size: 38, color: AngkorTheme.gray),
          ),
          const SizedBox(height: 12),
          Text(s.needStockFirstTitle,
              style: tt.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(s.needStockFirstBody,
              style: tt.bodyMedium, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: onAddProduct,
            icon: const Icon(Icons.add),
            label: Text(s.addProduct),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: onSwitchManual,
            child: Text(s.manualAmount),
          ),
        ],
      ),
    );
  }
}

class _StockSaleProductRow extends StatelessWidget {
  const _StockSaleProductRow({
    required this.product,
    required this.quantity,
    required this.onChanged,
  });

  final Product product;
  final int quantity;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final canSell = product.stock > 0 && product.priceCents > 0;
    final selected = quantity > 0;

    return InkWell(
      onTap: canSell && quantity < product.stock
          ? () => onChanged(quantity + 1)
          : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(
          children: [
            ProductPhoto(file: product.photoFile, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    style: tt.titleMedium?.copyWith(
                      color: canSell
                          ? AngkorTheme.dark
                          : AngkorTheme.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${Money.usd(product.priceCents)} / ${product.unit} · ${product.stock > 0 ? s.stockLeft(product.stock, product.unit) : s.outOfStock}',
                    style: tt.bodySmall?.copyWith(
                      color: product.stock <= 0
                          ? AngkorTheme.error
                          : AngkorTheme.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (!canSell)
              Text(s.outOfStock,
                  style: tt.labelSmall?.copyWith(color: AngkorTheme.error))
            else if (!selected)
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: AngkorTheme.white,
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: () => onChanged(1),
                child: const Icon(Icons.add, size: 18),
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: AngkorTheme.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AngkorTheme.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          borderRadius: const BorderRadius.horizontal(
                              left: Radius.circular(10)),
                          onTap: () => onChanged(quantity - 1),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            child: Icon(Icons.remove, size: 16),
                          ),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 26),
                          child: Text(
                            '$quantity',
                            textAlign: TextAlign.center,
                            style: tt.titleSmall,
                          ),
                        ),
                        InkWell(
                          borderRadius: const BorderRadius.horizontal(
                              right: Radius.circular(10)),
                          onTap: quantity < product.stock
                              ? () => onChanged(quantity + 1)
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            child: Icon(
                              Icons.add,
                              size: 16,
                              color: quantity < product.stock
                                  ? AngkorTheme.dark
                                  : AngkorTheme.gray,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    Money.usd(product.priceCents * quantity),
                    style: tt.bodySmall?.copyWith(
                      color: AngkorTheme.success,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _CartTotalCard extends StatelessWidget {
  const _CartTotalCard({
    required this.items,
    required this.totalCents,
    required this.currency,
    required this.khrPerUsd,
    required this.onCurrencyChanged,
  });

  final List<(Product, int)> items;
  final int totalCents;
  final Currency currency;
  final int khrPerUsd;
  final ValueChanged<Currency> onCurrencyChanged;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final khrTotal = Money.centsToKhr(totalCents, khrPerUsd);
    final primaryTotal =
        currency == Currency.khr ? Money.khr(khrTotal) : Money.usd(totalCents);
    final secondaryTotal =
        currency == Currency.khr ? Money.usd(totalCents) : Money.khr(khrTotal);

    return AppCard(
      color: AngkorTheme.lightGray,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(s.soldItems, style: tt.titleSmall),
              ),
              SizedBox(
                width: 100,
                child: AppSegmented<Currency>(
                  segments: const {Currency.usd: '\$', Currency.khr: '៛'},
                  selected: currency,
                  onChanged: onCurrencyChanged,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final (p, q) in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${p.name} × $q ${p.unit}',
                      style: tt.bodyMedium?.copyWith(color: AngkorTheme.dark),
                    ),
                  ),
                  Text(
                    Money.usd(p.priceCents * q),
                    style: tt.titleSmall,
                  ),
                ],
              ),
            ),
          const Divider(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text(s.total, style: tt.titleLarge)),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    primaryTotal,
                    style: tt.headlineSmall?.copyWith(
                      color: AngkorTheme.success,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text('≈ $secondaryTotal', style: tt.bodySmall),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
