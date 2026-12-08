class Menu {
  const Menu({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.categoryId,
    required this.categoryName,
    required this.imageUrl,
  });

  final int id;
  final String name;
  final String description;
  final int price;
  final int categoryId;
  final String categoryName;
  final String imageUrl;

  factory Menu.fromJson(Map<String, dynamic> json) {
    return Menu(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      price: _asInt(json['price']),
      categoryId: _asInt(json['category_id']),
      categoryName: json['category_name']?.toString() ?? '',
      imageUrl: (json['image_url'] ?? json['image'])?.toString() ?? '',
    );
  }

  Map<String, dynamic> toDetailMap() => {
    'id': id,
    'name': name,
    'description': description,
    'desc': description,
    'price': price,
    'category_id': categoryId,
    'category': categoryName,
    'image_url': imageUrl,
    'image': imageUrl,
  };

  static int _asInt(dynamic value) {
    if (value is num) return value.toInt();
    final text = value?.toString() ?? '';
    return int.tryParse(text) ?? double.tryParse(text)?.toInt() ?? 0;
  }
}
