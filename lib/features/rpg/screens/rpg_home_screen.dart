import 'package:flutter/material.dart';

import '../../../data/profile_repository.dart';
import '../models/character_class.dart';
import '../models/rpg_character_model.dart';
import '../models/stats_model.dart';
import '../services/economy_service.dart';
import '../services/inventory_service.dart';
import '../services/rpg_character_service.dart';
import 'battle_screen.dart';
import 'casino_screen.dart';
import 'create_character_screen.dart';
import 'inventory_screen.dart';
import 'market_screen.dart';
import 'mage_spells_screen.dart';
import 'mage_spell_history_screen.dart';
import 'rogue_steal_screen.dart';
import 'archer_quiver_screen.dart';
import 'bard_saving_throw_screen.dart';

class RpgHomeScreen extends StatefulWidget {
  const RpgHomeScreen({
    super.key,
    required this.currentProfileId,
    required this.profileRepository,
  });

  final String currentProfileId;
  final ProfileRepository profileRepository;

  @override
  State<RpgHomeScreen> createState() => _RpgHomeScreenState();
}

class _RpgHomeScreenState extends State<RpgHomeScreen> {
  final RpgCharacterService _characterService = RpgCharacterService();
  final EconomyService _economyService = EconomyService();
  final InventoryService _inventoryService = InventoryService();

  Widget _statTile({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            Text(value),
          ],
        ),
      ),
    );
  }

  Widget _buildCharacterCard({
    required RpgCharacterModel character,
    required int coins,
    required StatsModel stats,
  }) {
    final xpNeeded = character.xpNeededForNextLevel;
    final xpPercent = xpNeeded <= 0 ? 0.0 : character.xp / xpNeeded;

    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              character.characterClass.displayName,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              character.characterClass.description,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Text(
              'Nivel ${character.level}',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: xpPercent.clamp(0.0, 1.0),
            ),
            const SizedBox(height: 6),
            Text(
              '${character.xp} / $xpNeeded XP',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            _statTile(
              label: 'Monedas',
              value: coins.toString(),
              icon: Icons.monetization_on,
            ),
            _statTile(
              label: 'Vida',
              value: stats.health.toString(),
              icon: Icons.favorite,
            ),
            _statTile(
              label: 'Ataque',
              value: stats.attack.toString(),
              icon: Icons.flash_on,
            ),
            _statTile(
              label: 'Defensa',
              value: stats.defense.toString(),
              icon: Icons.shield,
            ),
            _statTile(
              label: 'Velocidad',
              value: stats.attackSpeed.toStringAsFixed(2),
              icon: Icons.speed,
            ),
            _statTile(
              label: 'Crítico',
              value: '${(stats.critChance * 100).toStringAsFixed(1)}%',
              icon: Icons.auto_awesome,
            ),
            _statTile(
              label: 'Daño crítico',
              value: 'x${stats.critMultiplier.toStringAsFixed(2)}',
              icon: Icons.local_fire_department,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainButtons(RpgCharacterModel character) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ElevatedButton.icon(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => BattleScreen(
                  currentProfileId: widget.currentProfileId,
                ),
              ),
            );
          },
          icon: const Icon(Icons.sports_martial_arts),
          label: const Text('Batalla diaria'),
        ),
        const SizedBox(height: 8),
        ElevatedButton.icon(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => InventoryScreen(
                  currentProfileId: widget.currentProfileId,
                ),
              ),
            );
          },
          icon: const Icon(Icons.backpack),
          label: const Text('Mochila'),
        ),
        const SizedBox(height: 8),
        ElevatedButton.icon(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => MarketScreen(
                  currentProfileId: widget.currentProfileId,
                ),
              ),
            );
          },
          icon: const Icon(Icons.store),
          label: const Text('Mercado'),
        ),
        const SizedBox(height: 8),
        ElevatedButton.icon(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CasinoScreen(
                  currentProfileId: widget.currentProfileId,
                ),
              ),
            );
          },
          icon: const Icon(Icons.casino),
          label: const Text('Casino'),
        ),
        ElevatedButton.icon(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => MageSpellHistoryScreen(
              profileRepository: widget.profileRepository,
            )),
          ),
          icon: const Icon(Icons.history),
          label: const Text('Hechizos lanzados en PEB'),
        ),
        const SizedBox(height: 8),
        if (character.characterClass == CharacterClass.mage) ...[
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => MageSpellsScreen(
                currentProfileId: widget.currentProfileId,
                characterLevel: character.level,
                profileRepository: widget.profileRepository,
              )),
            ),
            icon: const Icon(Icons.auto_awesome),
            label: const Text('Grimorio del Mago'),
          ),
        ],
        if (character.characterClass == CharacterClass.archer) ...[
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ArcherQuiverScreen(
                  currentProfileId: widget.currentProfileId,
                ),
              ),
            ),
            icon: const Icon(Icons.gps_fixed),
            label: const Text('Carcaj del Arquero'),
          ),
        ],
        if (character.canBardSaveIrl) ...[
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => BardSavingThrowScreen(character: character),
              ),
            ),
            icon: const Icon(Icons.casino_outlined),
            label: const Text('Salvación arcana · d20'),
          ),
        ],
        if (character.characterClass == CharacterClass.rogue) ...[
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => RogueStealScreen(
                    currentProfileId: widget.currentProfileId,
                    profileRepository: widget.profileRepository,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.visibility_off),
            label: const Text('Robo semanal Rogue'),
          ),
        ],
      ],
    );
  }

  Widget _buildCharacterContent(RpgCharacterModel character) {
    return StreamBuilder<int>(
      stream: _economyService.watchCoins(widget.currentProfileId),
      builder: (context, coinsSnapshot) {
        final coins = coinsSnapshot.data ?? 0;

        return FutureBuilder<StatsModel>(
          future: _inventoryService.getEquippedStats(widget.currentProfileId),
          builder: (context, equippedSnapshot) {
            final equippedStats = equippedSnapshot.data ?? StatsModel.empty();
            final stats = character.statsWithoutItems + equippedStats;

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildCharacterCard(
                  character: character,
                  coins: coins,
                  stats: stats,
                ),
                if (character.needsTwoArrows) ...[
                  const SizedBox(height: 12),
                  Card(
                    color: const Color(0xFF202C26),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          const Icon(Icons.shield_rounded,
                              color: Color(0xFFDAB86C), size: 30),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Piel de acero · Pasiva activa. Necesitas recibir '
                              'dos flechazos de Arquero para que cuente un trago.',
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                _buildMainButtons(character),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('RPG'),
      ),
      body: StreamBuilder<RpgCharacterModel?>(
        stream: _characterService.watchCharacter(widget.currentProfileId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final character = snapshot.data;

          if (character == null) {
            return CreateCharacterScreen(
              currentProfileId: widget.currentProfileId,
            );
          }

          return _buildCharacterContent(character);
        },
      ),
    );
  }
}