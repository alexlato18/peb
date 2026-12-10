import 'dart:math';

import '../models/monster_model.dart';
import '../models/stats_model.dart';

class BattleTurnLog {
  final int turn;
  final int wave;
  final String monsterName;
  final String monsterSpriteAsset;
  final String attackerName;
  final String defenderName;
  final int damage;
  final bool critical;
  final int playerRemainingHealth;
  final int playerMaxHealth;
  final int monsterRemainingHealth;
  final int monsterMaxHealth;
  final bool playerAttacked;

  const BattleTurnLog({
    required this.turn,
    required this.wave,
    required this.monsterName,
    required this.monsterSpriteAsset,
    required this.attackerName,
    required this.defenderName,
    required this.damage,
    required this.critical,
    required this.playerRemainingHealth,
    required this.playerMaxHealth,
    required this.monsterRemainingHealth,
    required this.monsterMaxHealth,
    required this.playerAttacked,
  });
}

class BattleResult {
  final bool playerWon;
  final int monstersDefeated;
  final int coinsEarned;
  final List<BattleTurnLog> logs;

  const BattleResult({
    required this.playerWon,
    required this.monstersDefeated,
    required this.coinsEarned,
    required this.logs,
  });
}

class DamageResult {
  final int damage;
  final bool critical;

  const DamageResult({
    required this.damage,
    required this.critical,
  });
}

class BattleService {
  final Random _random;

  BattleService({
    Random? random,
  }) : _random = random ?? Random();

  DamageResult calculateDamage({
    required StatsModel attackerStats,
    required StatsModel defenderStats,
  }) {
    final randomMultiplier = 0.8 + _random.nextDouble() * 0.4;

    final rawDamage = attackerStats.attack * randomMultiplier;
    final reducedDamage = rawDamage - defenderStats.defense;

    var damage = reducedDamage.round();

    if (damage < 1) {
      damage = 1;
    }

    final isCritical = _random.nextDouble() <= attackerStats.critChance;

    if (isCritical) {
      damage = (damage * attackerStats.critMultiplier).round();
    }

    return DamageResult(
      damage: damage,
      critical: isCritical,
    );
  }

  BattleResult runDailyBattle({
    required String playerName,
    required StatsModel playerStats,
  }) {
    var currentPlayerHealth = playerStats.health;
    var monstersDefeated = 0;
    var coinsEarned = 0;
    var wave = 1;
    var turnCounter = 1;

    final logs = <BattleTurnLog>[];

    while (currentPlayerHealth > 0) {
      final monster = MonsterModel.generateForWave(wave);
      var currentMonsterHealth = monster.stats.health;

      final playerStarts = playerStats.attackSpeed >= monster.stats.attackSpeed;

      while (currentPlayerHealth > 0 && currentMonsterHealth > 0) {
        if (playerStarts) {
          final playerHit = calculateDamage(
            attackerStats: playerStats,
            defenderStats: monster.stats,
          );

          currentMonsterHealth -= playerHit.damage;

          if (currentMonsterHealth < 0) {
            currentMonsterHealth = 0;
          }

          logs.add(
  BattleTurnLog(
    turn: turnCounter,
    wave: wave,
    monsterName: monster.name,
    monsterSpriteAsset: monster.spriteAsset,
    attackerName: playerName,
    defenderName: monster.name,
    damage: playerHit.damage,
    critical: playerHit.critical,
    playerRemainingHealth: currentPlayerHealth,
    playerMaxHealth: playerStats.health,
    monsterRemainingHealth: currentMonsterHealth,
    monsterMaxHealth: monster.stats.health,
    playerAttacked: true,
  ),
);

          turnCounter++;

          if (currentMonsterHealth <= 0) {
            break;
          }

          final monsterHit = calculateDamage(
            attackerStats: monster.stats,
            defenderStats: playerStats,
          );

          currentPlayerHealth -= monsterHit.damage;

          if (currentPlayerHealth < 0) {
            currentPlayerHealth = 0;
          }

          logs.add(
  BattleTurnLog(
    turn: turnCounter,
    wave: wave,
    monsterName: monster.name,
    monsterSpriteAsset: monster.spriteAsset,
    attackerName: monster.name,
    defenderName: playerName,
    damage: monsterHit.damage,
    critical: monsterHit.critical,
    playerRemainingHealth: currentPlayerHealth,
    playerMaxHealth: playerStats.health,
    monsterRemainingHealth: currentMonsterHealth,
    monsterMaxHealth: monster.stats.health,
    playerAttacked: false,
  ),
);

          turnCounter++;
        } else {
          final monsterHit = calculateDamage(
            attackerStats: monster.stats,
            defenderStats: playerStats,
          );

          currentPlayerHealth -= monsterHit.damage;

          if (currentPlayerHealth < 0) {
            currentPlayerHealth = 0;
          }

          logs.add(
  BattleTurnLog(
    turn: turnCounter,
    wave: wave,
    monsterName: monster.name,
    monsterSpriteAsset: monster.spriteAsset,
    attackerName: monster.name,
    defenderName: playerName,
    damage: monsterHit.damage,
    critical: monsterHit.critical,
    playerRemainingHealth: currentPlayerHealth,
    playerMaxHealth: playerStats.health,
    monsterRemainingHealth: currentMonsterHealth,
    monsterMaxHealth: monster.stats.health,
    playerAttacked: false,
  ),
);

          turnCounter++;

          if (currentPlayerHealth <= 0) {
            break;
          }

          final playerHit = calculateDamage(
            attackerStats: playerStats,
            defenderStats: monster.stats,
          );

          currentMonsterHealth -= playerHit.damage;

          if (currentMonsterHealth < 0) {
            currentMonsterHealth = 0;
          }

          logs.add(
  BattleTurnLog(
    turn: turnCounter,
    wave: wave,
    monsterName: monster.name,
    monsterSpriteAsset: monster.spriteAsset,
    attackerName: playerName,
    defenderName: monster.name,
    damage: playerHit.damage,
    critical: playerHit.critical,
    playerRemainingHealth: currentPlayerHealth,
    playerMaxHealth: playerStats.health,
    monsterRemainingHealth: currentMonsterHealth,
    monsterMaxHealth: monster.stats.health,
    playerAttacked: true,
  ),
);

          turnCounter++;
        }
      }

      if (currentPlayerHealth > 0 && currentMonsterHealth <= 0) {
        monstersDefeated++;
        coinsEarned += monster.coinsReward;
        wave++;
      } else {
        break;
      }

      if (wave > 100) {
        break;
      }
    }

    return BattleResult(
      playerWon: false,
      monstersDefeated: monstersDefeated,
      coinsEarned: coinsEarned,
      logs: logs,
    );
  }
}