import 'package:angkor_business/data/models.dart';
import 'package:angkor_business/logic/record_parser.dart';
import 'package:flutter_test/flutter_test.dart';

ParsedEntry sale(int minor, Currency c) =>
    ParsedEntry(type: TxnType.sale, originalMinor: minor, currency: c);
ParsedEntry expense(int minor, Currency c) =>
    ParsedEntry(type: TxnType.expense, originalMinor: minor, currency: c);

void main() {
  group('RecordParser – Khmer', () {
    test('the example sentence: sale \$250 and expense \$80', () {
      expect(
        RecordParser.parse('ថ្ងៃនេះលក់បាន 250 ដុល្លារ ចំណាយ 80 ដុល្លារ។'),
        [sale(25000, Currency.usd), expense(8000, Currency.usd)],
      );
    });

    test('Khmer digits', () {
      expect(RecordParser.parse('លក់បាន ២៥០ ដុល្លារ'),
          [sale(25000, Currency.usd)]);
    });

    test('riel with multiplier ពាន់', () {
      expect(RecordParser.parse('ចំណាយ 50 ពាន់រៀល'),
          [expense(50000, Currency.khr)]);
    });

    test('riel with ម៉ឺន and no currency word is riel', () {
      final r = RecordParser.parse('លក់បាន 15 ម៉ឺន');
      expect(r, [sale(150000, Currency.khr)]);
      expect(r.single.currencyGuessed, isTrue);
    });

    test('big number without currency is riel', () {
      expect(RecordParser.parse('លក់បាន 200,000'),
          [sale(200000, Currency.khr)]);
    });

    test('small number without currency is dollars', () {
      expect(RecordParser.parse('លក់បាន 120'), [sale(12000, Currency.usd)]);
    });

    test('amount without currency follows the sentence currency', () {
      expect(RecordParser.parse('លក់បាន 250 ដុល្លារ ចំណាយ 80'),
          [sale(25000, Currency.usd), expense(8000, Currency.usd)]);
    });

    test('quantity is not mistaken for money', () {
      expect(RecordParser.parse('លក់ទឹក 10 ដប បាន 5 ដុល្លារ'),
          [sale(500, Currency.usd)]);
    });

    test('a price word inside a sale sentence stays a sale', () {
      expect(RecordParser.parse('លក់អង្ករ ថ្លៃ 30 ដុល្លារ'),
          [sale(3000, Currency.usd)]);
    });

    test('ទិញ is an expense', () {
      expect(RecordParser.parse('ទិញទំនិញចូលហាង 40 ដុល្លារ'),
          [expense(4000, Currency.usd)]);
    });

    test('បង់ថ្លៃ is an expense', () {
      expect(RecordParser.parse('បង់ថ្លៃភ្លើង 35 ដុល្លារ'),
          [expense(3500, Currency.usd)]);
    });

    test('a question with no amount gives nothing', () {
      expect(RecordParser.parse('ខែនេះខ្ញុំចំណេញប៉ុន្មាន?'), isEmpty);
    });

    test('a number before any sale/expense word is ignored', () {
      expect(RecordParser.parse('ថ្ងៃទី 17 លក់បាន 90 ដុល្លារ'),
          [sale(9000, Currency.usd)]);
    });
  });

  group('RecordParser – English', () {
    test('sold and spent', () {
      expect(RecordParser.parse('Today I sold \$250 and spent \$80.50'),
          [sale(25000, Currency.usd), expense(8050, Currency.usd)]);
    });

    test('riel word', () {
      expect(RecordParser.parse('expense 20000 riel'),
          [expense(20000, Currency.khr)]);
    });

    test('dollar sign before number with thousands separator', () {
      expect(RecordParser.parse('sales \$1,250.75'),
          [sale(125075, Currency.usd)]);
    });

    test('word boundaries: "wholesale" is not "sale"', () {
      expect(RecordParser.parse('wholesale 40'), isEmpty);
    });

    test('no keyword gives nothing', () {
      expect(RecordParser.parse('250 dollars'), isEmpty);
    });

    test('empty input', () {
      expect(RecordParser.parse('   '), isEmpty);
    });
  });

  group('ParsedEntry', () {
    test('switching currency keeps the spoken number', () {
      expect(sale(25000, Currency.usd).withCurrency(Currency.khr),
          sale(250, Currency.khr));
      expect(sale(250, Currency.khr).withCurrency(Currency.usd),
          sale(25000, Currency.usd));
    });

    test('switching type', () {
      expect(sale(100, Currency.usd).withType(TxnType.expense),
          expense(100, Currency.usd));
    });
  });
}
