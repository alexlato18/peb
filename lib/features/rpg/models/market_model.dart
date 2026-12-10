class MarketItemModel {
  final String itemDefinitionId;
  final int itemLevel;
  final int price;
  final bool purchased;

  const MarketItemModel({
    required this.itemDefinitionId,
    required this.itemLevel,
    required this.price,
    required this.purchased,
  });

  MarketItemModel copyWith({
    String? itemDefinitionId,
    int? itemLevel,
    int? price,
    bool? purchased,
  }) {
    return MarketItemModel(
      itemDefinitionId: itemDefinitionId ?? this.itemDefinitionId,
      itemLevel: itemLevel ?? this.itemLevel,
      price: price ?? this.price,
      purchased: purchased ?? this.purchased,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'itemDefinitionId': itemDefinitionId,
      'itemLevel': itemLevel,
      'price': price,
      'purchased': purchased,
    };
  }

  factory MarketItemModel.fromMap(Map<String, dynamic> map) {
    return MarketItemModel(
      itemDefinitionId: map['itemDefinitionId'] ?? '',
      itemLevel: (map['itemLevel'] ?? 1).toInt(),
      price: (map['price'] ?? 0).toInt(),
      purchased: map['purchased'] ?? false,
    );
  }
}

class MarketModel {
  final String userId;
  final String dateKey;
  final int rerollsToday;
  final List<MarketItemModel> items;
  final DateTime updatedAt;

  const MarketModel({
    required this.userId,
    required this.dateKey,
    required this.rerollsToday,
    required this.items,
    required this.updatedAt,
  });

  MarketModel copyWith({
    String? userId,
    String? dateKey,
    int? rerollsToday,
    List<MarketItemModel>? items,
    DateTime? updatedAt,
  }) {
    return MarketModel(
      userId: userId ?? this.userId,
      dateKey: dateKey ?? this.dateKey,
      rerollsToday: rerollsToday ?? this.rerollsToday,
      items: items ?? this.items,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'dateKey': dateKey,
      'rerollsToday': rerollsToday,
      'items': items.map((item) => item.toMap()).toList(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory MarketModel.fromMap(Map<String, dynamic> map) {
    final rawItems = map['items'];

    return MarketModel(
      userId: map['userId'] ?? '',
      dateKey: map['dateKey'] ?? '',
      rerollsToday: (map['rerollsToday'] ?? 0).toInt(),
      items: rawItems is List
          ? rawItems
              .whereType<Map>()
              .map(
                (item) => MarketItemModel.fromMap(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
          : [],
      updatedAt: DateTime.tryParse(map['updatedAt'] ?? '') ?? DateTime.now(),
    );
  }
}