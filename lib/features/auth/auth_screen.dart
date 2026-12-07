import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons_600.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_scope.dart';
import '../../core/business_types.dart';
import '../../core/i18n/strings.dart';
import '../../core/services/kbi_order_bridge.dart';
import '../../core/services/shop_photos.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';

enum AuthView { logIn, signUp }

/// Opens log in / sign up over the app, for a shop already on this phone.
/// Completes with true once the phone is signed in.
Future<bool> showAuthSheet(
  BuildContext context, {
  AuthView view = AuthView.logIn,
}) async {
  await KbiOrderBridge.instance.load();
  if (!context.mounted) return false;
  final done = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    clipBehavior: Clip.antiAlias,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.96,
      child: AuthScreen(view: view, inSheet: true),
    ),
  );
  return done ?? false;
}

/// Log in and three-step sign-up (Business → You → Account), the same account
/// as the website. Shown on first run, and as a sheet from Settings.
class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    this.view = AuthView.logIn,
    this.inSheet = false,
    this.bridge,
  });

  final AuthView view;
  final bool inSheet;

  /// Replaced in tests.
  final KbiOrderBridge? bridge;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static const _steps = 3;

  final _form = GlobalKey<FormState>();
  final _business = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  late AuthView _view = widget.view;
  int _step = 1;
  bool _forward = true;
  BusinessType? _type;
  bool _typeMissing = false;
  String? _logoFile;
  bool _hidePassword = true;
  bool _busy = false;
  String? _error;

  /// Offers "Log in" in place of "Use on this phone" on the last step.
  bool _emailTaken = false;
  bool _initialized = false;
  bool _saved = false;
  final Set<String> _sessionPhotos = {};

  KbiOrderBridge get _bridge => widget.bridge ?? KbiOrderBridge.instance;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    unawaited(_bridge.load());
    // A shop already on this phone signs up with what it has.
    final settings = context.storeRead.settings;
    _business.text = settings.businessName;
    _name.text = settings.ownerName;
    _phone.text = settings.shopPhone;
    _type = BusinessType.byKey(settings.businessType);
    _logoFile = settings.shopLogoFile;
  }

  @override
  void dispose() {
    for (final c in [_business, _name, _phone, _email, _password]) {
      c.dispose();
    }
    if (!_saved) _sessionPhotos.forEach(ShopPhotos.delete);
    super.dispose();
  }

  void _show(AuthView view) {
    FocusScope.of(context).unfocus();
    setState(() {
      _view = view;
      _step = 1;
      _forward = view == AuthView.signUp;
      _error = null;
      _typeMissing = false;
      _password.clear();
      _hidePassword = true;
    });
  }

  void _back() {
    FocusScope.of(context).unfocus();
    setState(() {
      _forward = false;
      _step--;
      _error = null;
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    final fieldsOk = _form.currentState!.validate();
    if (_view == AuthView.signUp && _step == 1) {
      setState(() => _typeMissing = _type == null);
      if (_type == null) return;
    }
    if (!fieldsOk) return;
    FocusScope.of(context).unfocus();

    if (_view == AuthView.signUp && _step < _steps) {
      setState(() {
        _forward = true;
        _step++;
        _error = null;
      });
      return;
    }

    final s = context.sRead;
    setState(() {
      _busy = true;
      _error = null;
      _emailTaken = false;
    });
    try {
      await (_view == AuthView.logIn ? _logIn() : _signUp());
    } on KbiBridgeException catch (e) {
      if (mounted) {
        setState(() {
          _error = _explain(s, e);
          _emailTaken = e.code == 'email_taken';
        });
      }
    } catch (e) {
      debugPrint('KBI sign-in: $e');
      if (mounted) setState(() => _error = s.authFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _explain(S s, KbiBridgeException e) {
    if (e.code == 'no_business') return s.authNoBusiness;
    if (e.code == 'email_taken') return s.authEmailTaken;
    if (e.fields.contains('email')) return s.authEmailInvalid;
    if (e.fields.contains('password')) return s.authPasswordWeak;
    final status = e.statusCode;
    // 502–530: the tunnel answers, but the KBI server behind it does not.
    if (status == null || (status >= 502 && status <= 530)) {
      return s.authOffline;
    }
    if (status == 429) return s.authTooMany;
    if (status == 422 && _view == AuthView.logIn) return s.authWrong;
    return s.authFailed;
  }

  Future<void> _logIn() async {
    final store = context.storeRead;
    final account = await _bridge.connect(
      serverUrl: _bridge.serverUrl,
      email: _email.text,
      password: _password.text,
    );
    if (account.businessName.isEmpty) {
      await _bridge.disconnect();
      throw const KbiBridgeException('No business', code: 'no_business');
    }
    final settings = store.settings;
    String? logo;
    if (settings.shopLogoFile == null && account.logoUrl != null) {
      final bytes = await _bridge.downloadImage(account.logoUrl!);
      if (bytes != null) {
        logo = await ShopPhotos.saveBytes(bytes, prefix: 'shop_logo');
      }
    }
    TextInput.finishAutofillContext();

    if (settings.onboarded) {
      // The shop on this phone keeps its details; only gaps are filled.
      store.updateSettings(
        businessType:
            settings.businessType.isEmpty ? account.businessType : null,
        shopPhone: settings.shopPhone.isEmpty ? account.phone : null,
        shopLogoFile: logo,
      );
    } else {
      store.completeOnboarding(
        businessName: settings.isKhmer && account.businessNameKm.isNotEmpty
            ? account.businessNameKm
            : account.businessName,
        languageCode: settings.languageCode,
        businessType: account.businessType,
        shopPhone: account.phone,
        shopLogoFile: logo,
      );
    }
    _close();
  }

  Future<void> _signUp() async {
    final store = context.storeRead;
    await _bridge.register(
      serverUrl: _bridge.serverUrl,
      businessName: _business.text,
      businessType: _type!.key,
      ownerName: _name.text,
      phone: _phone.text,
      email: _email.text,
      password: _password.text,
      languageCode: store.settings.languageCode,
      logo: ShopPhotos.file(_logoFile),
    );
    TextInput.finishAutofillContext();
    _saveShop();
  }

  /// Keeps the entered business on this phone and leaves the screen.
  void _saveShop() {
    if (!mounted) return;
    final store = context.storeRead;
    final settings = store.settings;
    _saved = true;
    for (final file in {..._sessionPhotos, ?settings.shopLogoFile}) {
      if (file != _logoFile) ShopPhotos.delete(file);
    }
    if (settings.onboarded) {
      store.updateSettings(
        businessName: _business.text,
        businessType: _type!.key,
        ownerName: _name.text,
        shopPhone: _phone.text,
        shopLogoFile: _logoFile,
        clearShopLogo: _logoFile == null,
      );
    } else {
      store.completeOnboarding(
        businessName: _business.text,
        languageCode: settings.languageCode,
        businessType: _type!.key,
        ownerName: _name.text,
        shopPhone: _phone.text,
        shopLogoFile: _logoFile,
      );
    }
    _close();
  }

  void _close() {
    if (mounted && widget.inSheet) Navigator.of(context).pop(true);
  }

  Future<void> _forgotPassword() async {
    final s = context.sRead;
    final uri = Uri.tryParse('${_bridge.serverUrl}/forgot-password');
    var opened = false;
    try {
      if (uri != null && uri.hasAuthority) {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('KBI forgot password: $e');
    }
    if (!opened && mounted) setState(() => _error = s.authOffline);
  }

  /// For the KBI team while the server has no permanent address:
  /// long-press the logo. Shop owners never need it.
  Future<void> _editServer() async {
    final s = context.sRead;
    final url = await showDialog<String>(
      context: context,
      builder: (_) => _ServerDialog(initial: _bridge.serverUrl),
    );
    if (url == null) return;
    final ok = await _bridge.setServerUrl(url);
    if (mounted) setState(() => _error = ok ? null : s.authOffline);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final signUp = _view == AuthView.signUp;
    final canGoBack = signUp && _step > 1 && !_busy;

    return PopScope(
      canPop: !(signUp && _step > 1) && !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && canGoBack) _back();
      },
      child: Scaffold(
        backgroundColor: AngkorTheme.white,
        body: SafeArea(
          child: ScreenBody(
            child: Theme(
              data: _withSoftFields(Theme.of(context)),
              child: AutofillGroup(
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _topBar(s, canGoBack: canGoBack),
                      Expanded(
                        child: _StepSwitcher(
                          id: '${_view.name}$_step',
                          forward: _forward,
                          child: switch ((_view, _step)) {
                            (AuthView.logIn, _) => _logInFields(s),
                            (_, 1) => _businessFields(s),
                            (_, 2) => _youFields(s),
                            _ => _accountFields(s),
                          },
                        ),
                      ),
                      _footer(s),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Solid fields without outlines; the label moves up inside the field.
  static ThemeData _withSoftFields(ThemeData theme) {
    const border = UnderlineInputBorder(
      borderSide: BorderSide.none,
      borderRadius:
          BorderRadius.all(Radius.circular(AngkorTheme.radiusMedium)),
    );
    return theme.copyWith(
      inputDecorationTheme: theme.inputDecorationTheme.copyWith(
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        border: border,
        enabledBorder: border,
        disabledBorder: border,
        focusedBorder: border,
        errorBorder: border,
        focusedErrorBorder: border,
      ),
    );
  }

  Widget _topBar(S s, {required bool canGoBack}) {
    final store = context.store;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            SizedBox(
              width: 72,
              child: canGoBack
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        key: const ValueKey('auth_back'),
                        tooltip: s.authBack,
                        onPressed: _back,
                        icon: const Icon(LucideIcons600.arrowLeft, size: 22),
                      ),
                    )
                  : null,
            ),
            Expanded(
              child: _view == AuthView.signUp
                  ? _Progress(
                      step: _step,
                      total: _steps,
                      label: s.authStep(_step, _steps),
                    )
                  : const SizedBox.shrink(),
            ),
            SizedBox(
              width: 72,
              child: Align(
                alignment: Alignment.centerRight,
                child: widget.inSheet
                    ? IconButton(
                        key: const ValueKey('auth_close'),
                        tooltip: s.cancel,
                        onPressed:
                            _busy ? null : () => Navigator.of(context).pop(),
                        icon: const Icon(LucideIcons600.x, size: 22),
                      )
                    : TextButton(
                        key: const ValueKey('auth_language'),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: () => store.updateSettings(
                          languageCode: store.settings.isKhmer ? 'en' : 'km',
                        ),
                        child: Text(store.settings.isKhmer ? 'EN' : 'ខ្មែរ'),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _logInFields(S s) => _Fields(
        children: [
          const SizedBox(height: 24),
          Center(
            child: GestureDetector(
              key: const ValueKey('auth_kbi_logo'),
              onLongPress: _editServer,
              child: const AngkorLogo(size: 88),
            ),
          ),
          const SizedBox(height: 20),
          _Title(s.authWelcomeBack),
          const SizedBox(height: 28),
          _emailField(s),
          const SizedBox(height: 12),
          _passwordField(s, isNew: false),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _busy ? null : _forgotPassword,
              style: TextButton.styleFrom(
                foregroundColor: AngkorTheme.textSecondary,
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              child: Text(s.authForgot),
            ),
          ),
        ],
      );

  Widget _businessFields(S s) {
    final isKm = context.store.settings.isKhmer;
    return _Fields(
      children: [
        const SizedBox(height: 12),
        _LogoPicker(
          file: _logoFile,
          shopName: _business.text,
          type: _type,
          label: _logoFile == null ? s.addLogo : s.changeLogo,
          onTap: () => pickShopPhoto(
            context,
            isLogo: true,
            current: _logoFile,
            onChanged: (f) => setState(() => _logoFile = f),
            onTempFileCreated: _sessionPhotos.add,
          ),
        ),
        const SizedBox(height: 16),
        TextFormField(
          key: const ValueKey('auth_business'),
          controller: _business,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.organizationName],
          inputFormatters: [LengthLimitingTextInputFormatter(120)],
          decoration: InputDecoration(labelText: s.businessName),
          validator: (v) => (v ?? '').trim().isEmpty ? s.required : null,
        ),
        const SizedBox(height: 24),
        Text(
          _typeMissing ? s.authChooseType : s.businessType,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: _typeMissing ? AngkorTheme.error : null,
              ),
        ),
        const SizedBox(height: 14),
        _TypeGrid(
          selected: _type,
          isKm: isKm,
          onSelected: (t) {
            HapticFeedback.selectionClick();
            setState(() {
              _type = t;
              _typeMissing = false;
            });
          },
        ),
      ],
    );
  }

  Widget _youFields(S s) => _Fields(
        children: [
          const SizedBox(height: 28),
          _Title(s.authAboutYou),
          const SizedBox(height: 28),
          TextFormField(
            key: const ValueKey('auth_name'),
            controller: _name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            inputFormatters: [LengthLimitingTextInputFormatter(120)],
            decoration: InputDecoration(labelText: s.authYourName),
            validator: (v) => (v ?? '').trim().isEmpty ? s.required : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const ValueKey('auth_phone'),
            controller: _phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.telephoneNumber],
            inputFormatters: [LengthLimitingTextInputFormatter(32)],
            onFieldSubmitted: (_) => _submit(),
            decoration:
                InputDecoration(labelText: '${s.phone} (${s.optional})'),
          ),
        ],
      );

  Widget _accountFields(S s) => _Fields(
        children: [
          const SizedBox(height: 28),
          _Title(s.authCreateAccount),
          const SizedBox(height: 28),
          _emailField(s),
          const SizedBox(height: 12),
          _passwordField(s, isNew: true),
        ],
      );

  Widget _emailField(S s) => TextFormField(
        key: const ValueKey('auth_email'),
        controller: _email,
        enabled: !_busy,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
        autocorrect: false,
        enableSuggestions: false,
        autofillHints: const [AutofillHints.username, AutofillHints.email],
        decoration: InputDecoration(labelText: s.authEmail),
        validator: (v) =>
            RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch((v ?? '').trim())
                ? null
                : s.authEmailInvalid,
      );

  Widget _passwordField(S s, {required bool isNew}) => TextFormField(
        key: const ValueKey('auth_password'),
        controller: _password,
        enabled: !_busy,
        obscureText: _hidePassword,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: TextInputAction.done,
        onFieldSubmitted: (_) => _submit(),
        autofillHints: [
          isNew ? AutofillHints.newPassword : AutofillHints.password,
        ],
        decoration: InputDecoration(
          labelText: s.kbiPassword,
          helperText: isNew ? s.authPasswordHint : null,
          helperMaxLines: 2,
          errorMaxLines: 2,
          suffixIcon: IconButton(
            tooltip: _hidePassword ? s.authShowPassword : s.authHidePassword,
            onPressed: () => setState(() => _hidePassword = !_hidePassword),
            icon: Icon(
              _hidePassword ? LucideIcons600.eye : LucideIcons600.eyeOff,
              size: 20,
            ),
          ),
        ),
        validator: (v) {
          final p = v ?? '';
          if (!isNew) return p.isEmpty ? s.required : null;
          // Same rule as the website: 10+ characters, letters and numbers.
          final ok = p.characters.length >= 10 &&
              RegExp(r'\p{L}', unicode: true).hasMatch(p) &&
              RegExp(r'\p{N}', unicode: true).hasMatch(p);
          return ok ? null : s.authPasswordHint;
        },
      );

  Widget _footer(S s) {
    final tt = Theme.of(context).textTheme;
    final signUp = _view == AuthView.signUp;
    final last = signUp && _step == _steps;
    // Selling must never wait for the internet, so a new shop can start here.
    final canSkip =
        last && !_emailTaken && !context.store.settings.onboarded;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  key: const ValueKey('auth_error'),
                  textAlign: TextAlign.center,
                  style: tt.bodySmall?.copyWith(color: AngkorTheme.error),
                ),
              ),
            ),
          ElevatedButton(
            key: const ValueKey('auth_submit'),
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : Text(
                    !signUp
                        ? s.authLogIn
                        : last
                            ? s.authCreateBusiness
                            : s.continueLabel,
                  ),
          ),
          const SizedBox(height: 4),
          if (canSkip)
            TextButton(
              key: const ValueKey('auth_skip'),
              onPressed: _busy ? null : _saveShop,
              child: Text(s.authSkip),
            )
          else
            TextButton(
              key: const ValueKey('auth_switch'),
              onPressed: _busy
                  ? null
                  : () => _show(signUp ? AuthView.logIn : AuthView.signUp),
              child: Text(signUp ? s.authHaveAccount : s.authNewBusiness),
            ),
        ],
      ),
    );
  }
}

class _Fields extends StatelessWidget {
  const _Fields({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );
}

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.displaySmall,
        ),
      );
}

