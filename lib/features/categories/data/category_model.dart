class CategoryModel {
  final int id;
  final String name;

  CategoryModel({
    required this.id,
    required this.name,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: (json['id'] ?? json['categoryId'] ?? 0) is int
          ? (json['id'] ?? json['categoryId'] ?? 0)
          : int.tryParse((json['id'] ?? json['categoryId'] ?? '0').toString()) ?? 0,
      name: (json['name'] ?? json['categoryName'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
    };
  }
}