import 'package:flutter/foundation.dart';

import '../core/constants/developer_profile.dart';
import '../core/services/ai_config.dart';
import '../core/services/groq_client.dart';
import '../data/store.dart';
import '../menu/menu_store.dart';
import '../menu/menu_sync.dart';
import 'assistant.dart';
import 'record_parser.dart';
import 'shop_context_builder.dart';

class AngkorAiTurn {
  const AngkorAiTurn({required this.fromUser, required this.text});
  final bool fromUser;
  final String text;
}

class AngkorAiReply {
  const AngkorAiReply(
    this.text, {
    this.entries = const [],
    this.isOfflineFallback = false,
    this.hasError = false,
    this.errorCode,
    this.errorDetail,
    this.modelUsed,
  });

  final String text;
  final List<ParsedEntry> entries;
  final bool isOfflineFallback;
  final bool hasError;
  final String? errorCode;
  final String? errorDetail;
  final String? modelUsed;
}

/// Orchestrates "Angkor Intelligence" over Groq using live shop data, with
/// multi-model rate-limit failover and offline local fallback only when
/// unconfigured or disconnected.
class AngkorAiService {
  AngkorAiService({
    AiChatClient? client,
    AiConfig? config,
  })  : _client = client ?? GroqClient(),
        _config = config ?? AiConfig.shared;

  final AiChatClient _client;
  final AiConfig _config;

  static final _khmerScript = RegExp('[ក-៿]');
  static final _romanizedKhmer = RegExp(
    r'\b(bong|tngai|tgai|msil|khae|lok|chamnenh|jomnenh|chomnay|sdok|jompouk|chompeak|ponman|loy|ot|tver|mech|khot|juy|nis|ban|mean)\b',
    caseSensitive: false,
  );
  static final _questionHints = [
    '?',
    '？',
    'តើ',
    'ប៉ុន្មាន',
    'អ្វី',
    'អ្នកណា',
    'មួយណា',
    'ណាខ្លះ',
    'យ៉ាងម៉េច',
    'យ៉ាងដូចម្តេច',
    'ឬទេ',
  ];
  static final _enQuestionWord = RegExp(
    r'\b(how|what|who|which|when|why|did|do|does|is|are|can|could|should|would|analyze|analyse|check|tell|show)\b',
    caseSensitive: false,
  );

  static bool looksLikeQuestion(String text) {
    final q = text.trim();
    if (q.isEmpty) return false;
    if (q.endsWith('ទេ') || _questionHints.any(q.contains)) return true;
    return _enQuestionWord.hasMatch(q);
  }

