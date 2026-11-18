import '../core/money.dart';
import '../data/models.dart';

/// One amount understood from what the owner said or typed.
class ParsedEntry {
  const ParsedEntry({
    required this.type,
    required this.originalMinor,
    required this.currency,
    this.currencyGuessed = false,
  });

  final TxnType type;

  /// US cents for usd, riel for khr.
  final int originalMinor;
  final Currency currency;

  /// True when no currency word was said and we picked one. The confirm
  /// screen lets the owner switch it.
  final bool currencyGuessed;

  /// Same spoken number, other currency: "250" as dollars = 25000 cents,
  /// as riel = 250 riel.
  ParsedEntry withCurrency(Currency c) {
    if (c == currency) return this;
    final minor = c == Currency.usd
        ? originalMinor * 100 // riel number → same number of dollars
        : (originalMinor + 50) ~/ 100; // cents → same number of riel
    return ParsedEntry(type: type, originalMinor: minor, currency: c);
  }

  ParsedEntry withType(TxnType t) => ParsedEntry(
        type: t,
        originalMinor: originalMinor,
        currency: currency,
        currencyGuessed: currencyGuessed,
      );

  @override
  bool operator ==(Object other) =>
      other is ParsedEntry &&
      other.type == type &&
      other.originalMinor == originalMinor &&
      other.currency == currency;

  @override
  int get hashCode => Object.hash(type, originalMinor, currency);

  @override
  String toString() => 'ParsedEntry(${type.name}, $originalMinor, ${currency.name})';
}

/// Turns a sentence like "ថ្ងៃនេះលក់បាន 250 ដុល្លារ ចំណាយ 80 ដុល្លារ។"
/// into a sale of $250 and an expense of $80.
///
/// Rules (simple and predictable on purpose):
///  * A sale word (លក់, ចំណូល, sold, sales…) or an expense word (ចំណាយ, ទិញ,
///    spent…) starts a segment. Amounts belong to the segment they are in.
///  * Amounts with a currency (ដុល្លារ, $, រៀល, ៛…) each become one entry.
///    If a segment has no currency amounts, its LAST plain number is used
///    (so "លក់ទឹក 10 ដប 5" → 5, not 10).
///  * Khmer digits and multipliers (ពាន់, ម៉ឺន, សែន, លាន, k) are supported.
///  * No currency anywhere: numbers ≥ 10,000 (or with a multiplier) are riel,
///    smaller numbers are dollars. The owner always confirms before saving.
class RecordParser {
  RecordParser._();

  static const _saleWords = [
    'លក់', 'ចំណូល', 'រកបាន',
    'sold', 'sell', 'sells', 'sale', 'sales', 'income', 'revenue', 'earned',
  ];
  static const _expenseWords = [
    // Not 'ថ្លៃ' / 'cost' alone: they also mean "price" in a sale sentence.
    'ចំណាយ', 'ទិញ', 'បង់ថ្លៃ', 'អស់លុយ',
    'spent', 'spend', 'expense', 'expenses', 'bought', 'buy', 'purchase',
    'purchased', 'paid for',
  ];

  static final _usdAfter = RegExp(r'^\s*(ដុល្លារ|ដុល្លា|usd|dollars?|\$)');
  static final _khrAfter = RegExp(r'^\s*(រៀល|៛|khr|riels?)');
  static final _multiplierAfter =
      RegExp(r'^\s*(ពាន់|ម៉ឺន|សែន|លាន|thousand|million|k\b)');
  static final _number = RegExp(r'(\d{1,3}(?:,\d{3})+|\d+)(?:\.(\d{1,2}))?');

