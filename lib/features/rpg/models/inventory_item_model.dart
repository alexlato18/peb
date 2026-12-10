class InventoryItemModel {
  final String id;
  final String itemDefinitionId;
  final int itemLevel;
  final int quantity;
  final bool equipped;
  final String? equippedSlot;
  final DateTime acquiredAt;

  const InventoryItemModel({
    required this.id,
    required this.itemDefinitionId,
    required this.itemLevel,
    required this.quantity,
    required this.equipped,
    required this.equippedSlot,
    required this.acquiredAt,
  });

  bool get isEquippedAsWeapon => equipped && equippedSlot == 'weapon';
  bool get isEquippedAsArmor => equipped && equippedSlot == 'armor';
  bool get isEquippedAsAmulet => equipped && equippedSlot == 'amulet';
  bool get isEquippedAsRing1 => equipped && equippedSlot == 'ring_1';
  bool get isEquippedAsRing2 => equipped && equippedSlot == 'ring_2';

  bool get isEquippedAsRing {
    return isEquippedAsRing1 || isEquippedAsRing2;
  }

  InventoryItemModel copyWith({
    String? id,
    String? itemDefinitionId,
    int? itemLevel,
    int? quantity,
    bool? equipped,
    String? equippedSlot,
    bool clearEquippedSlot = false,
    DateTime? acquiredAt,
  }) {
    return InventoryItemModel(
      id: id ?? this.id,
      itemDefinitionId: itemDefinitionId ?? this.itemDefinitionId,
      itemLevel: itemLevel ?? this.itemLevel,
      quantity: quantity ?? this.quantity,
      equipped: equipped ?? this.equipped,
      equippedSlot: clearEquippedSlot
          ? null
          : equippedSlot ?? this.equippedSlot,
      acquiredAt: acquiredAt ?? this.acquiredAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'itemDefinitionId': itemDefinitionId,
      'itemLevel': itemLevel,
      'quantity': quantity,
      'equipped': equipped,
      'equippedSlot': equippedSlot,
      'acquiredAt': acquiredAt.toIso8601String(),
    };
  }

  factory InventoryItemModel.fromMap(Map<String, dynamic> map) {
    return InventoryItemModel(
      id: map['id'] ?? '',
      itemDefinitionId: map['itemDefinitionId'] ?? '',
      itemLevel: (map['itemLevel'] ?? 1).toInt(),
      quantity: (map['quantity'] ?? 1).toInt(),
      equipped: map['equipped'] ?? false,
      equippedSlot: map['equippedSlot'],
      acquiredAt: DateTime.tryParse(map['acquiredAt'] ?? '') ?? DateTime.now(),
    );
  }

  factory InventoryItemModel.create({
    required String id,
    required String itemDefinitionId,
    required int itemLevel,
    int quantity = 1,
  }) {
    return InventoryItemModel(
      id: id,
      itemDefinitionId: itemDefinitionId,
      itemLevel: itemLevel < 1 ? 1 : itemLevel,
      quantity: quantity,
      equipped: false,
      equippedSlot: null,
      acquiredAt: DateTime.now(),
    );
  }
}