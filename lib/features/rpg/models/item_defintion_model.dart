import 'stats_model.dart';

enum ItemTier {
  common,
  uncommon,
  rare,
  epic,
  legendary,
}

extension ItemTierExtension on ItemTier {
  String get id {
    switch (this) {
      case ItemTier.common:
        return 'common';
      case ItemTier.uncommon:
        return 'uncommon';
      case ItemTier.rare:
        return 'rare';
      case ItemTier.epic:
        return 'epic';
      case ItemTier.legendary:
        return 'legendary';
    }
  }

  String get displayName {
    switch (this) {
      case ItemTier.common:
        return 'Común';
      case ItemTier.uncommon:
        return 'Poco común';
      case ItemTier.rare:
        return 'Raro';
      case ItemTier.epic:
        return 'Épico';
      case ItemTier.legendary:
        return 'Legendario';
    }
  }

  static ItemTier fromId(String id) {
    switch (id) {
      case 'common':
        return ItemTier.common;
      case 'uncommon':
        return ItemTier.uncommon;
      case 'rare':
        return ItemTier.rare;
      case 'epic':
        return ItemTier.epic;
      case 'legendary':
        return ItemTier.legendary;
      default:
        return ItemTier.common;
    }
  }
}

enum ItemType {
  equipment,
  consumable,
}

/// Cada consumible tiene UNA función, no todos son buffs de combate.
enum ConsumableEffect {
  battleBuff,
  grantXp,
  grantCoins,
  freeMarketReroll,
  manual,
}


extension ItemTypeExtension on ItemType {
  String get id {
    switch (this) {
      case ItemType.equipment:
        return 'equipment';
      case ItemType.consumable:
        return 'consumable';
    }
  }

  String get displayName {
    switch (this) {
      case ItemType.equipment:
        return 'Equipo';
      case ItemType.consumable:
        return 'Consumible';
    }
  }

  static ItemType fromId(String id) {
    switch (id) {
      case 'equipment':
        return ItemType.equipment;
      case 'consumable':
        return ItemType.consumable;
      default:
        return ItemType.equipment;
    }
  }
}

enum EquipmentSlot {
  weapon,
  armor,
  amulet,
  ring,
}

extension EquipmentSlotExtension on EquipmentSlot {
  String get id {
    switch (this) {
      case EquipmentSlot.weapon:
        return 'weapon';
      case EquipmentSlot.armor:
        return 'armor';
      case EquipmentSlot.amulet:
        return 'amulet';
      case EquipmentSlot.ring:
        return 'ring';
    }
  }

  String get displayName {
    switch (this) {
      case EquipmentSlot.weapon:
        return 'Arma';
      case EquipmentSlot.armor:
        return 'Armadura';
      case EquipmentSlot.amulet:
        return 'Amuleto';
      case EquipmentSlot.ring:
        return 'Anillo';
    }
  }

  static EquipmentSlot? fromId(String? id) {
    switch (id) {
      case 'weapon':
        return EquipmentSlot.weapon;
      case 'armor':
        return EquipmentSlot.armor;
      case 'amulet':
        return EquipmentSlot.amulet;
      case 'ring':
        return EquipmentSlot.ring;
      default:
        return null;
    }
  }
}

class ItemDefinitionModel {
  final String id;
  final String name;
  final String description;
  final ItemTier tier;
  final ItemType type;
  final EquipmentSlot? slot;
  final int basePrice;
  final StatsModel stats;
  final ConsumableEffect consumableEffect;
  /// XP, monedas o número de rerolls. Cero para buff y efectos manuales.
  final int effectAmount;

  const ItemDefinitionModel({
    required this.id,
    required this.name,
    required this.description,
    required this.tier,
    required this.type,
    required this.slot,
    required this.basePrice,
    required this.stats,
    this.consumableEffect = ConsumableEffect.battleBuff,
    this.effectAmount = 0,
  });

  double multiplierForLevel(int level) {
    final safeLevel = level < 1 ? 1 : level;

    final tierBonus = switch (tier) {
      ItemTier.common => 1.00,
      ItemTier.uncommon => 1.08,
      ItemTier.rare => 1.18,
      ItemTier.epic => 1.32,
      ItemTier.legendary => 1.50,
    };

    return (1 + ((safeLevel - 1) * 0.10)) * tierBonus;
  }

  StatsModel statsForLevel(int level) {
    final multiplier = multiplierForLevel(level);

    int scaleInt(int value) {
      if (value == 0) return 0;
      return (value * multiplier).round().clamp(1, 999999);
    }

    double scaleDouble(double value) {
      if (value == 0) return 0;
      return value * multiplier;
    }

    return StatsModel(
      health: scaleInt(stats.health),
      attack: scaleInt(stats.attack),
      defense: scaleInt(stats.defense),
      attackSpeed: scaleDouble(stats.attackSpeed),
      critChance: scaleDouble(stats.critChance).clamp(0.0, 0.65),
      critMultiplier: scaleDouble(stats.critMultiplier),
    );
  }

  int priceForLevel(int level) {
    final safeLevel = level < 1 ? 1 : level;

    final tierPriceMultiplier = switch (tier) {
      ItemTier.common => 1.00,
      ItemTier.uncommon => 1.25,
      ItemTier.rare => 1.70,
      ItemTier.epic => 2.40,
      ItemTier.legendary => 3.50,
    };

    final levelMultiplier = 1 + ((safeLevel - 1) * 0.14);

    return (basePrice * levelMultiplier * tierPriceMultiplier).round();
  }
}