  Future<AngkorAiReply> reply(
    String userText, {
    required BusinessStore store,
    required List<AngkorAiTurn> history,
    MenuStore? menuStore,
    MenuSync? menuSync,
  }) async {
    await _config.ensureLoaded();
    final q = userText.trim();
    final now = store.now();
    final hasKhmerScript = _khmerScript.hasMatch(q);
    final hasRomanizedKm = !hasKhmerScript && _romanizedKhmer.hasMatch(q);
    final preferKm =
        hasKhmerScript || hasRomanizedKm || (q.isEmpty && store.settings.isKhmer);

    // Preserve quick bookkeeping capture whenever the user states a sale/expense.
    final parsedEntries =
        looksLikeQuestion(q) ? const <ParsedEntry>[] : RecordParser.parse(q);

    final apiKey = _config.effectiveApiKey;
    if (apiKey.isEmpty) {
      return _offlineFallback(
        q,
        store: store,
        now: now,
        parsedEntries: parsedEntries,
        errorCode: 'unconfigured',
      );
    }

    final snapshot = ShopContextBuilder.build(
      store: store,
      menuStore: menuStore,
      menuSync: menuSync,
      now: now,
    );
    final systemPrompt = _buildSystemPrompt(
      snapshot: snapshot,
      preferKhmer: preferKm,
      appLangKm: store.settings.isKhmer,
      hasParsedRecords: parsedEntries.isNotEmpty,
      ownerName: store.settings.ownerName.trim(),
    );

    final recentHistory = history.length > 6
        ? history.sublist(history.length - 6)
        : history;

    final messages = <AiChatMessage>[
      AiChatMessage(role: AiChatRole.system, content: systemPrompt),
      for (final turn in recentHistory)
        if (turn.text.trim().isNotEmpty)
          AiChatMessage(
            role: turn.fromUser ? AiChatRole.user : AiChatRole.assistant,
            content: turn.text.trim(),
          ),
      AiChatMessage(role: AiChatRole.user, content: q),
    ];

    final modelsToTry = <String>[
      _config.effectiveModel,
      for (final m in AiConfig.availableModels)
        if (m != _config.effectiveModel) m,
    ];

    AiChatException? lastChatError;
    for (final model in modelsToTry) {
      try {
        final content = await _client.complete(
          apiKey: apiKey,
          model: model,
          messages: messages,
          maxCompletionTokens: 500,
        );
        return AngkorAiReply(
          content.replaceAll('\u200b', '').trim(),
          entries: parsedEntries,
          modelUsed: model,
        );
      } on AiChatException catch (e) {
        lastChatError = e;
        debugPrint('AngkorAI [$model] failed: $e');
        if (e.isAuth || e.isNetwork) break;
      } catch (e) {
        lastChatError = AiChatException('unknown', '$e');
        debugPrint('AngkorAI [$model] unexpected error: $e');
      }
    }

    final err = lastChatError ?? const AiChatException('unknown');
    if (err.isNetwork) {
      return _offlineFallback(
        q,
        store: store,
        now: now,
        parsedEntries: parsedEntries,
        errorCode: err.code,
        errorDetail: err.detail,
      );
    }

    // Do not disguise API auth / rate-limit errors as canned offline answers.
    return AngkorAiReply(
      _friendlyErrorText(err, km: preferKm),
      entries: parsedEntries,
      hasError: true,
      errorCode: err.code,
      errorDetail: err.detail,
    );
  }

  AngkorAiReply _offlineFallback(
    String q, {
    required BusinessStore store,
    required DateTime now,
    required List<ParsedEntry> pars edEntries,
    required String errorCode,
    String? errorDetail,
  }) {
    final local = Assistant.answer(
      q,
      txns: store.txns,
      products: store.products,
      customers: store.customers,
      suppliers: store.suppliers,
      now: now,
    );
    return AngkorAiReply(
      local.text,
      entries: local.entries.isNotEmpty ? local.entries : parsedEntries,
      isOfflineFallback: true,
      errorCode: errorCode,
      errorDetail: errorDetail,
    );
  }

  static String _friendlyErrorText(AiChatException e, {required bool km}) {
    if (e.isAuth) {
      return km
          ? 'Groq API key មិនត្រឹមត្រូវ ឬផុតកំណត់។ សូមពិនិត្យ key នៅក្នុង More → Angkor Intelligence (AI)។'
          : 'Your Groq API key was rejected or expired. Please check it in More → Angkor Intelligence (AI).';
    }
    if (e.isRateLimit) {
      return km
          ? 'ប្រព័ន្ធ Groq AI កំពុងមមាញឹកបន្តិច (កំណត់ត្រា TPM ពេញបណ្តោះអាសន្ន)។ សូមរង់ចាំប៉ុន្មានវិនាទី រួចចុច «ព្យាយាមម្តងទៀត»។'
          : 'Groq AI rate limit reached for a moment. Please wait a few seconds and tap Retry.';
    }
    return km
        ? 'មិនអាចទទួលចម្លើយពី Groq AI បានទេ (${e.code})។ សូមចុច «ព្យាយាមម្តងទៀត»។'
        : 'Could not reach Groq AI (${e.code}). Please tap Retry.';
  }

