import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_scope.dart';
import '../../core/i18n/strings.dart';
import '../../core/services/ai_config.dart';
import '../../core/services/groq_client.dart';
import '../../core/services/voice_input.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import '../../logic/angkor_ai_service.dart';
import '../../logic/record_parser.dart';
import '../../menu/menu_store.dart';
import '../../menu/menu_sync.dart';
import '../more/ai_settings_screen.dart';
import '../more/shop_info_screen.dart';
import '../record/record_sheet.dart';

enum _DeliveryStatus { sent, seen }

class _ChatMessage {
  _ChatMessage.user(this.text, {required this.at})
      : fromUser = true,
        entries = const [],
        sourceText = null,
        isOfflineFallback = false,
        hasError = false,
        errorCode = null,
        status = _DeliveryStatus.sent;

  _ChatMessage.bot(
    this.text, {
    required this.at,
    this.entries = const [],
    this.sourceText,
    this.isOfflineFallback = false,
    this.hasError = false,
    this.errorCode,
  })  : fromUser = false,
        status = _DeliveryStatus.seen;

  final String text;
  final bool fromUser;
  final DateTime at;
  final List<ParsedEntry> entries;
  final String? sourceText;
  final bool isOfflineFallback;
  final bool hasError;
  final String? errorCode;
  _DeliveryStatus status;
  bool saved = false;
}

