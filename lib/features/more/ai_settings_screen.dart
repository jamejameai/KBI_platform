import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app_scope.dart';
import '../../core/services/ai_config.dart';
import '../../core/services/groq_client.dart';
import '../../core/theme/angkor_theme.dart';
import '../../core/widgets/common.dart';
import 'shop_info_screen.dart';

/// Settings for Angkor Intelligence (Groq API key, model choice, connection test).
class AiSettingsScreen extends StatefulWidget {
  const AiSettingsScreen({
    super.key,
    this.configOverride,
    this.clientOverride,
  });

  final AiConfig? configOverride;
  final AiChatClient? clientOverride;

  @override
  State<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends State<AiSettingsScreen> {
  late final AiConfig _config = widget.configOverride ?? AiConfig.shared;
  late final AiChatClient _client = widget.clientOverride ?? GroqClient();
  final _keyCtrl = TextEditingController();
  late String _selectedModel = _config.effectiveModel;
  bool _obscure = true;
  bool _testing = false;
  String? _statusMessage;
  bool _statusOk = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _config.ensureLoaded();
    if (!mounted) return;
    setState(() {
      _keyCtrl.text = _config.customApiKey;
      _selectedModel = _config.effectiveModel;
    });
  }

  @override
  void dispose() {
    _keyCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = context.sRead;
    await _config.update(
      apiKey: _keyCtrl.text,
      model: _selectedModel,
    );
    if (!mounted) return;
    setState(() => _statusMessage = null);
    showSnack(context, s.saved);
  }

  Future<void> _clearKey() async {
    final s = context.sRead;
    _keyCtrl.clear();
    await _config.clearCustomKey();
    if (!mounted) return;
    setState(() => _statusMessage = null);
    showSnack(context, s.saved);
  }

  Future<void> _testConnection() async {
    final s = context.sRead;
    final candidate = _keyCtrl.text.trim().isNotEmpty
        ? _keyCtrl.text.trim()
        : _config.effectiveApiKey;
    if (candidate.isEmpty) {
      setState(() {
        _statusOk = false;
        _statusMessage = s.noApiKeySet;
      });
      return;
    }
    setState(() {
      _testing = true;
      _statusMessage = null;
    });
    try {
      final models = await _client.listModels(candidate);
      if (!mounted) return;
      setState(() {
        _testing = false;
        _statusOk = true;
        _statusMessage = '${s.connectionOk} (${models.length})';
      });
    } on AiChatException catch (e) {
      if (!mounted) return;
      setState(() {
        _testing = false;
        _statusOk = false;
        _statusMessage = '${s.connectionFailed}: ${e.detail ?? e.code}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _testing = false;
        _statusOk = false;
        _statusMessage = '${s.connectionFailed}: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tt = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: _config,
      builder: (context, _) {
        final hasKey = _config.hasApiKey;
        final sourceText = _config.usingCustomKey
            ? '${s.usingCustomKey} (${_config.maskedKey})'
            : _config.hasEnvKey
                ? '${s.usingBuildKey} (${_config.maskedKey})'
                : s.noApiKeySet;

        return LargeTitleScaffold(
          title: s.aiSettingsTitle,
          subtitle: s.aiSettingsSubtitle,
          children: [
            AppCard(
              child: Row(
                children: [
                  AngkorAiAvatar(
                    size: 56,
                    showStatusDot: true,
                    isOnline: hasKey,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.angkorIntelligence, style: tt.titleLarge),
                        const SizedBox(height: 2),
                        Text(sourceText, style: tt.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _keyCtrl,
                    obscureText: _obscure,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: s.groqApiKey,
                      hintText: s.groqApiKeyHint,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscure ? LucideIcons.eye : LucideIcons.eyeOff,
                          size: 20,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue:
                        AiConfig.availableModels.contains(_selectedModel)
                            ? _selectedModel
                            : AiConfig.defaultModel,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: s.aiModel),
                    items: [
                      for (final m in AiConfig.availableModels)
                        DropdownMenuItem(
                          value: m,
                          child: Text(
                            m,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedModel = v);
                    },
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _testing ? null : _testConnection,
                          icon: _testing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(LucideIcons.zap, size: 20),
                          label: Text(s.testConnection),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _save,
                          child: Text(s.save),
                        ),
                      ),
                    ],
                  ),
                  if (_config.usingCustomKey) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _clearKey,
                      child: Text(s.clearCustomKey),
                    ),
                  ],
                  if (_statusMessage != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          _statusOk
                              ? LucideIcons.circleCheck
                              : LucideIcons.circleAlert,
                          size: 20,
                          color: _statusOk
                              ? AngkorTheme.success
                              : AngkorTheme.error,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _statusMessage!,
                            style: tt.bodySmall?.copyWith(
                              color: _statusOk
                                  ? AngkorTheme.success
                                  : AngkorTheme.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
            GroupSection(
              dividerIndent: 50,
              children: [
                RowTile(
                  icon: LucideIcons.store,
                  title: s.shopInfoTitle,
                  subtitle: s.shopInfoSubtitle,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ShopInfoScreen()),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
