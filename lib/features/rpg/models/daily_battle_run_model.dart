class DailyBattleRunModel {
  final String id;
  final String userId;
  final String dateKey;
  final int monstersDefeated;
  final int coinsEarned;
  final int characterLevel;
  final String characterClass;
  final DateTime createdAt;

  const DailyBattleRunModel({
    required this.id,
    required this.userId,
    required this.dateKey,
    required this.monstersDefeated,
    required this.coinsEarned,
    required this.characterLevel,
    required this.characterClass,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'dateKey': dateKey,
      'monstersDefeated': monstersDefeated,
      'coinsEarned': coinsEarned,
      'characterLevel': characterLevel,
      'characterClass': characterClass,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory DailyBattleRunModel.fromMap(Map<String, dynamic> map) {
    return DailyBattleRunModel(
      id: map['id'] ?? '',
      userId: map['userId'] ?? '',
      dateKey: map['dateKey'] ?? '',
      monstersDefeated: (map['monstersDefeated'] ?? 0).toInt(),
      coinsEarned: (map['coinsEarned'] ?? 0).toInt(),
      characterLevel: (map['characterLevel'] ?? 1).toInt(),
      characterClass: map['characterClass'] ?? '',
      createdAt: DateTime.tryParse(map['createdAt'] ?? '') ?? DateTime.now(),
    );
  }
}