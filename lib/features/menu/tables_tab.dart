import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_scope.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../menu/menu_models.dart';
import '../../menu/menu_strings.dart';
import '../../menu/order_engine.dart';
import '../../menu/remote/menu_remote.dart';
import '../../menu/wifi_menu_server.dart';
import 'menu_screen.dart';
import 'menu_widgets.dart';
import 'order_menu_screen.dart';

/// Tables and their QR codes.
class TablesTab extends StatelessWidget {
  const TablesTab({super.key});

  static Future<void> addTables(BuildContext context) async {
    final r = await showDialog<(String, int)>(
      context: context,
      builder: (_) => _AddTablesDialog(ms: context.msRead),
    );
    if (r == null || !context.mounted) return;
    context.menuRead.addTables(r.$2, prefix: r.$1);
  }

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    final store = context.menu;
    final tables = store.tables;

    if (tables.isEmpty) {
      return EmptyState(
        icon: Icons.table_restaurant_outlined,
        title: ms.emptyTablesTitle,
        body: ms.emptyTablesBody,
        actionLabel: ms.addTables,
        onAction: () => addTables(context),
      );
    }

    final busy = {
      for (final o in store.openOrders)
        if (o.tableId != null) o.tableId!,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const QrOrderingStatus(),
        const SizedBox(height: 16),
        GroupSection(
          dividerIndent: 56,
          children: [
            for (final t in tables)
              RowTile(
                icon: Icons.table_restaurant_outlined,
                title: ms.table(t.name),
                subtitle: t.area.isEmpty ? null : t.area,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!t.active)
                      Tag(ms.inactive, textColor: AngkorTheme.textSecondary),
                    if (busy.contains(t.id)) ...[
                      if (!t.active) const SizedBox(width: 6),
                      Tag(ms.tabOrders),
                    ],
                    const SizedBox(width: 6),
                    const Icon(Icons.qr_code_2, color: AngkorTheme.gray),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.chevron_right,
                      color: AngkorTheme.gray,
                      size: 22,
                    ),
                  ],
                ),
                onTap: () => showMenuSheet(context, TableSheet(tableId: t.id)),
              ),
          ],
        ),
      ],
    );
  }
}

/// Whether customers can scan a table QR code and order, in plain words,
/// with the one action that fixes it when they can't.
class QrOrderingStatus extends StatelessWidget {
  const QrOrderingStatus({super.key, this.onWhite = false});
  final bool onWhite;

