class RogueStealModel {
  final String id;
  final String rogueUserId;
  final String targetUserId;
  final int coinsStolen;
  final int rogueLevel;
  final String weekKey;
  final DateTime createdAt;

  const RogueStealModel({
    required this.id,
    required this.rogueUserId,
    required this.targetUserId,
    required this.coinsStolen,
    required this.rogueLevel,
    required this.weekKey,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'rogueUserId': rogueUserId,
      'targetUserId': targetUserId,
      'coinsStolen': coinsStolen,
      'rogueLevel': rogueLevel,
      'weekKey': weekKey,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory RogueStealModel.fromMap(Map<String, dynamic> map) {
    return RogueStealModel(
      id: map['id'] ?? '',
      rogueUserId: map['rogueUserId'] ?? '',
      targetUserId: map['targetUserId'] ?? '',
      coinsStolen: (map['coinsStolen'] ?? 0).toInt(),
      rogueLevel: (map['rogueLevel'] ?? 1).toInt(),
      weekKey: map['weekKey'] ?? '',
      createdAt: DateTime.tryParse(map['createdAt'] ?? '') ?? DateTime.now(),
    );
  }
}