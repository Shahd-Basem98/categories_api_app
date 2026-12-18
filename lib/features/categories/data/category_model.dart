enum SyncStatus {
  synced,
  pendingCreate,
  pendingUpdate,
  pendingDelete;

  static SyncStatus fromString(String? value) {
    return SyncStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => SyncStatus.synced,
    );
  }
}

class CategoryModel {
  final int id;
  final String name;
  final SyncStatus syncStatus;
  final DateTime updatedAt;
  final String? previousName;

  CategoryModel({
    required this.id,
    required this.name,
    this.syncStatus = SyncStatus.synced,
    DateTime? updatedAt,
    this.previousName,
  }) : updatedAt = updatedAt ?? DateTime.now();

  bool get isPending => syncStatus != SyncStatus.synced;

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: (json['id'] ?? json['categoryId'] ?? 0) is int
          ? (json['id'] ?? json['categoryId'] ?? 0) as int
          : int.tryParse((json['id'] ?? json['categoryId'] ?? '0').toString()) ??
              0,
      name: (json['name'] ?? json['categoryName'] ?? '').toString(),
      syncStatus: SyncStatus.fromString(json['syncStatus']?.toString()),
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      previousName: json['previousName']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
    };
  }

  Map<String, dynamic> toLocalMap() {
    return {
      'id': id,
      'name': name,
      'syncStatus': syncStatus.name,
      'updatedAt': updatedAt.toIso8601String(),
      'previousName': previousName,
    };
  }

  factory CategoryModel.fromLocalMap(Map<dynamic, dynamic> map) {
    return CategoryModel(
      id: map['id'] is int
          ? map['id'] as int
          : int.tryParse(map['id']?.toString() ?? '0') ?? 0,
      name: (map['name'] ?? '').toString(),
      syncStatus: SyncStatus.fromString(map['syncStatus']?.toString()),
      updatedAt: map['updatedAt'] != null
          ? DateTime.tryParse(map['updatedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      previousName: map['previousName']?.toString(),
    );
  }

  CategoryModel copyWith({
    int? id,
    String? name,
    SyncStatus? syncStatus,
    DateTime? updatedAt,
    String? previousName,
    bool clearPreviousName = false,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      name: name ?? this.name,
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
      previousName:
          clearPreviousName ? null : (previousName ?? this.previousName),
    );
  }
}
