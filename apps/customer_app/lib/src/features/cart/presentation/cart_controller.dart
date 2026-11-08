import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../catalog/domain/models.dart';

class CartItem {
  final ProductItem product;
  final int quantity;

  const CartItem({required this.product, required this.quantity});

  int get subtotalKhr => product.priceKhr * quantity;
  double get subtotalUsd => product.priceUsd * quantity;
}

class CartState {
  final List<CartItem> items;
  final int deliveryFeeKhr;
  final double deliveryFeeUsd;

  const CartState({
    this.items = const [],
    this.deliveryFeeKhr = 3000,
    this.deliveryFeeUsd = 0.75,
  });

  int get itemsSubtotalKhr => items.fold(0, (sum, i) => sum + i.subtotalKhr);
  double get itemsSubtotalUsd => items.fold(0.0, (sum, i) => sum + i.subtotalUsd);

  int get totalAmountKhr => itemsSubtotalKhr + (items.isEmpty ? 0 : deliveryFeeKhr);
  double get totalAmountUsd => itemsSubtotalUsd + (items.isEmpty ? 0.0 : deliveryFeeUsd);

  int get totalItems => items.fold(0, (sum, i) => sum + i.quantity);
  String get formattedTotal =>
      '${totalAmountKhr.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')} ៛ (\$${totalAmountUsd.toStringAsFixed(2)})';

  int get platformFeeKhr => 0; // Strictly 0
  double get platformFeeUsd => 0.0; // Strictly 0
}

class CartNotifier extends Notifier<CartState> {
  @override
  CartState build() => const CartState();

  void addProduct(ProductItem product) {
    final existingIndex = state.items.indexWhere((i) => i.product.id == product.id);
    if (existingIndex >= 0) {
      final updated = List<CartItem>.from(state.items);
      final current = updated[existingIndex];
      updated[existingIndex] = CartItem(product: product, quantity: current.quantity + 1);
      state = CartState(items: updated);
    } else {
      state = CartState(items: [...state.items, CartItem(product: product, quantity: 1)]);
    }
  }

  void removeProduct(String productId) {
    final existingIndex = state.items.indexWhere((i) => i.product.id == productId);
    if (existingIndex >= 0) {
      final updated = List<CartItem>.from(state.items);
      final current = updated[existingIndex];
      if (current.quantity > 1) {
        updated[existingIndex] = CartItem(product: current.product, quantity: current.quantity - 1);
      } else {
        updated.removeAt(existingIndex);
      }
      state = CartState(items: updated);
    }
  }

  void clearCart() {
    state = const CartState(items: []);
  }
}

final cartProvider = NotifierProvider<CartNotifier, CartState>(CartNotifier.new);