  void _retry(BuildContext context) {
    final business = context.storeRead;
    WifiMenuServer.shared.start(
      context.menuRead,
      () => (
        name: business.settings.businessName,
        khrPerUsd: business.settings.khrPerUsd,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    final store = context.menu;
    final server = WifiMenuServer.shared;
    return ListenableBuilder(
      listenable: server,
      builder: (context, _) {
        final hosted = RemoteConfig.enabled;
        final ready = store.qrReady;
        final starting = !hosted && server.status == WifiMenuStatus.starting;
        final failed = !hosted && server.status == WifiMenuStatus.failed;
        final (icon, title, body) = ready
            ? (
                Icons.wifi_rounded,
                ms.qrOnTitle,
                hosted ? ms.qrOnHostedBody : ms.qrOnBody,
              )
            : hosted
            ? (Icons.cloud_off_outlined, ms.qrNotSetUpTitle, ms.qrNotSetUpBody)
            : starting
            ? (Icons.wifi_find_rounded, ms.qrStarting, null)
            : failed
            ? (Icons.error_outline, ms.qrFailedTitle, ms.qrFailedBody)
            : (Icons.wifi_off_rounded, ms.qrNoWifiTitle, ms.qrNoWifiBody);
        final tt = Theme.of(context).textTheme;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: AppCard(
            key: ValueKey(title),
            color: onWhite ? AngkorTheme.lightGray : AngkorTheme.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (starting)
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      Icon(
                        icon,
                        size: 20,
                        color: ready ? AngkorTheme.success : AngkorTheme.dark,
                      ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(title, style: tt.titleMedium)),
                  ],
                ),
                if (body != null) ...[
                  const SizedBox(height: 6),
                  Text(body, style: tt.bodyMedium),
                ],
                if (ready && !hosted) ...[
                  const SizedBox(height: 6),
                  Text(
                    ms.qrPrintTip,
                    style: tt.bodySmall?.copyWith(
                      color: AngkorTheme.textSecondary,
                    ),
                  ),
                ],
                if (!ready && !starting) ...[
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: hosted
                          ? () => showMenuSheet(
                              context,
                              const MenuSettingsSheet(),
                            )
                          : () => _retry(context),
                      child: Text(hosted ? ms.onlineOrdering : ms.retry),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// One table: QR code, name, area, on/off, new code, delete, take order.
class TableSheet extends StatelessWidget {
  const TableSheet({super.key, required this.tableId});
  final String tableId;

  Future<void> _rename(BuildContext context, DiningTable t) async {
    final ms = context.msRead;
    final r = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _EditTableDialog(table: t, ms: ms),
    );
    if (r == null || !context.mounted) return;
    context.menuRead.updateTable(t.id, name: r.$1, area: r.$2);
  }

  Future<void> _regenerate(BuildContext context, DiningTable t) async {
    final ms = context.msRead;
    final ok = await confirmAction(
      context,
      title: ms.newQr,
      body: ms.newQrBody,
      confirmLabel: ms.newQr,
    );
    if (!ok || !context.mounted) return;
    context.menuRead.regenerateToken(t.id);
    showSnack(context, ms.newQrDone);
  }

  Future<void> _delete(BuildContext context, DiningTable t) async {
    final s = context.sRead;
    final ms = context.msRead;
    final ok = await confirmAction(
      context,
      title: s.confirmDelete,
      body: '${ms.table(t.name)}. ${ms.newQrBody}',
      confirmLabel: s.delete,
    );
    if (!ok || !context.mounted) return;
    context.menuRead.deleteTable(t.id);
    Navigator.pop(context);
  }

  Future<void> _openQr(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final sync = context.syncRead;
    if (sync != null && sync.signedIn && !sync.menuPublished) {
      await sync.publishNow();
    }
    var launched = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
    if (!launched) {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    if (!launched && context.mounted) {
      showSnack(context, context.msRead.qrOpenFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final store = context.menu;
    final t = store.tableById(tableId);
    if (t == null) return const SizedBox.shrink();
    final url = OrderEngine.tableUrl(store.linkSettings, t);

    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Row(
          children: [
            Expanded(child: Text(ms.table(t.name), style: tt.headlineSmall)),
            IconButton(
              tooltip: ms.rename,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _rename(context, t),
            ),
          ],
        ),
        if (t.area.isNotEmpty) Text(t.area, style: tt.bodyMedium),
        const SizedBox(height: 16),
        if (url == null)
          const QrOrderingStatus(onWhite: true)
        else
          Column(
            children: [
              Semantics(
                button: true,
                label: '${ms.qrCode} ${ms.table(t.name)}',
                child: Material(
                  color: AngkorTheme.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      AngkorTheme.radiusLarge,
                    ),
                    side: const BorderSide(color: AngkorTheme.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _openQr(context, url),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                      child: Column(
                        children: [
                          QrImageView(
                            data: url,
                            size: 210,
                            backgroundColor: AngkorTheme.white,
                            eyeStyle: const QrEyeStyle(
                              eyeShape: QrEyeShape.square,
                              color: AngkorTheme.dark,
                            ),
                            dataModuleStyle: const QrDataModuleStyle(
                              dataModuleShape: QrDataModuleShape.square,
                              color: AngkorTheme.dark,
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (context.store.settings.businessName.isNotEmpty)
                            Text(
                              context.store.settings.businessName,
                              style: tt.titleMedium,
                            ),
                          Text(ms.table(t.name), style: tt.headlineSmall),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.open_in_new_rounded,
                                size: 16,
                                color: AngkorTheme.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                ms.openQrMenu,
                                style: tt.labelLarge?.copyWith(
                                  color: AngkorTheme.dark,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                ms.tapQrToTest,
                style: tt.bodySmall?.copyWith(color: AngkorTheme.textSecondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _openQr(context, url),
                      icon: const Icon(
                        Icons.open_in_browser_outlined,
                        size: 18,
                      ),
                      label: Text(ms.openQrMenu),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: url));
                      if (context.mounted) showSnack(context, ms.linkCopied);
                    },
                    icon: const Icon(Icons.copy, size: 18),
                    label: Text(ms.copyLink),
                  ),
                ],
              ),
            ],
          ),
        const SizedBox(height: 8),
        ElevatedButton.icon(
          onPressed: t.active && store.hasMenu
              ? () {
                  Navigator.pop(context);
                  pushMenuPage(
                    context,
                    OrderMenuScreen(mode: OrderMenuMode.staff, tableId: t.id),
                    fullscreenDialog: true,
                  );
                }
              : null,
          icon: const Icon(Icons.add),
          label: Text(ms.newOrder),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(ms.active),
          value: t.active,
          onChanged: (v) => store.updateTable(t.id, active: v),
        ),
        const Divider(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.autorenew),
          title: Text(ms.newQr),
          subtitle: Text(ms.newQrBody),
          onTap: () => _regenerate(context, t),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.delete_outline, color: AngkorTheme.error),
          title: Text(
            s.delete,
            style: const TextStyle(color: AngkorTheme.error),
          ),
          onTap: () => _delete(context, t),
        ),
      ],
    );
  }
}

class _AddTablesDialog extends StatefulWidget {
  const _AddTablesDialog({required this.ms});
  final MS ms;

  @override
  State<_AddTablesDialog> createState() => _AddTablesDialogState();
}

class _AddTablesDialogState extends State<_AddTablesDialog> {
  final _form = GlobalKey<FormState>();
  // Empty by default: tables are shown as "Table 1", so a "Table" prefix
  // would read "Table Table 1".
  final _prefix = TextEditingController();
  final _count = TextEditingController(text: '1');

  @override
  void dispose() {
    _prefix.dispose();
    _count.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ms = widget.ms;
    final s = context.s;
    return AlertDialog(
      title: Text(ms.addTables),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _prefix,
              decoration: InputDecoration(
                labelText: ms.tablePrefix,
                hintText: ms.areaHint,
                helperText: s.optional,
              ),
            ),
            const SizedBox(height: 12),
            CountField(
              controller: _count,
              label: ms.howMany,
              min: 1,
              autofocus: true,
              extraValidator: (n) => n > 100 ? s.invalidNumber : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        TextButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(context, (
              _prefix.text,
              CountField.parse(_count.text)!,
            ));
          },
          child: Text(s.add),
        ),
      ],
    );
  }
}

class _EditTableDialog extends StatefulWidget {
  const _EditTableDialog({required this.table, required this.ms});
  final DiningTable table;
  final MS ms;

  @override
  State<_EditTableDialog> createState() => _EditTableDialogState();
}

class _EditTableDialogState extends State<_EditTableDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.table.name);
  late final _area = TextEditingController(text: widget.table.area);

  @override
  void dispose() {
    _name.dispose();
    _area.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ms = widget.ms;
    final s = context.s;
    return AlertDialog(
      title: Text(ms.rename),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _name,
              autofocus: true,
              decoration: InputDecoration(labelText: ms.tableName),
              validator: (v) => (v ?? '').trim().isEmpty ? s.required : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _area,
              decoration: InputDecoration(
                labelText: ms.area,
                hintText: ms.areaHint,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        TextButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(context, (_name.text, _area.text));
          },
          child: Text(s.save),
        ),
      ],
    );
  }
}
