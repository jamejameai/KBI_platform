import 'dart:async';
import 'dart:convert';
import 'dart:io';

enum AiChatRole { system, user, assistant }

class AiChatMessage {
  const AiChatMessage({required this.role, required this.content});
  final AiChatRole role;
  final String content;

  Map<String, String> toJson() => {
        'role': role.name,
        'content': content,
      };
}

class AiChatException implements Exception {
  const AiChatException(this.code, [this.detail]);
  final String code;
  final String? detail;

  bool get isAuth => code == 'auth';
  bool get isNetwork => code == 'network';
  bool get isRateLimit => code == 'rateLimit';

  @override
  String toString() =>
      'AiChatException($code${detail == null ? '' : ': $detail'})';
}

/// Minimal abstraction over chat completions so tests can run offline.
abstract class AiChatClient {
  Future<String> complete({
    required String apiKey,
    required String model,
    required List<AiChatMessage> messages,
    double temperature = 0.55,
    int maxCompletionTokens = 1200,
  });

  Future<List<String>> listModels(String apiKey);
}

/// Groq OpenAI-compatible HTTP client using `dart:io` [HttpClient].
class GroqClient implements AiChatClient {
  GroqClient({
    Uri? baseUri,
    this.timeout = const Duration(seconds: 25),
  }) : _baseUri = baseUri ?? Uri.parse('https://api.groq.com/openai/v1');

  final Uri _baseUri;
  final Duration timeout;

  static final _thinkBlock = RegExp(r'<think>[\s\S]*?</think>', multiLine: true);

  @override
  Future<String> complete({
    required String apiKey,
    required String model,
    required List<AiChatMessage> messages,
    double temperature = 0.55,
    int maxCompletionTokens = 1200,
  }) async {
    final key = apiKey.trim();
    if (key.isEmpty) throw const AiChatException('unconfigured');

    // Respect Groq free-tier 1,000 OTPM cap on Qwen models.
    final effectiveMaxTokens =
        model.startsWith('qwen/') && maxCompletionTokens > 500
            ? 500
            : maxCompletionTokens;

    final payload = <String, dynamic>{
      'model': model,
      'messages': [for (final m in messages) m.toJson()],
      'temperature': temperature,
      'max_completion_tokens': effectiveMaxTokens,
    };
    if (model.startsWith('qwen/')) {
      payload['reasoning_effort'] = 'none';
    } else if (model.startsWith('openai/gpt-oss')) {
      payload['reasoning_effort'] = 'low';
    }

    final body = await _requestJson(
      method: 'POST',
      path: 'chat/completions',
      apiKey: key,
      jsonBody: payload,
    );

    final choices = body['choices'];
    if (choices is! List || choices.isEmpty) {
      throw const AiChatException('unknown', 'Empty choices from Groq');
    }
    final first = choices.first as Map<String, dynamic>;
    final message = first['message'] as Map<String, dynamic>?;
    final raw = (message?['content'] as String?) ?? '';
    final cleaned = raw.replaceAll(_thinkBlock, '').trim();
    if (cleaned.isEmpty) {
      throw const AiChatException('unknown', 'Empty reply content');
    }
    return cleaned;
  }

  @override
  Future<List<String>> listModels(String apiKey) async {
    final key = apiKey.trim();
    if (key.isEmpty) throw const AiChatException('unconfigured');
    final body = await _requestJson(
      method: 'GET',
      path: 'models',
      apiKey: key,
    );
    final data = (body['data'] as List?) ?? const [];
    return [
      for (final item in data)
        if (item is Map && item['id'] is String) item['id'] as String,
    ]..sort();
  }

  Future<Map<String, dynamic>> _requestJson({
    required String method,
    required String path,
    required String apiKey,
    Map<String, dynamic>? jsonBody,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final base = _baseUri.toString().replaceAll(RegExp(r'/+$'), '');
      final uri = Uri.parse('$base/$path');
      final req = await client.openUrl(method, uri).timeout(timeout);
      req.headers
        ..set(HttpHeaders.authorizationHeader, 'Bearer $apiKey')
        ..set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8')
        ..set(HttpHeaders.acceptHeader, 'application/json')
        ..set(HttpHeaders.userAgentHeader, 'AngkorBusiness/1.0');
      if (jsonBody != null) {
        req.add(utf8.encode(jsonEncode(jsonBody)));
      }
      final res = await req.close().timeout(timeout);
      final rawBody = await res.transform(utf8.decoder).join().timeout(timeout);

      if (res.statusCode == 401 || res.statusCode == 403) {
        throw AiChatException('auth', _extractError(rawBody));
      }
      if (res.statusCode == 429) {
        throw AiChatException('rateLimit', _extractError(rawBody));
      }
      if (res.statusCode < 200 || res.statusCode >= 300) {
        final code = res.statusCode >= 400 && res.statusCode < 500
            ? 'badRequest'
            : 'unknown';
        throw AiChatException(code, _extractError(rawBody) ?? 'HTTP ${res.statusCode}');
      }
      final decoded = jsonDecode(rawBody);
      if (decoded is! Map<String, dynamic>) {
        throw const AiChatException('unknown', 'Invalid JSON payload');
      }
      return decoded;
    } on AiChatException {
      rethrow;
    } on SocketException catch (e) {
      throw AiChatException('network', e.message);
    } on TimeoutException {
      throw const AiChatException('network', 'Request timed out');
    } on HttpException catch (e) {
      throw AiChatException('network', e.message);
    } catch (e) {
      throw AiChatException('unknown', '$e');
    } finally {
      client.close(force: true);
    }
  }

  static String? _extractError(String raw) {
    if (raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map && decoded['error'] is Map) {
        return (decoded['error'] as Map)['message'] as String?;
      }
    } catch (_) {}
    return raw.length > 180 ? '${raw.substring(0, 180)}…' : raw;
  }
}
