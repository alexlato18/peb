class CasinoLogModel {
  final String id;
  final String userId;
  final String game;
  final int bet;
  final int payout;
  final int profit;
  final String result;
  final DateTime createdAt;

  const CasinoLogModel({
    required this.id,
    required this.userId,
    required this.game,
    required this.bet,
    required this.payout,
    required this.profit,
    required this.result,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'game': game,
      'bet': bet,
      'payout': payout,
      'profit': profit,
      'result': result,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory CasinoLogModel.fromMap(Map<String, dynamic> map) {
    return CasinoLogModel(
      id: map['id'] ?? '',
      userId: map['userId'] ?? '',
      game: map['game'] ?? '',
      bet: (map['bet'] ?? 0).toInt(),
      payout: (map['payout'] ?? 0).toInt(),
      profit: (map['profit'] ?? 0).toInt(),
      result: map['result'] ?? '',
      createdAt: DateTime.tryParse(map['createdAt'] ?? '') ?? DateTime.now(),
    );
  }
}