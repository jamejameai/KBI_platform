class ProductItem {
  final String id;
  final String nameKm;
  final String nameEn;
  final int priceKhr;
  final double priceUsd;
  final String imageUrl;

  const ProductItem({
    required this.id,
    required this.nameKm,
    required this.nameEn,
    required this.priceKhr,
    required this.priceUsd,
    required this.imageUrl,
  });

  String displayName(bool isKm) => isKm ? nameKm : nameEn;
  String formattedPrice() => '${priceKhr.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')} ៛ (\$${priceUsd.toStringAsFixed(2)})';
}

class Shop {
  final String id;
  final String nameKm;
  final String nameEn;
  final String categoryKm;
  final String categoryEn;
  final double rating;
  final String distance;
  final int deliveryFeeKhr;
  final double deliveryFeeUsd;
  final String bannerUrl;
  final List<ProductItem> products;

  const Shop({
    required this.id,
    required this.nameKm,
    required this.nameEn,
    required this.categoryKm,
    required this.categoryEn,
    required this.rating,
    required this.distance,
    required this.deliveryFeeKhr,
    required this.deliveryFeeUsd,
    required this.bannerUrl,
    required this.products,
  });

  String displayName(bool isKm) => isKm ? nameKm : nameEn;
  String displayCategory(bool isKm) => isKm ? categoryKm : categoryEn;
}

