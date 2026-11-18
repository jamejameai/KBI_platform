import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Configuration for Angkor Intelligence (Groq API key and active model).
///
/// Priority order:
/// 1. Optional runtime override saved by the owner in Settings (stored locally
///    in [SharedPreferences]).
/// 2. Build-time `--dart-define` / `--dart-define-from-file=.env.local`.
/// 3. Built-in default key provided by the owner (disabled during unit tests).
class AiConfig extends ChangeNotifier {
  AiConfig({
    String customApiKey = '',
    String customModel = '',
    String? envApiKeyOverride,
    String? envModelOverride,
    String? fallbackApiKey,
    this.persist = true,
  })  : _customApiKey = customApiKey.trim(),
        _customModel = customModel.trim(),
        _envApiKey = (envApiKeyOverride ?? envApiKey).trim(),
        _envModel = (envModelOverride ?? envModel).trim(),
        fallbackApiKey = fallbackApiKey ??
            (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')
                ? ''
                : defaultFallbackApiKey);

  static const envApiKey = String.fromEnvironment('GROQ_API_KEY');
  static const envModel = String.fromEnvironment('GROQ_MODEL');
  static const defaultModel = 'openai/gpt-oss-120b';
  static const defaultFallbackApiKey =
      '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';

  static const _prefKeyApi = 'angkor_groq_api_key_v1';
  static const _prefKeyModel = 'angkor_groq_model_v1';

  /// Curated production models verified on Groq's OpenAI-compatible API.
  static const availableModels = [
    'openai/gpt-oss-120b',
    'openai/gpt-oss-20b',
    'qwen/qwen3.8-27b',
  ];

  static final AiConfig shared = AiConfig();

  final bool persist;
  final String fallbackApiKey;
  final String _envApiKey;
  final String _envModel;

  String _customApiKey;
  String _customModel;
  bool _loaded = false;
  Completer<void>? _loadCompleter;

  bool get loaded => _loaded;
  String get customApiKey => _customApiKey;
  String get customModel => _customModel;

  String get effectiveApiKey {
    if (_customApiKey.isNotEmpty) return _customApiKey;
    if (_envApiKey.isNotEmpty) return _envApiKey;
    return fallbackApiKey;
  }

  String get effectiveModel {
    if (_customModel.isNotEmpty) return _customModel;
    if (_envModel.isNotEmpty) return _envModel;
    return defaultModel;
  }

  bool get hasApiKey => effectiveApiKey.isNotEmpty;
  bool get hasEnvKey => _envApiKey.isNotEmpty || fallbackApiKey.isNotEmpty;
  bool get usingCustomKey => _customApiKey.isNotEmpty;

  /// Safe display string such as `gsk_••••j4r` (never exposes the full secret).
  String get maskedKey {
    final k = effectiveApiKey;
    if (k.isEmpty) return '';
    if (k.length <= 8) return '••••';
    return '${k.substring(0, 4)}••••${k.substring(k.length - 4)}';
  }

  Future<void> ensureLoaded() async {
    if (_loaded || !persist) {
      _loaded = true;
      return;
    }
    if (_loadCompleter != null) return _loadCompleter!.future;
    final completer = Completer<void>();
    _loadCompleter = completer;
    _loadFromPrefs(completer);
    return completer.future;
  }

  /// Marks load attempted when a UI screen times out waiting on platform prefs
  /// so subsequent chat replies do not block on an unmocked channel.
  void markLoadFallback() {
    _loaded = true;
    final c = _loadCompleter;
    _loadCompleter = null;
    if (c != null && !c.isCompleted) c.complete();
  }

  Future<void> _loadFromPrefs(Completer<void> completer) async {
    var changed = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final nextKey = (prefs.getString(_prefKeyApi) ?? '').trim();
      final nextModel = (prefs.getString(_prefKeyModel) ?? '').trim();
      changed = nextKey != _customApiKey || nextModel != _customModel;
      _customApiKey = nextKey;
      _customModel = nextModel;
    } catch (e) {
      debugPrint('KBI AI config load failed: $e');
    } finally {
      _loaded = true;
      if (_loadCompleter == completer) _loadCompleter = null;
      if (!completer.isCompleted) completer.complete();
      if (changed) notifyListeners();
    }
  }

  Future<void> update({String? apiKey, String? model}) async {
    if (apiKey != null) _customApiKey = apiKey.trim();
    if (model != null) _customModel = model.trim();
    _loaded = true;
    notifyListeners();
    if (!persist) return;
    final prefs = await SharedPreferences.getInstance();
    if (_customApiKey.isEmpty) {
      await prefs.remove(_prefKeyApi);
    } else {
      await prefs.setString(_prefKeyApi, _customApiKey);
    }
    if (_customModel.isEmpty) {
      await prefs.remove(_prefKeyModel);
    } else {
      await prefs.setString(_prefKeyModel, _customModel);
    }
  }

  Future<void> clearCustomKey() => update(apiKey: '');
}
