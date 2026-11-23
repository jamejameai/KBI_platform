import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/motion.dart';
import '../../data/models.dart';
import '../../logic/insights.dart';

/// Customer debts: who owes money, how much, and payment history.
class DebtsScreen extends StatelessWidget {
  const DebtsScreen({super.key});

  void _add(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => const _CustomerFormSheet(),
      );

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final total = Insights.totalOwed(store.customers);
    final customers = [...store.customers]..sort((a, b) {
        final c = b.balanceCents.compareTo(a.balanceCents);
        return c != 0 ? c : a.name.compareTo(b.name);
      });

    return LargeTitleScaffold(
      title: s.debtsTitle,
      actions: [
        IconButton(
          tooltip: s.addCustomer,
          icon: const Icon(LucideIcons.userPlus, size: 20),
          onPressed: () => _add(context),
        ),
      ],
      children: [
        Container(
          decoration: BoxDecoration(
            color: AngkorTheme.dark,
            borderRadius: BorderRadius.circular(AngkorTheme.radiusXL),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              const Positioned(
                right: -12,
                bottom: -6,
                child: AngkorTempleSilhouette(
                  width: 196,
                  opacity: 0.18,
                  tint: AngkorTheme.white,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.totalOwed,
                      style: tt.bodyMedium?.copyWith(
                        color: AngkorTheme.white.withValues(alpha: 0.72),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      Money.usd(total),
                      style:
                          tt.displayLarge?.copyWith(color: AngkorTheme.white),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s.debtorsCount(Insights.debtors(store.customers).length),
                      style: tt.bodySmall?.copyWith(
                        color: AngkorTheme.white.withValues(alpha: 0.68),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (customers.isEmpty)
          EmptyState(
            icon: LucideIcons.users,
            title: s.noDebts,
            body: s.noDebtsBody,
            actionLabel: s.addCustomer,
            onAction: () => _add(context),
          )
        else ...[
          const SizedBox(height: 20),
          GroupSection(
            dividerIndent: 72,
            children: [
              for (final c in customers)
                ListTile(
                  minVerticalPadding: 12,
                  leading: CircleAvatar(
                    backgroundColor: AngkorTheme.lightGray,
                    foregroundColor: AngkorTheme.dark,
                    child: Text(
                      c.name.trim().characters.firstOrNull?.toUpperCase() ??
                          '?',
                      style: tt.titleMedium,
                    ),
                  ),
                  title: Text(c.name, style: tt.titleMedium),
                  subtitle: Text(
                    c.lastActivity == null
                        ? c.phone
                        : s.dayLabel(c.lastActivity!, store.now()),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: c.balanceCents > 0
                            ? [
                                Text(
                                  Money.usd(c.balanceCents),
                                  style: tt.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(s.owes, style: tt.bodySmall),
                              ]
                            : [Text(s.paidUp, style: tt.bodySmall)],
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        LucideIcons.chevronRight,
                        color: AngkorTheme.gray,
                        size: 20,
                      ),
                    ],
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CustomerScreen(customerId: c.id),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Add a new customer, or edit an existing one's name/phone.
class _CustomerFormSheet extends StatefulWidget {
  const _CustomerFormSheet({this.customer});
  final Customer? customer;

  @override
  State<_CustomerFormSheet> createState() => _CustomerFormSheetState();
}

class _CustomerFormSheetState extends State<_CustomerFormSheet> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.customer?.name ?? '');
  late final _phone =
      TextEditingController(text: widget.customer?.phone ?? '');
  final _debt = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    for (final c in [_name, _phone, _debt, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final store = context.storeRead;
    final c = widget.customer;
    if (c == null) {
      store.addCustomer(
        name: _name.text,
        phone: _phone.text,
        initialDebtCents: _debt.text.trim().isEmpty
            ? 0
            : Money.parseMinor(_debt.text, Currency.usd)!,
        note: _note.text,
      );
    } else {
      store.updateCustomer(c.id, name: _name.text, phone: _phone.text);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final isNew = widget.customer == null;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isNew ? s.addCustomer : s.editCustomer,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                autofocus: isNew,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: s.customerName),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? s.required : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration:
                    InputDecoration(labelText: '${s.phone} (${s.optional})'),
              ),
              if (isNew) ...[
                const SizedBox(height: 12),
                AmountField(
                  controller: _debt,
                  label: s.firstDebt,
                  allowEmpty: true,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _note,
                  decoration:
                      InputDecoration(labelText: '${s.note} (${s.optional})'),
                ),
              ],
              const SizedBox(height: 20),
              ElevatedButton(onPressed: _save, child: Text(s.save)),
            ],
          ),
        ),
      ),
    );
  }
}

/// One customer's balance and history.
class CustomerScreen extends StatelessWidget {
  const CustomerScreen({super.key, required this.customerId});
  final String customerId;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final c = store.customerById(customerId);
    if (c == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final entries = [...c.entries]..sort((a, b) => b.date.compareTo(a.date));

    return Scaffold(
      appBar: AppBar(
        title: Text(c.name),
        centerTitle: true,
        actions: [
          if (c.phone.isNotEmpty)
            IconButton(
              tooltip: s.call,
              icon: const Icon(LucideIcons.phone, size: 20),
              onPressed: () => launchUrl(Uri(scheme: 'tel', path: c.phone)),
            ),
          PopupMenuButton<String>(
            tooltip: s.more,
            icon: const Icon(LucideIcons.ellipsis, size: 20),
            onSelected: (v) async {
              if (v == 'edit') {
                await showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (_) => _CustomerFormSheet(customer: c),
                );
              } else if (v == 'delete') {
                final navigator = Navigator.of(context);
                final storeRead = context.storeRead;
                final ok = await confirmAction(
                  context,
                  title: s.deleteCustomer,
                  body: '${c.name}\n${s.cannotUndo}',
                  confirmLabel: s.delete,
                );
                if (ok) {
                  navigator.pop();
                  storeRead.deleteCustomer(c.id);
                }
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: Text(s.edit)),
              PopupMenuItem(
                value: 'delete',
                child: Text(
                  s.deleteCustomer,
                  style: const TextStyle(color: AngkorTheme.error),
                ),
              ),
            ],
          ),
        ],
      ),
      body: ScreenBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            AppCard(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.balanceCents > 0 ? s.owes : s.paidUp,
                    style: tt.bodyMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    Money.usd(c.balanceCents > 0 ? c.balanceCents : 0),
                    style: tt.displayLarge,
                  ),
                  if (c.phone.isNotEmpty) Text(c.phone, style: tt.bodySmall),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _entry(context, c, isPayment: false),
                    child: Text(s.addDebt),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: c.balanceCents > 0
                        ? () => _entry(context, c, isPayment: true)
                        : null,
                    child: Text(s.receivePayment),
                  ),
                ),
              ],
            ),
            if (entries.isNotEmpty) ...[
              SectionTitle(s.history),
              GroupSection(
                children: [
                  for (final e in entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  e.note.isEmpty
                                      ? (e.isPayment ? s.paid : s.borrowed)
                                      : e.note,
                                  style: tt.titleMedium,
                                ),
                                Text(
                                  '${e.isPayment ? s.paid : s.borrowed} · ${s.shortDate(e.date)}',
                                  style: tt.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${e.isPayment ? '−' : '+'}${Money.usd(e.amountCents)}',
                            style: tt.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: e.isPayment
                                  ? AngkorTheme.success
                                  : AngkorTheme.dark,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _entry(
    BuildContext context,
    Customer c, {
    required bool isPayment,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _DebtEntrySheet(customer: c, isPayment: isPayment),
    );
  }
}

class _DebtEntrySheet extends StatefulWidget {
  const _DebtEntrySheet({required this.customer, required this.isPayment});
  final Customer customer;
  final bool isPayment;

  @override
  State<_DebtEntrySheet> createState() => _DebtEntrySheetState();
}

class _DebtEntrySheetState extends State<_DebtEntrySheet> {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: widget.isPayment ? Money.toInput(widget.customer.balanceCents) : '',
  );
  final _note = TextEditingController();
  bool _asSale = true;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    context.storeRead.addDebtEntry(
      widget.customer.id,
      amountCents: Money.parseMinor(_amount.text, Currency.usd)!,
      isPayment: widget.isPayment,
      note: _note.text,
      recordAsSale: widget.isPayment && _asSale,
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final balance = widget.customer.balanceCents;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${widget.isPayment ? s.receivePayment : s.addDebt} · ${widget.customer.name}',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              AmountField(
                controller: _amount,
                label: s.amount,
                autofocus: true,
                helper: widget.isPayment
                    ? '${s.owes}: ${Money.usd(balance)}'
                    : null,
                extraValidator: (minor) => widget.isPayment && minor > balance
                    ? s.paymentTooBig
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _note,
                decoration:
                    InputDecoration(labelText: '${s.note} (${s.optional})'),
              ),
              if (widget.isPayment) ...[
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _asSale,
                  activeTrackColor: AngkorTheme.dark,
                  onChanged: (v) => setState(() => _asSale = v),
                  title: Text(s.recordAsSale),
                  subtitle: Text(s.recordAsSaleHelp),
                ),
              ],
              const SizedBox(height: 20),
              ElevatedButton(onPressed: _save, child: Text(s.save)),
            ],
          ),
        ),
      ),
    );
  }
}