/// Full-screen "Angkor Intelligence" reality chat powered by Groq and grounded
/// in every record, price, stock item, note, debt, menu, and shop profile.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({
    super.key,
    this.isActive = true,
    this.onBackToHome,
    this.aiClientOverride,
    this.aiConfigOverride,
    this.menuStoreOverride,
    this.beatDuration = const Duration(milliseconds: 950),
  });

  final bool isActive;
  final VoidCallback? onBackToHome;
  final AiChatClient? aiClientOverride;
  final AiConfig? aiConfigOverride;
  final MenuStore? menuStoreOverride;
  final Duration beatDuration;

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen>
    with SingleTickerProviderStateMixin {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _voice = VoiceInput();
  final List<_ChatMessage> _messages = [];

  late final AiConfig _config = widget.aiConfigOverride ?? AiConfig.shared;
  late final AngkorAiService _ai = AngkorAiService(
    client: widget.aiClientOverride,
    config: _config,
  );

  late final AnimationController _beatController = AnimationController(
    vsync: this,
    duration: widget.beatDuration,
  )..addListener(_onBeatTick);

  MenuStore? _menuStore;
  Timer? _depsTimer;
  bool _depsStarted = false;
  bool _listening = false;
  bool _typing = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    if (widget.isActive) _initDeps();
  }

  @override
  void didUpdateWidget(covariant AssistantScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive && !_depsStarted) {
      _initDeps();
    }
  }

  Future<void> _initDeps() async {
    if (_depsStarted) return;
    _depsStarted = true;
    _menuStore = widget.menuStoreOverride ?? MenuStore.current;

    final configDone = Completer<void>();
    _depsTimer?.cancel();
    _depsTimer = Timer(const Duration(milliseconds: 200), () {
      if (!configDone.isCompleted) {
        _config.markLoadFallback();
        configDone.complete();
      }
    });

    _config.ensureLoaded().then((_) {
      if (!configDone.isCompleted) configDone.complete();
    });
    await configDone.future;
    _depsTimer?.cancel();

    if (_menuStore == null && MenuStore.current == null && mounted) {
      // Load snapshot without touching MenuStore.shared() so tests that later
      // mock SharedPreferences never inherit an unmocked shared future.
      unawaited(
        MenuStore.load(MenuPrefsStorage()).then((store) {
          if (mounted) setState(() => _menuStore = store);
        }).catchError((_) {}),
      );
    }
    if (mounted) setState(() {});
  }

  void _onBeatTick() {
    if (!mounted || _messages.isEmpty) return;
    final v = _beatController.value;
    final last = _messages.last;
    var dirty = false;
    if (last.fromUser && last.status == _DeliveryStatus.sent && v >= 0.35) {
      last.status = _DeliveryStatus.seen;
      dirty = true;
    }
    if (!_typing && v >= 0.62) {
      _typing = true;
      dirty = true;
      _scrollToBottom();
    }
    if (dirty) setState(() {});
  }

  @override
  void dispose() {
    _generation++;
    _depsTimer?.cancel();
    _beatController
      ..removeListener(_onBeatTick)
      ..dispose();
    _voice.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _ask(String text) async {
    final q = text.trim();
    if (q.isEmpty || _typing) return;

    final store = context.storeRead;
    final now = store.now();
    final gen = ++_generation;

    final priorTurns = [
      for (final m in _messages)
        if (!m.hasError && !m.isOfflineFallback)
          AngkorAiTurn(fromUser: m.fromUser, text: m.text),
    ];

    setState(() {
      _messages.add(_ChatMessage.user(q, at: now));
      _input.clear();
    });
    _scrollToBottom();

    final replyFuture = _ai.reply(
      q,
      store: store,
      history: priorTurns,
      menuStore: _menuStore ?? widget.menuStoreOverride,
      menuSync: MenuSync.current,
    );

    final reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion || widget.beatDuration == Duration.zero) {
      if (mounted && _messages.isNotEmpty && _messages.last.fromUser) {
        setState(() {
          _messages.last.status = _DeliveryStatus.seen;
          _typing = true;
        });
      }
      final reply = await replyFuture;
      if (!mounted || gen != _generation) return;
      _commitReply(q, reply, store.now());
      return;
    }

    // Drive the Sent -> Seen -> Typing choreography smoothly with an
    // AnimationController while Groq generates the response in parallel.
    late AngkorAiReply reply;
    final beatFuture = _beatController
        .forward(from: 0)
        .orCancel
        .then<void>((_) {}, onError: (_, _) {});
    await Future.wait([
      replyFuture.then((r) => reply = r),
      beatFuture,
    ]);
    if (!mounted || gen != _generation) return;
    _commitReply(q, reply, store.now());
  }

  void _commitReply(String sourceText, AngkorAiReply reply, DateTime at) {
    setState(() {
      _typing = false;
      if (_messages.isNotEmpty && _messages.last.fromUser) {
        _messages.last.status = _DeliveryStatus.seen;
      }
      _messages.add(
        _ChatMessage.bot(
          reply.text,
          at: at,
          entries: reply.entries,
          sourceText: sourceText,
          isOfflineFallback: reply.isOfflineFallback,
          hasError: reply.hasError,
          errorCode: reply.errorCode,
        ),
      );
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    });
  }

  void _newChat() {
    if (_messages.isEmpty && !_typing) return;
    _generation++;
    _beatController.stop();
    setState(() {
      _typing = false;
      _messages.clear();
    });
  }

  void _save(_ChatMessage m) {
    if (m.saved) return;
    final s = context.sRead;
    final ids = saveParsedEntries(context, m.entries, m.sourceText ?? '');
    setState(() => m.saved = true);
    showSnack(context, s.recordedN(ids.length));
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    showSnack(context, context.sRead.copied);
  }

  Future<void> _toggleMic() async {
    final s = context.sRead;
    if (_listening) {
      await _voice.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    setState(() => _listening = true);
    final result = await _voice.start(
      khmer: context.storeRead.settings.isKhmer,
      onText: (t) {
        if (mounted) setState(() => _input.text = t);
      },
      onDone: () {
        if (mounted) setState(() => _listening = false);
      },
    );
    if (!mounted) return;
    if (result == VoiceStart.unavailable) {
      setState(() => _listening = false);
      showSnack(context, s.voiceUnavailable);
    } else if (result == VoiceStart.khmerMissing) {
      showSnack(context, s.khmerVoiceUnavailable);
    }
  }

  void _handleBackToHome() {
    FocusScope.of(context).unfocus();
    if (widget.onBackToHome != null) {
      widget.onBackToHome!();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _openMenuAction(String action) {
    if (action == 'shop') {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const ShopInfoScreen()),
      );
    } else if (action == 'ai') {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AiSettingsScreen(
            configOverride: _config,
            clientOverride: widget.aiClientOverride,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final store = context.store;
    final settings = store.settings;
    final tt = Theme.of(context).textTheme;
    final greeting = settings.businessName.isEmpty && settings.ownerName.isEmpty
        ? s.assistantHello
        : s.assistantGreeting(
            shopName: settings.businessName,
            ownerName: settings.ownerName,
          );

    final canBack =
        widget.onBackToHome != null || Navigator.of(context).canPop();

    return ListenableBuilder(
      listenable: _config,
      builder: (context, _) {
        final hasKey = _config.hasApiKey;
        return Scaffold(
          backgroundColor: AngkorTheme.lightGray,
          body: Column(
            children: [
              _ChatHeader(
                hasKey: hasKey,
                isTyping: _typing,
                canReset: _messages.isNotEmpty || _typing,
                onBack: canBack ? _handleBackToHome : null,
                onNewChat: _newChat,
                onMenuSelected: _openMenuAction,
              ),
              Expanded(
                child: ScreenBody(
                  child: ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    children: [
                      if (_messages.isEmpty) ...[
                        _WelcomeHero(
                          businessName: settings.businessName,
                          hasKey: hasKey,
                          onSetupTap: () => _openMenuAction('ai'),
                        ),
                        const SizedBox(height: 14),
                      ],
                      _BotBubble(
                        text: greeting,
                        showAvatar: _messages.isEmpty,
                        timestamp: null,
                        onCopy: () => _copy(greeting),
                      ),
                      for (var i = 0; i < _messages.length; i++)
                        _buildMessageRow(i, s, tt),
                      if (_typing) const _TypingBubble(),
                    ],
                  ),
                ),
              ),
              Container(
                decoration: const BoxDecoration(
                  color: AngkorTheme.white,
                  border: Border(
                    top: BorderSide(color: AngkorTheme.border, width: 0.6),
                  ),
                ),
                child: ScreenBody(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 46,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                          children: [
                            for (final q in s.suggestedQuestions)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ActionChip(
                                  backgroundColor: AngkorTheme.lightGray,
                                  label: Text(q),
                                  onPressed: _typing ? null : () => _ask(q),
                                ),
                              ),
                          ],
                        ),
                      ),
                      SafeArea(
                        top: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 6, 12, 10),
                          child: Row(
                            children: [
                              IconButton(
                                tooltip: _listening ? s.listening : s.speak,
                                onPressed: _toggleMic,
                                icon: Icon(
                                  _listening ? Icons.stop : Icons.mic_none,
                                  color: _listening
                                      ? AngkorTheme.error
                                      : AngkorTheme.dark,
                                ),
                              ),
                              Expanded(
                                child: TextField(
                                  controller: _input,
                                  minLines: 1,
                                  maxLines: 4,
                                  textInputAction: TextInputAction.send,
                                  onSubmitted: _ask,
                                  decoration: InputDecoration(
                                    hintText: s.askHint,
                                    fillColor: AngkorTheme.lightGray,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filled(
                                tooltip: s.send,
                                style: IconButton.styleFrom(
                                  backgroundColor: AngkorTheme.dark,
                                  minimumSize: const Size(48, 48),
                                ),
                                onPressed:
                                    _typing ? null : () => _ask(_input.text),
                                icon: const Icon(
                                  Icons.arrow_upward,
                                  color: AngkorTheme.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMessageRow(int index, S s, TextTheme tt) {
    final m = _messages[index];
    final isLast = index == _messages.length - 1;
    final timeStr = s.time(m.at);
    if (m.fromUser) {
      return _UserBubble(
        text: m.text,
        timestamp: timeStr,
        status: isLast ? m.status : null,
      );
    }
    final nextIsBot =
        index + 1 < _messages.length && !_messages[index + 1].fromUser;
    final hasSaveable = m.entries.isNotEmpty;
    final hasAction = hasSaveable || m.hasError;
    return _BotBubble(
      text: m.text,
      showAvatar: !nextIsBot || _typing,
      timestamp: timeStr,
      offlineLabel: m.isOfflineFallback ? s.offlineReplyBadge : null,
      onCopy: () => _copy(m.text),
      footer: !hasAction
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasSaveable)
                    m.saved
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.check_circle,
                                size: 18,
                                color: AngkorTheme.success,
                              ),
                              const SizedBox(width: 6),
                              Text(s.saved, style: tt.titleSmall),
                            ],
                          )
                        : ElevatedButton.icon(
                            onPressed: () => _save(m),
                            icon: const Icon(Icons.check),
                            label: Text(s.saveTheseRecords),
                          ),
                  if (m.hasError && (m.sourceText ?? '').isNotEmpty) ...[
                    if (hasSaveable) const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _typing
                              ? null
                              : () {
                                  final q = m.sourceText!;
                                  setState(() => _messages.remove(m));
                                  _ask(q);
                                },
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: Text(s.retry),
                        ),
                        if (m.errorCode == 'auth')
                          OutlinedButton.icon(
                            onPressed: () => _openMenuAction('ai'),
                            icon: const Icon(Icons.key_outlined, size: 18),
                            label: Text(s.aiSettingsTitle),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

class _ChatHeader extends StatelessWidget {
  const _ChatHeader({
    required this.hasKey,
    required this.isTyping,
    required this.canReset,
    required this.onNewChat,
    required this.onMenuSelected,
    this.onBack,
  });

  final bool hasKey;
  final bool isTyping;
  final bool canReset;
  final VoidCallback onNewChat;
  final ValueChanged<String> onMenuSelected;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    final statusText = isTyping
        ? s.statusTyping
        : (hasKey ? s.statusActive : s.statusOffline);
    final statusColor = isTyping
        ? AngkorTheme.success
        : (hasKey ? AngkorTheme.textSecondary : AngkorTheme.warning);

    return Material(
      color: AngkorTheme.white,
      child: SafeArea(
        bottom: false,
        child: Container(
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: AngkorTheme.border, width: 0.6),
            ),
          ),
          padding: EdgeInsets.fromLTRB(onBack != null ? 4 : 16, 10, 8, 10),
          child: Row(
            children: [
              if (onBack != null)
                IconButton(
                  key: const Key('assistant-back-btn'),
                  tooltip: s.backToHome,
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                ),
              AngkorAiAvatar(
                size: 38,
                showStatusDot: true,
                isOnline: hasKey,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      s.angkorIntelligence,
                      style: tt.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      child: Text(
                        statusText,
                        key: ValueKey(statusText),
                        style: tt.bodySmall?.copyWith(
                          color: statusColor,
                          fontWeight:
                              isTyping ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (canReset)
                IconButton(
                  tooltip: s.newChat,
                  onPressed: onNewChat,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              PopupMenuButton<String>(
                tooltip: s.aiSettingsTitle,
                icon: const Icon(Icons.tune_rounded),
                onSelected: onMenuSelected,
                itemBuilder: (ctx) => [
                  PopupMenuItem(
                    value: 'shop',
                    child: Row(
                      children: [
                        const Icon(Icons.badge_outlined, size: 20),
                        const SizedBox(width: 10),
                        Text(s.shopInfoTitle),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'ai',
                    child: Row(
                      children: [
                        const Icon(Icons.auto_awesome_outlined, size: 20),
                        const SizedBox(width: 10),
                        Text(s.aiSettingsTitle),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomeHero extends StatelessWidget {
  const _WelcomeHero({
    required this.businessName,
    required this.hasKey,
    required this.onSetupTap,
  });

  final String businessName;
  final bool hasKey;
  final VoidCallback onSetupTap;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        child: Column(
          children: [
            AngkorAiAvatar(
              size: 68,
              showStatusDot: true,
              isOnline: hasKey,
            ),
            const SizedBox(height: 10),
            Text(s.angkorIntelligence, style: tt.titleLarge),
            const SizedBox(height: 2),
            Text(
              businessName.trim().isEmpty
                  ? s.aiSubtitle
                  : '${s.aiSubtitle} · ${businessName.trim()}',
              style: tt.bodySmall,
              textAlign: TextAlign.center,
            ),
            if (!hasKey) ...[
              const SizedBox(height: 8),
              Material(
                color: AngkorTheme.white,
                shape: StadiumBorder(
                  side: const BorderSide(color: AngkorTheme.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onSetupTap,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Text(
                      s.aiKeyMissingHint,
                      style: tt.labelSmall?.copyWith(color: AngkorTheme.warning),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _UserBubble extends StatelessWidget {
  const _UserBubble({
    required this.text,
    required this.timestamp,
    this.status,
  });

  final String text;
  final String timestamp;
  final _DeliveryStatus? status;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, left: 52),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: const BoxDecoration(
                color: AngkorTheme.dark,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(4),
                ),
              ),
              child: SelectableText(
                text,
                style: tt.bodyLarge?.copyWith(color: AngkorTheme.white),
              ),
            ),
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(timestamp, style: tt.labelSmall),
              if (status != null) ...[
                const SizedBox(width: 6),
                if (status == _DeliveryStatus.seen) ...[
                  const AngkorAiAvatar(size: 14),
                  const SizedBox(width: 4),
                  Text(
                    s.msgSeen,
                    style: tt.labelSmall?.copyWith(
                      color: AngkorTheme.success,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ] else ...[
                  const Icon(
                    Icons.check,
                    size: 13,
                    color: AngkorTheme.textSecondary,
                  ),
                  const SizedBox(width: 2),
                  Text(s.msgSent, style: tt.labelSmall),
                ],
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _BotBubble extends StatelessWidget {
  const _BotBubble({
    required this.text,
    required this.showAvatar,
    required this.timestamp,
    required this.onCopy,
    this.offlineLabel,
    this.footer,
  });

  final String text;
  final bool showAvatar;
  final String? timestamp;
  final VoidCallback onCopy;
  final String? offlineLabel;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, right: 32),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          SizedBox(
            width: 30,
            child: showAvatar
                ? const AngkorAiAvatar(size: 30)
                : const SizedBox.shrink(),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: AngkorTheme.white,
                      border: Border.all(color: AngkorTheme.border, width: 0.7),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(18),
                        topRight: Radius.circular(18),
                        bottomLeft: Radius.circular(4),
                        bottomRight: Radius.circular(18),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _RichChatText(
                          text: text,
                          baseStyle: tt.bodyLarge?.copyWith(
                            color: AngkorTheme.dark,
                            fontSize: 16,
                          ),
                        ),
                        ?footer,
                      ],
                    ),
                  ),
                ),
                if (timestamp != null || offlineLabel != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 3, left: 4),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (timestamp != null)
                          Text(timestamp!, style: tt.labelSmall),
                        if (offlineLabel != null)
                          Text(
                            offlineLabel!,
                            style: tt.labelSmall?.copyWith(
                              color: AngkorTheme.warning,
                            ),
                          ),
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: onCopy,
                          child: const Padding(
                            padding: EdgeInsets.all(2),
                            child: Icon(
                              Icons.copy_rounded,
                              size: 13,
                              color: AngkorTheme.gray,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const Key('ai-typing-indicator'),
      padding: const EdgeInsets.only(bottom: 12, right: 48),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const AngkorAiAvatar(size: 30),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AngkorTheme.white,
              border: Border.all(color: AngkorTheme.border, width: 0.7),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(4),
                bottomRight: Radius.circular(18),
              ),
            ),
            child: const _TypingDots(),
          ),
        ],
      ),
    );
  }
}

class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (index) {
            final phase = (_controller.value * 2 * math.pi) - (index * 0.9);
            final wave = (math.sin(phase) + 1) / 2;
            return Padding(
              padding: EdgeInsets.only(right: index < 2 ? 5 : 0),
              child: Transform.translate(
                offset: Offset(0, -3 * wave),
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AngkorTheme.dark.withValues(alpha: 0.35 + 0.55 * wave),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

/// Renders lightweight markdown (`**bold**` and `` `code` ``) cleanly inside
/// selectable chat bubbles without showing raw formatting markers.
class _RichChatText extends StatelessWidget {
  const _RichChatText({required this.text, required this.baseStyle});

  final String text;
  final TextStyle? baseStyle;

  static final _token = RegExp(r'\*\*(.+?)\*\*|`([^`]+)`');

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final match in _token.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }
      final bold = match.group(1);
      final code = match.group(2);
      if (bold != null) {
        spans.add(TextSpan(
          text: bold,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ));
      } else if (code != null) {
        spans.add(TextSpan(
          text: code,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            backgroundColor: AngkorTheme.lightGray,
          ),
        ));
      }
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }
    return SelectableText.rich(
      TextSpan(style: baseStyle, children: spans),
    );
  }
}
