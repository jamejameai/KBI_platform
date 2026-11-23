import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app_scope.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../menu/menu_store.dart';
import '../../menu/menu_strings.dart';
import '../../menu/menu_sync.dart';
import '../../menu/order_engine.dart';
import '../../menu/remote/http_menu_remote.dart';
import '../../menu/remote/menu_remote.dart';
import '../../menu/remote/supabase_menu_remote.dart';
import 'kitchen_screen.dart';
import 'menu_tab.dart';
import 'menu_widgets.dart';
import 'order_menu_screen.dart';
import 'orders_tab.dart';
import 'tables_tab.dart';

/// Entry point of the Digital Menu: orders, menu builder and tables.
class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key, this.storeOverride, this.syncOverride});

  /// For tests; the app uses [MenuStore.shared].
  final MenuStore? storeOverride;

  /// For tests; the app uses [MenuSync.shared].
  final MenuSync? syncOverride;

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  late Future<(MenuStore, MenuSync?)> _future = _load();

  Future<(MenuStore, MenuSync?)> _load() async {
    final store = widget.storeOverride ?? await MenuStore.shared();
    final sync =
        widget.syncOverride ??
        await MenuSync.shared(
          store,
          RemoteConfig.mysqlEnabled
              ? HttpMenuRemote.shared
              : SupabaseMenuRemote.shared,
          awaitResume: false,
        );
    return (store, sync);
  }

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    return FutureBuilder<(MenuStore, MenuSync?)>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(title: Text(ms.title)),
            body: EmptyState(
              icon: LucideIcons.circleAlert,
              title: ms.loadFailed,
              body: '${snap.error}',
              actionLabel: ms.retry,
              onAction: () => setState(() => _future = _load()),
            ),
          );
        }
        final data = snap.data;
        if (data == null) {
          return Scaffold(
            appBar: AppBar(title: Text(ms.title)),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        return MenuScope(
          store: data.$1,
          child: SyncScope(sync: data.$2, child: const _MenuHub()),
        );
      },
    );
  }
}

enum _Tab { orders, menu, tables }

class _MenuHub extends StatefulWidget {
  const _MenuHub();

  @override
  State<_MenuHub> createState() => _MenuHubState();
}

class _MenuHubState extends State<_MenuHub> {
  _Tab _tab = _Tab.orders;

  @override
  void initState() {
    super.initState();
    // Owners with no menu yet start on the menu builder.
    final store = context.menuRead;
    if (!store.hasMenu && store.orders.isEmpty) _tab = _Tab.menu;
    final sync = context.syncRead;
    if (sync != null) {
      if (sync.signedIn) {
        sync.refresh();
      } else if (sync.remote.isSignedIn) {
        sync.resume();
      }
    }
  }

