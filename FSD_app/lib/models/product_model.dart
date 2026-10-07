class Product {
  final String id;
  final String name;
  final String category;
  final double price;
  int stock;
  final int minStock;
  final String? sku;

  Product({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.stock,
    required this.minStock,
    this.sku,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      category: json['category'] ?? 'Umum',
      price: (json['price'] as num).toDouble(),
      stock: json['stock'] ?? 0,
      minStock: json['min_stock'] ?? 5,
      sku: json['sku'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'category': category,
      'price': price,
      'stock': stock,
      'min_stock': minStock,
      if (sku != null) 'sku': sku,
    };
  }

  Product copyWith({
    String? id,
    String? name,
    String? category,
    double? price,
    int? stock,
    int? minStock,
    String? sku,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      price: price ?? this.price,
      stock: stock ?? this.stock,
      minStock: minStock ?? this.minStock,
      sku: sku ?? this.sku,
    );
  }

  /// Status indikator stok
  StockStatus get stockStatus {
    if (stock <= 0) return StockStatus.empty;
    if (stock < minStock) return StockStatus.low;
    return StockStatus.safe;
  }
}

enum StockStatus { empty, low, safe }
