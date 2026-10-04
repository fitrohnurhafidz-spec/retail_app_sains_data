class Product {
  final String id;
  final String name;
  final String category;
  final double price;
  int stock;
  final int minStock;

  Product({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.stock,
    required this.minStock,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      category: json['category'] ?? 'Umum',
      price: (json['price'] as num).toDouble(),
      stock: json['stock'] ?? 0,
      minStock: json['min_stock'] ?? 5,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'category': category,
      'price': price,
      'stock': stock,
      'min_stock': minStock,
    };
  }
}
