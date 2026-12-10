import 'package:flutter/material.dart';
import 'package:peb/features/rpg/models/character_class.dart';

import '../models/daily_battle_run_model.dart';
import '../models/rpg_character_model.dart';
import '../services/battle_service.dart';
import '../services/daily_battle_service.dart';
import '../services/rpg_character_service.dart';

class BattleScreen extends StatefulWidget {
  const BattleScreen({
    super.key,
    required this.currentProfileId,
  });

  final String currentProfileId;

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen> {
  final RpgCharacterService _characterService = RpgCharacterService();
  final DailyBattleService _dailyBattleService = DailyBattleService();

  late Future<RpgCharacterModel?> _characterFuture;

  bool _loading = false;
  BattleResult? _lastResult;
  String? _error;

  List<BattleTurnLog> _visibleLogs = [];
  BattleTurnLog? _currentLog;
  bool _battleAnimating = false;
  bool _playerHitAnim = false;
  bool _monsterHitAnim = false;

  @override
  void initState() {
    super.initState();
    _characterFuture = _characterService.getCharacter(widget.currentProfileId);
  }

  Future<void> _startBattle() async {
    setState(() {
      _loading = true;
      _error = null;
      _lastResult = null;
      _visibleLogs = [];
      _currentLog = null;
      _battleAnimating = false;
      _playerHitAnim = false;
      _monsterHitAnim = false;
    });

    try {
      final character = await _characterService.getCharacter(
        widget.currentProfileId,
      );

      if (character == null) {
        throw Exception('No tienes personaje RPG creado.');
      }

      final result = await _dailyBattleService.runDailyBattle(
        userId: widget.currentProfileId,
        playerName: 'Jugador',
        character: character,
      );

      if (!mounted) return;

      setState(() {
        _lastResult = result;
        _visibleLogs = [];
        _currentLog = null;
        _battleAnimating = true;
      });

      final delay = result.logs.length > 100
          ? const Duration(milliseconds: 120)
          : const Duration(milliseconds: 450);

      for (final log in result.logs) {
        if (!mounted) return;

        setState(() {
          _currentLog = log;
          _visibleLogs.add(log);
          _playerHitAnim = log.playerAttacked;
          _monsterHitAnim = !log.playerAttacked;
        });

        await Future.delayed(const Duration(milliseconds: 130));

        if (!mounted) return;

        setState(() {
          _playerHitAnim = false;
          _monsterHitAnim = false;
        });

        await Future.delayed(delay);
      }

      if (!mounted) return;

      setState(() {
        _battleAnimating = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Widget _buildTodayAlreadyPlayed(DailyBattleRunModel run) {
    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            const Icon(Icons.check_circle, size: 54),
            const SizedBox(height: 12),
            const Text(
              'Batalla diaria completada',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text('Monstruos derrotados: ${run.monstersDefeated}'),
            Text('Monedas ganadas: ${run.coinsEarned}'),
            const SizedBox(height: 12),
            Text(
              'Vuelve mañana para hacer otra run.',
              style: TextStyle(
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResult(BattleResult result) {
    final logs = _battleAnimating
        ? _visibleLogs.take(80).toList()
        : result.logs.take(80).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_currentLog != null) ...[
          _AnimatedBattleArena(
            log: _currentLog!,
            playerHitAnim: _playerHitAnim,
            monsterHitAnim: _monsterHitAnim,
          ),
          const SizedBox(height: 16),
        ],
        Card(
          elevation: 3,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                const Icon(Icons.sports_martial_arts, size: 54),
                const SizedBox(height: 12),
                Text(
                  _battleAnimating ? 'Combate en curso' : 'Resultado de la run',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text('Monstruos derrotados: ${result.monstersDefeated}'),
                Text('Monedas ganadas: ${result.coinsEarned}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Registro de combate',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        if (result.logs.length > 80)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Mostrando los primeros 80 turnos de ${result.logs.length}.',
              style: TextStyle(
                color: Colors.grey.shade700,
              ),
            ),
          ),
        for (final log in logs)
          Card(
            child: ListTile(
              dense: true,
              leading: CircleAvatar(
                child: Text(log.turn.toString()),
              ),
              title: Text(
                '${log.attackerName} golpea a ${log.defenderName}',
              ),
              subtitle: Text(
                '${log.damage} daño'
                '${log.critical ? ' — CRÍTICO' : ''}'
                ' — Jugador: ${log.playerRemainingHealth}/${log.playerMaxHealth}'
                ' — Monstruo: ${log.monsterRemainingHealth}/${log.monsterMaxHealth}',
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCharacterSummary(RpgCharacterModel character) {
    final stats = character.statsWithoutItems;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${character.characterClass.displayName} nivel ${character.level}',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Text('Vida: ${stats.health}'),
            Text('Ataque: ${stats.attack}'),
            Text('Defensa: ${stats.defense}'),
            Text('Velocidad: ${stats.attackSpeed.toStringAsFixed(2)}'),
            Text('Crítico: ${(stats.critChance * 100).toStringAsFixed(1)}%'),
          ],
        ),
      ),
    );
  }

  Widget _buildBattleAvailable({
    required RpgCharacterModel character,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCharacterSummary(character),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                const Text(
                  'Batalla diaria',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Tu personaje luchará automáticamente contra monstruos cada vez más fuertes hasta caer derrotado.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  onPressed: _loading ? null : _startBattle,
                  icon: const Icon(Icons.play_arrow),
                  label: _loading
                      ? const Text('Combatiendo...')
                      : const Text('Iniciar batalla diaria'),
                ),
              ],
            ),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Card(
            color: Colors.red.shade50,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                _error!,
                style: TextStyle(
                  color: Colors.red.shade800,
                ),
              ),
            ),
          ),
        ],
        if (_lastResult != null) ...[
          const SizedBox(height: 16),
          _buildResult(_lastResult!),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Batalla diaria'),
      ),
     body: FutureBuilder<RpgCharacterModel?>(
  future: _characterFuture,
        builder: (context, characterSnapshot) {
          if (characterSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final character = characterSnapshot.data;

          if (character == null) {
            return const Center(
              child: Text('No tienes personaje RPG creado.'),
            );
          }

          return StreamBuilder<DailyBattleRunModel?>(
            stream: _dailyBattleService.watchTodayRun(widget.currentProfileId),
            builder: (context, runSnapshot) {
              final todayRun = runSnapshot.data;

              return StreamBuilder<int>(
                stream:_dailyBattleService.watchExtraCredits(widget.currentProfileId),
                builder:(context, creditSnap){
                  final credits=creditSnap.data??0;
                  return ListView(
                    padding:const EdgeInsets.all(16),
                    children:[
                      if(todayRun!=null && _lastResult==null) ...[
                        _buildTodayAlreadyPlayed(todayRun),
                        if(credits>0) ...[
                          const SizedBox(height:12),
                          Card(child:Padding(padding:const EdgeInsets.all(14),
                            child:Column(children:[
                              Text('Batallas adicionales: $credits'),
                              const SizedBox(height:9),
                              FilledButton.icon(onPressed:_loading?null:_startBattle,
                                icon:const Icon(Icons.replay),
                                label:const Text('Usar Batalla extra')),
                            ]))),
                        ],
                      ] else _buildBattleAvailable(character:character),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _AnimatedBattleArena extends StatelessWidget {
  const _AnimatedBattleArena({
    required this.log,
    required this.playerHitAnim,
    required this.monsterHitAnim,
  });

  final BattleTurnLog log;
  final bool playerHitAnim;
  final bool monsterHitAnim;

  @override
  Widget build(BuildContext context) {
    final playerHpPercent = log.playerMaxHealth == 0
        ? 0.0
        : log.playerRemainingHealth / log.playerMaxHealth;

    final monsterHpPercent = log.monsterMaxHealth == 0
        ? 0.0
        : log.monsterRemainingHealth / log.monsterMaxHealth;

    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Text(
              'Oleada ${log.wave}',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(log.monsterName),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: AnimatedSlide(
                    offset: playerHitAnim
                        ? const Offset(0.12, 0)
                        : Offset.zero,
                    duration: const Duration(milliseconds: 120),
                    child: Column(
                      children: [
                        const Icon(Icons.person, size: 72),
                        const SizedBox(height: 8),
                        const Text(
                          'Tú',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: playerHpPercent.clamp(0.0, 1.0),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${log.playerRemainingHealth}/${log.playerMaxHealth}',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: AnimatedSlide(
                    offset: monsterHitAnim
                        ? const Offset(-0.12, 0)
                        : Offset.zero,
                    duration: const Duration(milliseconds: 120),
                    child: AnimatedScale(
                      scale: monsterHitAnim ? 1.12 : 1.0,
                      duration: const Duration(milliseconds: 120),
                      child: Column(
                        children: [
                          Image.asset(
                            log.monsterSpriteAsset,
                            height: 96,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) {
                              return const Icon(
                                Icons.pest_control,
                                size: 90,
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                          Text(
                            log.monsterName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          LinearProgressIndicator(
                            value: monsterHpPercent.clamp(0.0, 1.0),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${log.monsterRemainingHealth}/${log.monsterMaxHealth}',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Text(
                '${log.attackerName} golpea a ${log.defenderName} '
                'e inflige ${log.damage} daño'
                '${log.critical ? ' — CRÍTICO' : ''}',
                key: ValueKey(log.turn),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: log.critical ? Colors.orange.shade800 : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}