  void _newOrder() {
    final ms = context.msRead;
    if (!context.menuRead.hasMenu) {
      showSnack(context, ms.emptyCustomerMenu);
      return;
    }
    pushMenuPage(
      context,
      const OrderMenuScreen(mode: OrderMenuMode.staff),
      fullscreenDialog: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    final store = context.menu;
    final sync = context.sync;
    if (sync != null) {
      sync.shopNameHint = context.store.settings.businessName;
    }
    final newCount = store.newOrderCount;

    return LargeTitleScaffold(
      title: ms.title,
      bottomPadding: 112,
      actions: [
        IconButton(
          tooltip: ms.kitchen,
          icon: const Icon(LucideIcons.chefHat, size: 20),
          onPressed: () => pushMenuPage(context, const KitchenScreen()),
        ),
        IconButton(
          tooltip: ms.preview,
          icon: const Icon(LucideIcons.eye, size: 20),
          onPressed: () => pushMenuPage(
            context,
            const OrderMenuScreen(mode: OrderMenuMode.preview),
            fullscreenDialog: true,
          ),
        ),
        IconButton(
          tooltip: ms.settings,
          icon: const Icon(LucideIcons.slidersHorizontal, size: 20),
          onPressed: () => showMenuSheet(context, const MenuSettingsSheet()),
        ),
      ],
      floatingActionButton: switch (_tab) {
        _Tab.orders => FloatingActionButton.extended(
          heroTag: 'menu-fab',
          onPressed: _newOrder,
          icon: const Icon(LucideIcons.plus, size: 20),
          label: Text(ms.newOrder),
        ),
        _Tab.menu =>
          store.categories.isEmpty
              ? null
              : FloatingActionButton.extended(
                  heroTag: 'menu-fab',
                  onPressed: () => MenuTab.addItem(context),
                  icon: const Icon(LucideIcons.plus, size: 20),
                  label: Text(ms.addItem),
                ),
        _Tab.tables =>
          store.tables.isEmpty
              ? null
              : FloatingActionButton.extended(
                  heroTag: 'menu-fab',
                  onPressed: () => TablesTab.addTables(context),
                  icon: const Icon(LucideIcons.plus, size: 20),
                  label: Text(ms.addTable),
                ),
      },
      children: [
        AppSegmented<_Tab>(
          segments: {
            _Tab.orders: newCount > 0
                ? '${ms.tabOrders} ($newCount)'
                : ms.tabOrders,
            _Tab.menu: ms.tabMenu,
            _Tab.tables: ms.tabTables,
          },
          selected: _tab,
          onChanged: (v) => setState(() => _tab = v),
        ),
        if (!store.settings.orderingOpen) ...[
          const SizedBox(height: 12),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Icon(
                  LucideIcons.circlePause,
                  size: 20,
                  color: AngkorTheme.textSecondary,
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(ms.orderingPaused)),
                TextButton(
                  onPressed: () => store.setOrderingOpen(true),
                  child: Text(ms.resume),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        switch (_tab) {
          _Tab.orders => OrdersTab(onNewOrder: _newOrder),
          _Tab.menu => const MenuTab(),
          _Tab.tables => const TablesTab(),
        },
      ],
    );
  }
}

/// Ordering on/off and how customers reach the menu. On a normal build
/// that is this phone's own Wi-Fi menu — nothing to type. Builds pointed at
/// a hosted server also get the owner sign-in and webhook settings.
class MenuSettingsSheet extends StatefulWidget {
  const MenuSettingsSheet({super.key});

  @override
  State<MenuSettingsSheet> createState() => _MenuSettingsSheetState();
}

class _MenuSettingsSheetState extends State<MenuSettingsSheet> {
  late String _lastWebhookUrl = context.menuRead.settings.webhookUrl;
  late final _webhookController = TextEditingController(text: _lastWebhookUrl);

  final _email = TextEditingController();
  final _code = TextEditingController();
  bool _sending = false;
  bool _verifying = false;
  bool _codeSent = false;
  bool _devCodeFilled = false;
  bool _savingWebhook = false;
  bool _testingWebhook = false;
  String? _authError;

  @override
  void dispose() {
    _webhookController.dispose();
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _sendCode(MenuSync sync) async {
    final ms = context.msRead;
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      setState(() => _authError = ms.invalidEmail);
      return;
    }
    setState(() {
      _sending = true;
      _authError = null;
    });
    try {
      await sync.sendCode(email);
      if (mounted) {
        setState(() {
          _codeSent = true;
          // Local test servers hand back the code; fill it in for the user.
          final dev = sync.devCode;
          _devCodeFilled = dev != null;
          if (dev != null) _code.text = dev;
        });
      }
    } on RemoteError catch (e) {
      if (mounted) setState(() => _authError = ms.remoteError(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _verifyCode(MenuSync sync) async {
    final ms = context.msRead;
    final email = _email.text.trim();
    final code = _code.text.trim();
    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      setState(() => _authError = ms.invalidEmail);
      return;
    }
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _authError = ms.invalidCode);
      return;
    }
    sync.shopNameHint = context.storeRead.settings.businessName;
    setState(() {
      _verifying = true;
      _authError = null;
    });
    try {
      await sync.verifyCode(email, code);
      if (mounted) {
        _code.clear();
        _codeSent = false;
        FocusScope.of(context).unfocus();
      }
    } on RemoteError catch (e) {
      if (mounted) setState(() => _authError = ms.remoteError(e));
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _saveWebhook(MenuSync sync) async {
    final ms = context.msRead;
    final url = _webhookController.text.trim();
    if (url.isNotEmpty &&
        !url.startsWith('http://') &&
        !url.startsWith('https://')) {
      showSnack(context, ms.invalidWebhookUrl);
      return;
    }
    setState(() => _savingWebhook = true);
    try {
      await sync.setWebhookUrl(url);
      _lastWebhookUrl = url;
      if (mounted) {
        FocusScope.of(context).unfocus();
        showSnack(context, context.sRead.saved);
      }
    } catch (_) {
      if (mounted) showSnack(context, ms.unknownServerError);
    } finally {
      if (mounted) setState(() => _savingWebhook = false);
    }
  }

  Future<void> _testWebhook(MenuSync sync) async {
    final ms = context.msRead;
    final url = _webhookController.text.trim();
    if (url.isEmpty ||
        (!url.startsWith('http://') && !url.startsWith('https://'))) {
      showSnack(context, ms.invalidWebhookUrl);
      return;
    }
    setState(() => _testingWebhook = true);
    try {
      final res = await sync.testWebhook(url);
      if (mounted) {
        if (res['ok'] == true) {
          final msTime = res['durationMs'] ?? 0;
          showSnack(context, '${ms.webhookTestSuccess} (${msTime}ms)');
        } else {
          final err = res['error'] ?? 'HTTP ${res['status']}';
          showSnack(context, ms.webhookTestFailed(err.toString()));
        }
      }
    } catch (e) {
      if (mounted) showSnack(context, ms.webhookTestFailed(e.toString()));
    } finally {
      if (mounted) setState(() => _testingWebhook = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ms = context.ms;
    final s = context.s;
    final store = context.menu;
    final sync = context.sync;
    final tt = Theme.of(context).textTheme;

    if (store.settings.webhookUrl != _lastWebhookUrl) {
      _lastWebhookUrl = store.settings.webhookUrl;
      _webhookController.text = _lastWebhookUrl;
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ListView(
        shrinkWrap: true,
        children: [
          Text(ms.settings, style: tt.headlineSmall),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(ms.acceptOrders),
            subtitle: Text(ms.acceptOrdersHelp),
            value: store.settings.orderingOpen,
            onChanged: store.setOrderingOpen,
          ),
          // Wi-Fi status only when no hosted server: the online section
          // below already covers it then.
          if (sync == null) ...[
            const SizedBox(height: 8),
            const QrOrderingStatus(onWhite: true),
          ],
          if (sync != null) ...[
            const Divider(height: 32),
            _buildOnlineSection(context, ms, s, store, sync, tt),
          ],
        ],
      ),
    );
  }

  Widget _buildOnlineSection(
    BuildContext context,
    MS ms,
    dynamic s,
    MenuStore store,
    MenuSync sync,
    TextTheme tt,
  ) {
    if (!sync.remote.isSignedIn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(ms.onlineOrdering, style: tt.titleMedium),
          const SizedBox(height: 4),
          Text(ms.onlineOrderingHelp, style: tt.bodySmall),
          const SizedBox(height: 12),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: InputDecoration(labelText: ms.email),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: _sending || _verifying ? null : () => _sendCode(sync),
            child: _sending
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(_codeSent ? ms.resendCode : ms.sendCode),
          ),
          if (_codeSent) ...[
            const SizedBox(height: 6),
            Text(
              _devCodeFilled ? ms.devCodeFilled : ms.codeSent,
              style: tt.bodySmall,
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: ms.signInCode,
              counterText: '',
            ),
          ),
          if (_authError != null) ...[
            const SizedBox(height: 6),
            Text(
              _authError!,
              style: tt.bodySmall?.copyWith(color: AngkorTheme.error),
            ),
          ],
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _sending || _verifying ? null : () => _verifyCode(sync),
            child: _verifying
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AngkorTheme.white,
                    ),
                  )
                : Text(ms.signIn),
          ),
        ],
      );
    }

    if (!sync.signedIn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(ms.onlineOrdering, style: tt.titleMedium),
          const SizedBox(height: 8),
          AppCard(
            color: AngkorTheme.lightGray,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ms.signedInAs, style: tt.bodySmall),
                Text(sync.email ?? '', style: tt.titleMedium),
                if (sync.lastError != null) ...[
                  const SizedBox(height: 6),
                  Text(ms.remoteError(sync.lastError!), style: tt.bodySmall),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () async {
                    try {
                      await sync.resume();
                    } on RemoteError catch (e) {
                      if (context.mounted) {
                        showSnack(context, ms.remoteError(e));
                      }
                    }
                  },
                  child: Text(ms.retry),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: AngkorTheme.error,
                  ),
                  onPressed: sync.signOut,
                  child: Text(ms.signOut),
                ),
              ),
            ],
          ),
        ],
      );
    }

    final shopUrl = OrderEngine.shopUrl(store.settings);
    final statusText = sync.publishing
        ? ms.publishingStatus
        : sync.lastError != null
        ? ms.remoteError(sync.lastError!)
        : sync.menuPublished
        ? ms.publishedStatus
        : ms.notPublishedStatus;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(ms.onlineOrdering, style: tt.titleMedium),
        const SizedBox(height: 8),
        AppCard(
          color: AngkorTheme.lightGray,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ms.signedInAs, style: tt.bodySmall),
              Text(sync.email ?? '', style: tt.titleMedium),
              if (shopUrl != null) ...[
                const Divider(height: 20),
                Text(ms.shopLink, style: tt.bodySmall),
                Row(
                  children: [
                    Expanded(
                      child: SelectableText(shopUrl, style: tt.bodyMedium),
                    ),
                    IconButton(
                      tooltip: ms.copyLink,
                      icon: const Icon(LucideIcons.copy, size: 20),
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: shopUrl));
                        if (context.mounted) showSnack(context, ms.linkCopied);
                      },
                    ),
                  ],
                ),
              ],
              const Divider(height: 20),
              Text(ms.publishStatus, style: tt.bodySmall),
              const SizedBox(height: 2),
              Text(
                statusText,
                style: tt.titleSmall?.copyWith(
                  color: sync.lastError != null && !sync.publishing
                      ? AngkorTheme.error
                      : AngkorTheme.dark,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: sync.publishing ? null : sync.publishNow,
                child: sync.publishing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(ms.publishNow),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: AngkorTheme.error),
              onPressed: sync.signOut,
              child: Text(ms.signOut),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(ms.webhookSettings, style: tt.titleMedium),
        const SizedBox(height: 4),
        Text(ms.webhookHelp, style: tt.bodySmall),
        const SizedBox(height: 10),
        TextField(
          controller: _webhookController,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: ms.webhookUrl,
            hintText: 'https://...',
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: ElevatedButton(
                onPressed: _savingWebhook || _testingWebhook
                    ? null
                    : () => _saveWebhook(sync),
                child: _savingWebhook
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(s.save),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: _savingWebhook || _testingWebhook
                    ? null
                    : () => _testWebhook(sync),
                child: _testingWebhook
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(ms.testWebhook),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
