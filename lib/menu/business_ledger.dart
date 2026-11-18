import '../data/models.dart';
import '../data/store.dart';
import 'menu_store.dart';

/// Writes completed menu orders into the main ANGKOR Business records, so
/// they appear in Home, Records, profit and the AI assistant like any sale.
///
/// This is the ONLY place the menu module touches [BusinessStore].
class BusinessStoreLedger implements SalesLedger {
  BusinessStoreLedger(this.store);
  final BusinessStore store;

  @override
  int? stockOf(String productId) => store.productById(productId)?.stock;

  @override
  String sellLinked(String productId, int qty, int totalCents) {
    if (totalCents <= 0) throw ArgumentError('Sale amount must be positive');
    return store.sellProduct(productId, qty, totalCents: totalCents).id;
  }

  @override
  String recordSale(int totalCents, String note) => store
      .addTxn(
        type: TxnType.sale,
        originalMinor: totalCents,
        currency: Currency.usd,
        note: note,
      )
      .id;

  @override
  void reverse(String txnId) => store.deleteTxn(txnId);
}
