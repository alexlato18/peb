import 'character_class.dart';
import 'stats_model.dart';

class RpgCharacterModel {
  final String userId;
  final CharacterClass characterClass;
  final int level;
  final int xp;
  final StatsModel baseStats;
  final DateTime createdAt;
  final DateTime updatedAt;

  const RpgCharacterModel({
    required this.userId,
    required this.characterClass,
    required this.level,
    required this.xp,
    required this.baseStats,
    required this.createdAt,
    required this.updatedAt,
  });

  int get xpNeededForNextLevel {
    return 100 + (level * 50);
  }

  bool get canLevelUp {
    return xp >= xpNeededForNextLevel;
  }

  /// Pasivas IRL: no crean efectos automáticos ni historiales.
  static const int bardSaveUnlockLevel = 20;
  static const int warriorTwoArrowsUnlockLevel = 20;

  bool get canBardSaveIrl =>
      characterClass == CharacterClass.bard && level >= bardSaveUnlockLevel;

  /// La dificultad baja un punto cada cinco niveles después del 20.
  /// Mínimo 2 para no convertir la tirada en un éxito garantizado.
  int get bardSaveDc =>
      (16 - ((level - bardSaveUnlockLevel) ~/ 10)).clamp(2, 20).toInt();

  bool get needsTwoArrows =>
      characterClass == CharacterClass.warrior &&
      level >= warriorTwoArrowsUnlockLevel;

  /// 1/2/3/4/5 flechas por día en niveles 1/10/20/30/40.
  int get archerDailyArrows => characterClass == CharacterClass.archer
      ? (1 + ((level - 1) ~/ 5)).clamp(1, 20).toInt()
      : 0;

  StatsModel get levelBonusStats {
    final levelsGained = level - 1;

    switch (characterClass) {
      case CharacterClass.warrior:
        return StatsModel(
          health: levelsGained * 12,
          attack: levelsGained * 3,
          defense: levelsGained * 2,
          attackSpeed: levelsGained * 0.01,
          critChance: levelsGained * 0.001,
          critMultiplier: 0,
        );

      case CharacterClass.archer:
        return StatsModel(
          health: levelsGained * 7,
          attack: levelsGained * 2,
          defense: levelsGained,
          attackSpeed: levelsGained * 0.025,
          critChance: levelsGained * 0.0015,
          critMultiplier: 0,
        );

      case CharacterClass.bard:
        return StatsModel(
          health: levelsGained * 7,
          attack: levelsGained * 1,
          defense: levelsGained * 1,
          attackSpeed: levelsGained * 0.02,
          critChance: levelsGained * 0.001,
          critMultiplier: 0,
        );

      case CharacterClass.rogue:
        return StatsModel(
          health: levelsGained * 6,
          attack: levelsGained * 2,
          defense: 0,
          attackSpeed: levelsGained * 0.03,
          critChance: levelsGained * 0.002,
          critMultiplier: 0,
        );

      case CharacterClass.mage:
        return StatsModel(
          health: levelsGained * 5,
          attack: levelsGained * 3,
          defense: 0,
          attackSpeed: levelsGained * 0.01,
          critChance: levelsGained * 0.001,
          critMultiplier: 0,
        );
    }
  }

  StatsModel get statsWithoutItems {
    return baseStats + levelBonusStats;
  }

  double get bardMarketDiscount {
    if (characterClass != CharacterClass.bard) return 0;

    if (level >= 20) return 0.20;
    if (level >= 10) return 0.15;
    return 0.10;
  }

  double get bardCasinoBonus {
    if (characterClass != CharacterClass.bard) return 0;

    if (level >= 20) return 0.15;
    if (level >= 10) return 0.10;
    return 0.05;
  }

  int get rogueWeeklyStealAmount {
    if (characterClass != CharacterClass.rogue) return 0;

    return 25 + (level * 25);
  }

  RpgCharacterModel copyWith({
    String? userId,
    CharacterClass? characterClass,
    int? level,
    int? xp,
    StatsModel? baseStats,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return RpgCharacterModel(
      userId: userId ?? this.userId,
      characterClass: characterClass ?? this.characterClass,
      level: level ?? this.level,
      xp: xp ?? this.xp,
      baseStats: baseStats ?? this.baseStats,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'characterClass': characterClass.id,
      'level': level,
      'xp': xp,
      'baseStats': baseStats.toMap(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory RpgCharacterModel.fromMap(Map<String, dynamic> map) {
    return RpgCharacterModel(
      userId: map['userId'] ?? '',
      characterClass: CharacterClassExtension.fromId(
        map['characterClass'] ?? 'warrior',
      ),
      level: (map['level'] ?? 1).toInt(),
      xp: (map['xp'] ?? 0).toInt(),
      baseStats: StatsModel.fromMap(map['baseStats']),
      createdAt: DateTime.tryParse(map['createdAt'] ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(map['updatedAt'] ?? '') ?? DateTime.now(),
    );
  }

  factory RpgCharacterModel.create({
    required String userId,
    required CharacterClass characterClass,
  }) {
    final now = DateTime.now();

    return RpgCharacterModel(
      userId: userId,
      characterClass: characterClass,
      level: 1,
      xp: 0,
      baseStats: _initialStatsForClass(characterClass),
      createdAt: now,
      updatedAt: now,
    );
  }

  static StatsModel _initialStatsForClass(CharacterClass characterClass) {
    switch (characterClass) {
      case CharacterClass.warrior:
        return const StatsModel(
          health: 140,
          attack: 16,
          defense: 8,
          attackSpeed: 1.00,
          critChance: 0.05,
          critMultiplier: 2.0,
        );

      case CharacterClass.archer:
        return const StatsModel(
          health: 105,
          attack: 13,
          defense: 5,
          attackSpeed: 1.15,
          critChance: 0.12,
          critMultiplier: 2.0,
        );

      case CharacterClass.bard:
        return const StatsModel(
          health: 100,
          attack: 10,
          defense: 5,
          attackSpeed: 1.05,
          critChance: 0.07,
          critMultiplier: 2.0,
        );

      case CharacterClass.rogue:
        return const StatsModel(
          health: 90,
          attack: 12,
          defense: 4,
          attackSpeed: 1.25,
          critChance: 0.15,
          critMultiplier: 2.0,
        );

      case CharacterClass.mage:
        return const StatsModel(
          health: 80,
          attack: 15,
          defense: 3,
          attackSpeed: 0.95,
          critChance: 0.08,
          critMultiplier: 2.0,
        );
    }
  }
}