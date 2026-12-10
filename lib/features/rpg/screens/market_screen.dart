import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:peb/features/rpg/models/item_defintion_model.dart';

import '../data/rpg_item_catalog.dart';
import '../models/market_model.dart';
import '../models/rpg_character_model.dart';
import '../services/economy_service.dart';
import '../services/market_service.dart';
import '../services/rpg_character_service.dart';

class MarketScreen extends StatefulWidget {
  const MarketScreen({
    super.key,
    required this.currentProfileId,
  });

  final String currentProfileId;

  @override
  State<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends State<MarketScreen> {
  final MarketService _marketService = MarketService();
  final EconomyService _economyService = EconomyService();
  final RpgCharacterService _characterService = RpgCharacterService();

  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _ensureMarket();
  }

  Future<void> _ensureMarket() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      await _marketService.getOrCreateTodayMarket(widget.currentProfileId);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error cargando mercado: $e')),
      );
    }
  }

  Future<void> _buyItem(int index) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() {
      _loading = true;
    });

    try {
      await _marketService.buyMarketItem(
        userId: widget.currentProfileId,
        marketItemIndex: index,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Objeto comprado y añadido a la mochila.')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error comprando objeto: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _rerollMarket() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Rerollear mercado'),
          content: const Text(
            'Se reemplazarán todos los objetos actuales del mercado. '
            'Los objetos no comprados desaparecerán.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Rerollear'),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    setState(() {
      _loading = true;
    });

    try {
      await _marketService.rerollMarket(widget.currentProfileId);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mercado rerolleado.')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error rerolleando mercado: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Color _tierColor(ItemTier tier) {
    switch (tier) {
      case ItemTier.common:
        return Colors.grey;
      case ItemTier.uncommon:
        return Colors.green;
      case ItemTier.rare:
        return Colors.blue;
      case ItemTier.epic:
        return Colors.purple;
      case ItemTier.legendary:
        return Colors.orange;
    }
  }

  IconData _iconForItem(ItemDefinitionModel itemDefinition) {
    switch (itemDefinition.slot) {
      case EquipmentSlot.weapon:
        return Icons.flash_on;
      case EquipmentSlot.armor:
        return Icons.shield;
      case EquipmentSlot.amulet:
        return Icons.auto_awesome;
      case EquipmentSlot.ring:
        return Icons.circle;
      case null:
        return Icons.inventory_2;
    }
  }

  Widget _buildMarketItemCard({
    required int index,
    required MarketItemModel marketItem,
  }) {
    final itemDefinition = RpgItemCatalog.findById(
      marketItem.itemDefinitionId,
    );

    if (itemDefinition == null) {
      return Card(
        child: ListTile(
          title: Text('Objeto desconocido: ${marketItem.itemDefinitionId}'),
        ),
      );
    }

    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: _tierColor(itemDefinition.tier).withOpacity(0.15),
              child: Icon(
                _iconForItem(itemDefinition),
                color: _tierColor(itemDefinition.tier),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    itemDefinition.name,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(itemDefinition.description),
                  const SizedBox(height: 4),
                  Text(
                    '${itemDefinition.tier.displayName}'
                    '${itemDefinition.slot != null ? ' · ${itemDefinition.slot!.displayName}' : ''}',
                    style: TextStyle(
                      color: _tierColor(itemDefinition.tier),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${marketItem.price} monedas',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: _loading || marketItem.purchased
                      ? null
                      : () => _buyItem(index),
                  child: Text(
                    marketItem.purchased ? 'Comprado' : 'Comprar',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader({
    required int coins,
    required RpgCharacterModel character,
    required MarketModel market,
    required int freeRerolls,
  }) {
    final rerollCost = _marketService.calculateRerollCost(
      rerollsToday: market.rerollsToday,
      character: character,
    );

    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Mercado diario',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text('Monedas: $coins'),
            Text('Rerolls hoy: ${market.rerollsToday}'),
            Text(freeRerolls > 0 ? 'Vales gratis disponibles: $freeRerolls' : 'Coste próximo reroll: $rerollCost monedas'),
            if (character.bardMarketDiscount > 0) ...[
              const SizedBox(height: 8),
              Text(
                'Descuento de Bardo: ${(character.bardMarketDiscount * 100).toStringAsFixed(0)}%',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _loading ? null : _rerollMarket,
                icon: const Icon(Icons.refresh),
                label: Text(freeRerolls > 0 ? 'Usar reroll gratuito' : 'Rerollear por $rerollCost monedas'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent({
    required MarketModel market,
    required int coins,
    required RpgCharacterModel character,
    required int freeRerolls,
  }) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildHeader(
          coins: coins,
          character: character,
          market: market,
          freeRerolls: freeRerolls,
        ),
        const SizedBox(height: 16),
        const Text(
          'Objetos disponibles',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        if (market.items.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Text('No hay objetos en el mercado.'),
            ),
          )
        else
          for (var i = 0; i < market.items.length; i++)
            _buildMarketItemCard(
              index: i,
              marketItem: market.items[i],
            ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Scaffold(
        body: Center(
          child: Text('Debes iniciar sesión.'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mercado'),
      ),
      body: StreamBuilder<MarketModel?>(
        stream: _marketService.watchMarket(widget.currentProfileId),
        builder: (context, marketSnapshot) {
          final market = marketSnapshot.data;

          if (marketSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (market == null) {
            return const Center(
              child: Text('Cargando mercado...'),
            );
          }

          return StreamBuilder<int>(
            stream: _economyService.watchCoins(widget.currentProfileId),
            builder: (context, coinsSnapshot) {
              final coins = coinsSnapshot.data ?? 0;

              return FutureBuilder<RpgCharacterModel?>(
                future: _characterService.getCharacter(widget.currentProfileId),
                builder: (context, characterSnapshot) {
                  final character = characterSnapshot.data;

                  if (characterSnapshot.connectionState ==
                      ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (character == null) {
                    return const Center(
                      child: Text('No tienes personaje RPG creado.'),
                    );
                  }

                  return StreamBuilder<int>(
                    stream: _marketService.watchFreeRerolls(widget.currentProfileId),
                    builder: (context, creditsSnapshot) => _buildContent(
                      market: market,
                      coins: coins,
                      character: character,
                      freeRerolls: creditsSnapshot.data ?? 0,
                    ),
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