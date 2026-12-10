import 'package:peb/features/rpg/models/stats_model.dart';

class MonsterModel {
  final String id;
  final String name;
  final int wave;
  final StatsModel stats;
  final int coinsReward;
  final String spriteAsset;

  const MonsterModel({
    required this.id,
    required this.name,
    required this.wave,
    required this.stats,
    required this.coinsReward,
    required this.spriteAsset,
  });

  factory MonsterModel.generateForWave(int wave) {
    return MonsterModel(
      id: 'monster_wave_$wave',
      name: _nameForWave(wave),
      wave: wave,
      stats: StatsModel(
        health: 25 + (wave * 12),
        attack: 4 + (wave * 2),
        defense: 1 + (wave ~/ 2),
        attackSpeed: 1.0 + (wave * 0.01),
        critChance: 0.03 + (wave * 0.001),
        critMultiplier: 2.0,
      ),
      coinsReward: 8 + (wave * 5),
      spriteAsset: _spriteForWave(wave),
    );
  }

  static String _spriteForWave(int wave) {
    if (wave % 10 == 0) {
      return 'lib/assets/rpg/monsters/boss.png';
    }

    if (wave % 5 == 0) {
      return 'lib/assets/rpg/monsters/elite.png';
    }

    final sprites = [
      'lib/assets/rpg/monsters/slime.png',
      'lib/assets/rpg/monsters/goblin.png',
      'lib/assets/rpg/monsters/bat.png',
      'lib/assets/rpg/monsters/skeleton.png',
      'lib/assets/rpg/monsters/wolf.png',
      'lib/assets/rpg/monsters/bandit.png',
      'lib/assets/rpg/monsters/spider.png',
      'lib/assets/rpg/monsters/orc.png',
    ];

    return sprites[(wave - 1) % sprites.length];
  }

  static String _nameForWave(int wave) {
    if (wave % 10 == 0) {
      return 'Jefe oscuro nivel $wave';
    }

    if (wave % 5 == 0) {
      return 'Monstruo élite nivel $wave';
    }

    final names = [
      'Slime',
      'Goblin',
      'Murciélago',
      'Esqueleto',
      'Lobo salvaje',
      'Bandido',
      'Araña gigante',
      'Orco menor',
    ];

    return '${names[(wave - 1) % names.length]} nivel $wave';
  }
}