  static List<ParsedEntry> parse(String input) {
    final text = Money.toLatinDigits(input).toLowerCase();
    if (text.trim().isEmpty) return const [];

    // 1. Find the sale / expense words.
    final markers = <_Marker>[];
    void scan(List<String> words, TxnType type) {
      for (final w in words) {
        final isLatin = RegExp(r'^[a-z]+$').hasMatch(w);
        final pattern = isLatin
            ? RegExp('\\b${RegExp.escape(w)}\\b')
            : RegExp(RegExp.escape(w));
        for (final m in pattern.allMatches(text)) {
          markers.add(_Marker(m.start, m.end, type));
        }
      }
    }

    scan(_saleWords, TxnType.sale);
    scan(_expenseWords, TxnType.expense);
    if (markers.isEmpty) return const [];
    markers.sort((a, b) => a.start.compareTo(b.start));

    // 2. Find the amounts.
    final amounts = <_Amount>[];
    for (final m in _number.allMatches(text)) {
      final whole = int.parse(m.group(1)!.replaceAll(',', ''));
      final frac = int.parse((m.group(2) ?? '').padRight(2, '0'));
      var after = text.substring(m.end);
      final before = text.substring(0, m.start);

      var multiplier = 1;
      final mult = _multiplierAfter.firstMatch(after);
      if (mult != null) {
        multiplier = switch (mult.group(1)!) {
          'ពាន់' || 'thousand' || 'k' => 1000,
          'ម៉ឺន' => 10000,
          'សែន' => 100000,
          _ => 1000000, // លាន, million
        };
        after = after.substring(mult.end);
      }

      Currency? currency;
      if (_usdAfter.hasMatch(after) || RegExp(r'\$\s*$').hasMatch(before)) {
        currency = Currency.usd;
      } else if (_khrAfter.hasMatch(after) ||
          RegExp(r'៛\s*$').hasMatch(before)) {
        currency = Currency.khr;
      }

      // Value in hundredths of a unit, so "12.50" stays exact.
      final hundredths = (whole * 100 + frac) * multiplier;
      if (hundredths <= 0) continue;
      amounts.add(_Amount(m.start, hundredths, currency, multiplier > 1));
    }
    if (amounts.isEmpty) return const [];

    // An amount without a currency follows the sentence's currency, if the
    // sentence used exactly one.
    final said = amounts.map((a) => a.currency).whereType<Currency>().toSet();
    final sentenceCurrency = said.length == 1 ? said.first : null;

    // 3. Each amount belongs to the closest sale/expense word before it.
    final result = <ParsedEntry>[];
    for (var i = 0; i < markers.length; i++) {
      final start = markers[i].end;
      final end = i + 1 < markers.length ? markers[i + 1].start : text.length;
      if (end <= start) continue; // overlapping / touching words
      final inSegment =
          amounts.where((a) => a.pos >= start && a.pos < end).toList();
      if (inSegment.isEmpty) continue;
      final withCurrency = inSegment.where((a) => a.currency != null).toList();
      final chosen = withCurrency.isNotEmpty ? withCurrency : [inSegment.last];
      for (final a in chosen) {
        final entry = _toEntry(markers[i].type, a, sentenceCurrency);
        if (entry != null) result.add(entry);
      }
    }
    return result;
  }

  static ParsedEntry? _toEntry(TxnType type, _Amount a, Currency? sentence) {
    var currency = a.currency ?? sentence;
    final guessed = currency == null;
    currency ??= (a.hundredths >= 1000000 || a.hasMultiplier)
        ? Currency.khr
        : Currency.usd;
    final minor =
        currency == Currency.usd ? a.hundredths : a.hundredths ~/ 100;
    if (minor <= 0) return null;
    return ParsedEntry(
      type: type,
      originalMinor: minor,
      currency: currency,
      currencyGuessed: guessed,
    );
  }
}

class _Marker {
  _Marker(this.start, this.end, this.type);
  final int start;
  final int end;
  final TxnType type;
}

class _Amount {
  _Amount(this.pos, this.hundredths, this.currency, this.hasMultiplier);
  final int pos;
  final int hundredths;
  final Currency? currency;
  final bool hasMultiplier;
}