/// Three thin bars that fill as the owner moves forward.
class _Progress extends StatelessWidget {
  const _Progress({
    required this.step,
    required this.total,
    required this.label,
  });

  final int step;
  final int total;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        child: Row(
          children: [
            for (var i = 1; i <= total; i++)
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: 4,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: i <= step ? AngkorTheme.dark : AngkorTheme.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
          ],
        ),
      );
}

/// Slides each step in from its direction of travel, like the website.
class _StepSwitcher extends StatelessWidget {
  const _StepSwitcher({
    required this.id,
    required this.forward,
    required this.child,
  });

  final String id;
  final bool forward;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // No cross-fade: the old step would keep its fields in the form.
    return TweenAnimationBuilder<double>(
      key: ValueKey(id),
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.of(context).disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset((forward ? 24 : -24) * (1 - t), 0),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// The shop's own logo, front and centre. Until there is one, the tile shows
/// the chosen type of business.
class _LogoPicker extends StatelessWidget {
  const _LogoPicker({
    required this.file,
    required this.shopName,
    required this.type,
    required this.label,
    required this.onTap,
  });

  final String? file;
  final String shopName;
  final BusinessType? type;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Center(
        child: Semantics(
          button: true,
          child: GestureDetector(
            key: const ValueKey('shop_logo_picker'),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Column(
              children: [
                if (file != null)
                  ShopLogoAvatar(
                    file: file,
                    shopName: shopName,
                    size: 96,
                    radius: 28,
                  )
                else
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      color: AngkorTheme.dark,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: Icon(
                        type?.icon ?? LucideIcons600.store,
                        key: ValueKey(type?.key),
                        size: 42,
                        color: AngkorTheme.white,
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                Text(label, style: Theme.of(context).textTheme.titleSmall),
              ],
            ),
          ),
        ),
      );
}

/// Three across, no boxes: a solid icon tile and a name. The chosen one is ink.
class _TypeGrid extends StatelessWidget {
  const _TypeGrid({
    required this.selected,
    required this.isKm,
    required this.onSelected,
  });

  final BusinessType? selected;
  final bool isKm;
  final ValueChanged<BusinessType> onSelected;

  @override
  Widget build(BuildContext context) {
    const perRow = 3;
    const types = BusinessType.all;
    return Column(
      children: [
        for (var i = 0; i < types.length; i += perRow)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var j = i; j < i + perRow; j++)
                  Expanded(
                    child: j < types.length
                        ? _tile(context, types[j])
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _tile(BuildContext context, BusinessType type) {
    final on = type == selected;
    return Semantics(
      button: true,
      selected: on,
      inMutuallyExclusiveGroup: true,
      child: GestureDetector(
        key: ValueKey('type_${type.key}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelected(type),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: on ? AngkorTheme.dark : AngkorTheme.border,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  type.icon,
                  size: 24,
                  color: on ? AngkorTheme.white : AngkorTheme.dark,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                type.label(isKm: isKm),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: on ? AngkorTheme.dark : AngkorTheme.textSecondary,
                      fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                      height: isKm ? 1.45 : 1.25,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServerDialog extends StatefulWidget {
  const _ServerDialog({required this.initial});
  final String initial;

  @override
  State<_ServerDialog> createState() => _ServerDialogState();
}

class _ServerDialogState extends State<_ServerDialog> {
  late final _url = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return AlertDialog(
      title: Text(s.kbiServerUrl),
      content: TextField(
        controller: _url,
        autofocus: true,
        autocorrect: false,
        keyboardType: TextInputType.url,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _url.text),
          child: Text(s.save),
        ),
      ],
    );
  }
}
