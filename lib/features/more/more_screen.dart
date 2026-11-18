import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/constants/developer_profile.dart';
import '../../core/money.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import 'ai_settings_screen.dart';
import 'plans_screen.dart';
import 'shop_info_screen.dart';

/// Edits the shop name. Used by Settings and the Options launcher.
Future<void> editBusinessName(BuildContext context) async {
  final s = context.sRead;
  final store = context.storeRead;
  final value = await _textDialog(
    context,
    title: s.businessName,
    initial: store.settings.businessName,
    validator: (v) => v.trim().isEmpty ? s.required : null,
  );
  if (value != null) store.updateSettings(businessName: value);
}

/// Edits riel per dollar. Used by Settings and the Options launcher.
Future<void> editExchangeRate(BuildContext context) async {
  final s = context.sRead;
  final store = context.storeRead;
  final value = await _textDialog(
    context,
    title: s.exchangeRate,
    label: s.rielPerDollar,
    helper: s.exchangeRateHelp,
    initial: '${store.settings.khrPerUsd}',
    number: true,
    validator: (v) {
      final n = CountField.parse(v);
      return n == null || n < 1000 || n > 10000 ? s.invalidNumber : null;
    },
  );
  if (value != null) {
    store.updateSettings(khrPerUsd: CountField.parse(value));
  }
}

/// Shop settings, laid out like iOS Settings. Everyday tools live in the
/// Options launcher, so this page stays short.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  void _push(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final settings = store.settings;

    return LargeTitleScaffold(
      title: s.settingsTitle,
      children: [
        GroupSection(
          header: s.businessSection,
          dividerIndent: 56,
          children: [
            RowTile(
              icon: Icons.storefront_outlined,
              title: s.businessName,
              value: settings.businessName,
              onTap: () => editBusinessName(context),
            ),
            RowTile(
              icon: Icons.badge_outlined,
              title: s.shopInfoTitle,
              subtitle: settings.ownerNotes.isNotEmpty
                  ? settings.ownerNotes
                  : s.shopInfoSubtitle,
              onTap: () => _push(context, const ShopInfoScreen()),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(children: [
                const Icon(Icons.translate),
                const SizedBox(width: 16),
                Expanded(child: Text(s.language, style: tt.bodyLarge)),
                SizedBox(
                  width: 132,
                  child: AppSegmented<String>(
                    segments: const {'km': 'ខ្មែរ', 'en': 'EN'},
                    selected: settings.languageCode,
                    onChanged: (v) => store.updateSettings(languageCode: v),
                  ),
                ),
              ]),
            ),
            RowTile(
              icon: Icons.currency_exchange,
              title: s.exchangeRate,
              value: '\$1 = ${Money.khr(settings.khrPerUsd)}',
              onTap: () => editExchangeRate(context),
            ),
          ],
        ),
        const SizedBox(height: 28),
        GroupSection(
          header: s.toolsSection,
          dividerIndent: 56,
          children: [
            RowTile(
              icon: Icons.auto_awesome_outlined,
              title: s.aiSettingsTitle,
              subtitle: s.aiSettingsSubtitle,
              onTap: () => _push(context, const AiSettingsScreen()),
            ),
            RowTile(
              icon: Icons.workspace_premium_outlined,
              title: s.plans,
              value: s.planName(settings.plan),
              onTap: () => _push(context, const PlansScreen()),
            ),
          ],
        ),
        const SizedBox(height: 28),
        GroupSection(
          header: s.dataSection,
          footer: s.dataStaysOnPhone,
          dividerIndent: 56,
          children: [
            RowTile(
              icon: Icons.dataset_outlined,
              title: s.loadSample,
              showChevron: false,
              onTap: () async {
                final navigator = Navigator.of(context);
                final ok = await confirmAction(context,
                    title: s.loadSample,
                    body: s.loadSampleWarn,
                    confirmLabel: s.continueLabel,
                    destructive: false);
                if (!ok) return;
                store.loadSampleData();
                navigator.pop();
              },
            ),
            RowTile(
              icon: Icons.delete_outline,
              title: s.resetAll,
              destructive: true,
              onTap: () async {
                final navigator = Navigator.of(context);
                final ok = await confirmAction(context,
                    title: s.resetAll,
                    body: '${s.resetWarn}\n${s.cannotUndo}',
                    confirmLabel: s.delete);
                if (!ok) return;
                navigator.pop();
                store.resetAll();
              },
            ),
          ],
        ),
        const SizedBox(height: 40),
        const Center(child: AngkorLogo(size: 44)),
        const SizedBox(height: 8),
        Center(child: Text('v1.0.0', style: tt.bodySmall)),
        const SizedBox(height: 4),
        Center(
          child: Text(
            'Developed by ${DeveloperProfile.displayName} • ${DeveloperProfile.role}',
            style: tt.bodySmall?.copyWith(color: AngkorTheme.gray, fontSize: 11),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}

Future<String?> _textDialog(
  BuildContext context, {
  required String title,
  required String initial,
  String? label,
  String? helper,
  bool number = false,
  String? Function(String)? validator,
}) {
  final s = context.sRead;
  final controller = TextEditingController(text: initial);
  final form = GlobalKey<FormState>();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Form(
        key: form,
        child: TextFormField(
          controller: controller,
          autofocus: true,
          keyboardType: number ? TextInputType.number : TextInputType.text,
          decoration: InputDecoration(
              labelText: label, helperText: helper, helperMaxLines: 2),
          validator: (v) => validator?.call(v ?? ''),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: Text(s.cancel)),
        TextButton(
          onPressed: () {
            if (form.currentState!.validate()) {
              Navigator.pop(ctx, controller.text.trim());
            }
          },
          child: Text(s.save),
        ),
      ],
    ),
  );
  // The controller is not disposed here on purpose: the dialog's closing
  // animation still uses it. It has no listeners, so GC frees it.
}
