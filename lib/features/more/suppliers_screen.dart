import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_scope.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';

/// Supplier contacts: who supplies what, one tap to call.
class SuppliersScreen extends StatelessWidget {
  const SuppliersScreen({super.key});

  void _edit(BuildContext context, [Supplier? supplier]) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _SupplierSheet(supplier: supplier),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final suppliers = store.suppliers;
    return LargeTitleScaffold(
      title: s.suppliers,
      actions: [
        IconButton(
          tooltip: s.addSupplier,
          icon: const Icon(LucideIcons.plus, size: 20),
          onPressed: () => _edit(context),
        ),
      ],
      children: [
        if (suppliers.isEmpty)
          EmptyState(
            icon: LucideIcons.truck,
            title: s.noSuppliers,
            body: s.noSuppliersBody,
            actionLabel: s.addSupplier,
            onAction: () => _edit(context),
          )
        else
          GroupSection(
            children: [
              for (final x in suppliers)
                InkWell(
                  onTap: () => _edit(context, x),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(x.name, style: tt.titleMedium),
                              if (x.supplies.isNotEmpty)
                                Text(x.supplies, style: tt.bodySmall),
                              if (x.phone.isNotEmpty)
                                Text(x.phone, style: tt.bodySmall),
                            ],
                          ),
                        ),
                        if (x.phone.isNotEmpty)
                          IconButton(
                            tooltip: s.call,
                            icon: const Icon(LucideIcons.phone, size: 20),
                            onPressed: () =>
                                launchUrl(Uri(scheme: 'tel', path: x.phone)),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _SupplierSheet extends StatefulWidget {
  const _SupplierSheet({this.supplier});
  final Supplier? supplier;

  @override
  State<_SupplierSheet> createState() => _SupplierSheetState();
}

class _SupplierSheetState extends State<_SupplierSheet> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.supplier?.name ?? '');
  late final _phone =
      TextEditingController(text: widget.supplier?.phone ?? '');
  late final _supplies =
      TextEditingController(text: widget.supplier?.supplies ?? '');

  @override
  void dispose() {
    for (final c in [_name, _phone, _supplies]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    context.storeRead.saveSupplier(
      id: widget.supplier?.id,
      name: _name.text,
      phone: _phone.text,
      supplies: _supplies.text,
    );
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final s = context.sRead;
    final store = context.storeRead;
    final navigator = Navigator.of(context);
    final ok = await confirmAction(
      context,
      title: s.delete,
      body: '${widget.supplier!.name}\n${s.cannotUndo}',
      confirmLabel: s.delete,
    );
    if (!ok) return;
    store.deleteSupplier(widget.supplier!.id);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final isNew = widget.supplier == null;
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
                isNew ? s.addSupplier : s.editSupplier,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                autofocus: isNew,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: s.supplierName),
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
              const SizedBox(height: 12),
              TextFormField(
                controller: _supplies,
                decoration:
                    InputDecoration(labelText: '${s.supplies} (${s.optional})'),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 52,
                child: ElevatedButton(onPressed: _save, child: Text(s.save)),
              ),
              if (!isNew) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: AngkorTheme.error,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _delete,
                  icon: const Icon(LucideIcons.trash2, size: 20),
                  label: Text(s.delete),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