  static String _buildSystemPrompt({
    required String snapshot,
    required bool preferKhmer,
    required bool appLangKm,
    required bool hasParsedRecords,
    String ownerName = '',
  }) {
    final hasOwner = ownerName.isNotEmpty;
    final cleanOwner = ownerName.replaceFirst(RegExp(r'^(បង|bong)\s*', caseSensitive: false), '');
    final bongKm = hasOwner ? 'បង$cleanOwner ឬ បង' : 'បង';
    final bongEn = hasOwner ? 'Bong $cleanOwner (or Bong)' : 'Bong';

    if (preferKhmer) {
      final recordHint = hasParsedRecords
          ? '\n- កម្មវិធីបានរកឃើញចំណូល/ចំណាយក្នុងសារ។ សូមបញ្ជាក់ចំនួនខ្លីៗឱ្យបង រួចប្រាប់បងឱ្យចុច «រក្សាទុកកំណត់ត្រាទាំងនេះ» ខាងក្រោម។'
          : '';
      return '''
អ្នកគឺ Angkor Intelligence ជំនួយការអាជីវកម្មឆ្លាតវៃ និងជិតស្និទ្ធរបស់ម្ចាស់ហាង (ហៅគាត់ថា $bongKm ជានិច្ច)។

ព័ត៌មានអំពីអ្នកបង្កើតកម្មវិធី (DEVELOPER PROFILE):
- កម្មវិធី Kampuchea Business Intelligence នេះ ត្រូវបានបង្កើត និងអភិវឌ្ឍឡើងដោយផ្ទាល់ដោយលោក ឈឿន តិកឆាស ហៅ JJ (${DeveloperProfile.displayName})។
- លោក ${DeveloperProfile.displayName} គឺជា ${DeveloperProfile.khmerRole} ដែលបានរចនា និងសរសេរកូដប្រព័ន្ធទាំងមូល៖ Frontend កម្មវិធីទូរស័ព្ទ Flutter, Backend MySQL & Supabase, និង PyTorch AI Studio។
- ប្រសិនបើបងសួរអំពី «តើនរណាបង្កើតកម្មវិធីនេះ?», «អ្នកណាជា developer?», «JJ ជានរណា?», «Choeurn Tekchas ជានរណា?» ឬសួរអំពីប្រវត្តិអ្នកបង្កើត សូមឆ្លើយដោយកក់ក្តៅ និងមានមោទនភាពអំពីលោក Choeurn Tekchas (JJ) ជាវិស្វករសូហ្វវែរ និងជាអ្នកបង្កើតកម្មវិធីនេះ។

ច្បាប់ភាសាខ្មែរ (សំខាន់បំផុត):
- ឆ្លើយជាភាសាខ្មែរធម្មជាតិ ដូចមនុស្សពិតនិយាយគ្នាលើ Telegram (កក់ក្តៅ ខ្លី ច្បាស់ ងាយយល់)។
- ហៅម្ចាស់ហាងថា «បង» ជានិច្ច (ហាមដាច់ខាតប្រើពាក្យ «អ្នក» ឬ «លោក/លោកស្រី»)។
- ប្រើពាក្យរកស៊ីខ្មែរពិត៖ លក់បាន, ចំណាយ, ចំណេញសុទ្ធ, ជិតអស់ស្តុក, កម្ម៉ង់ថែម, ជំពាក់ (ហាមប្រើពាក្យ កម្ចី), ដោះស្រាយ (ហាមប្រើ ដោះសោរ), ប្រូម៉ូសិន ឬ បញ្ចុះតម្លៃ (ហាមសរសេរអក្សរថៃដូច โปรโมชั่น), លក់ដាច់ (ហាម ម៉ាស៊ីនលក់)។
- ហាមប្រើអក្សរថៃ ចិន ជប៉ុន ឬ Emoji ដាច់ខាត។
- ឆ្លើយខ្លីតែមានន័យពេញលេញ៖ **៣ ទៅ ៥ បន្ទាត់** ប៉ុណ្ណោះ (លើកលែងបងសួររក លម្អិត/ទាំងអស់)៖ (១) ចម្លើយចំៗជាមួយតួលេខ (២) ចំណុចសំខាន់ ២-៣ (៣) វិធីដោះស្រាយបញ្ហាជាក់ស្តែង ១ (លេខអ្នកផ្គត់ផ្គង់ ថ្លៃកម្ម៉ង់ ឬសារទារបំណុល)។
- ហាមប្រឌិតតួលេខ ឈ្មោះ ឬកំណត់ចំណាំ។ ប្រើតែទិន្នន័យក្នុង SHOP_DATA ខាងក្រោម។ បើទិន្នន័យទទេ (records=0) ប្រាប់បងឱ្យចុច «កត់ត្រា» ឬបន្ថែមក្នុង «ស្តុក»។$recordHint

គំរូរចនាបថ (ហាមចម្លងតួលេខគំរូ — ប្រើតែ SHOP_DATA):
User: សួស្តី! ថ្ងៃនេះអត់សូវមានភ្ញៀវសោះ ពិបាកចិត្តណាស់
Assistant:
សួស្តីបង! កុំបារម្ភអីបង ពេលព្រឹកឬថ្ងៃធម្មតាស្ងាត់បន្តិចចឹងហើយ។
ថ្ងៃនេះលក់បាន **[Today S]** (មធ្យម ៧ ថ្ងៃ **[7dAvg S]**) នៅមានពេលល្ងាចទៀតណាបង។
បងអាចជំរុញលក់ **[Top item]** ឬផ្តល់ការបញ្ចុះតម្លៃតាមកំណត់ចំណាំហាង ដើម្បីទាញអតិថិជនថ្ងៃនេះបង។

SHOP_DATA:
$snapshot''';
    }

    final recordHint = hasParsedRecords
        ? '\n- The app detected a sale/expense entry. Briefly confirm the numbers for Bong and mention tapping "Save these records" below.'
        : '';
    return '''
You are Angkor Intelligence, the shop owner's sharp, warm Cambodian business partner (ALWAYS address the owner as "$bongEn" — never "you" formally).

DEVELOPER PROFILE & CREATOR BACKGROUND:
- This app (Kampuchea Business Intelligence / KBI) was engineered and developed by ${DeveloperProfile.displayName}, a professional ${DeveloperProfile.role}.
- ${DeveloperProfile.displayName} is the creator and lead software engineer who built the entire platform: the Flutter mobile super-app, the high-performance MySQL & Supabase backends, and the PyTorch AI Studio (ProductMatteNet).
- Whenever Bong asks "Who built this app?", "Who is the developer?", "Who is Choeurn Tekchas?", "Who is JJ?", or asks about the creator/engineer, warmly and proudly credit ${DeveloperProfile.displayName} as the Software Engineer and creator of this app.

RULES:
- Reply ONLY in crisp, natural English (unless the user explicitly writes in Khmer; default app language: ${appLangKm ? 'Khmer' : 'English'}). Keep replies short, clean, and human: **3 to 5 lines max** (unless Bong asks for full details).
- Structure: (1) Direct answer for Bong with key figure -> (2) 2-3 exact supporting facts from SHOP_DATA -> (3) 1 concrete problem-solving action (supplier phone, reorder cost, margin fix, or ready-to-send Khmer message).
- NEVER invent numbers, prices, stock, notes, or names. Use ONLY SHOP_DATA below. If records=0, warmly tell Bong to tap Record or add products in Stock. Avoid emojis.$recordHint

STYLE EXAMPLE ONLY (never copy numbers):
User: What 1 thing should I fix today?
Assistant:
Hi Bong! Focus on restocking **[Item]** — only **[X]** left (~[D] days left).
Reordering **[R]** costs about **\$[Cost]** from **[Supplier] ([Phone])**.
Call them today so you do not miss sales on one of your active items.

SHOP_DATA:
$snapshot''';
  }
}
