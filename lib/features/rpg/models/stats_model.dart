class StatsModel {
  final int health;
  final int attack;
  final int defense;
  final double attackSpeed;
  final double critChance;
  final double critMultiplier;

  const StatsModel({
    required this.health,
    required this.attack,
    required this.defense,
    required this.attackSpeed,
    required this.critChance,
    required this.critMultiplier,
  });

  factory StatsModel.empty() {
    return const StatsModel(
      health: 0,
      attack: 0,
      defense: 0,
      attackSpeed: 0,
      critChance: 0,
      critMultiplier: 0,
    );
  }

  StatsModel copyWith({
    int? health,
    int? attack,
    int? defense,
    double? attackSpeed,
    double? critChance,
    double? critMultiplier,
  }) {
    return StatsModel(
      health: health ?? this.health,
      attack: attack ?? this.attack,
      defense: defense ?? this.defense,
      attackSpeed: attackSpeed ?? this.attackSpeed,
      critChance: critChance ?? this.critChance,
      critMultiplier: critMultiplier ?? this.critMultiplier,
    );
  }

  StatsModel operator +(StatsModel other) {
    return StatsModel(
      health: health + other.health,
      attack: attack + other.attack,
      defense: defense + other.defense,
      attackSpeed: attackSpeed + other.attackSpeed,
      critChance: critChance + other.critChance,
      critMultiplier: critMultiplier + other.critMultiplier,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'health': health,
      'attack': attack,
      'defense': defense,
      'attackSpeed': attackSpeed,
      'critChance': critChance,
      'critMultiplier': critMultiplier,
    };
  }

  factory StatsModel.fromMap(Map<String, dynamic>? map) {
    if (map == null) {
      return StatsModel.empty();
    }

    return StatsModel(
      health: (map['health'] ?? 0).toInt(),
      attack: (map['attack'] ?? 0).toInt(),
      defense: (map['defense'] ?? 0).toInt(),
      attackSpeed: (map['attackSpeed'] ?? 0).toDouble(),
      critChance: (map['critChance'] ?? 0).toDouble(),
      critMultiplier: (map['critMultiplier'] ?? 0).toDouble(),
    );
  }
}