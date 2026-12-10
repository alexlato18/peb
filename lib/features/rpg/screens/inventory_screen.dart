import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:peb/features/rpg/models/item_defintion_model.dart';

import '../data/rpg_item_catalog.dart';
import '../data/mage_spell_catalog.dart';
import '../services/mage_spell_service.dart';
import '../models/inventory_item_model.dart';
import '../models/stats_model.dart';
import '../services/inventory_service.dart';
import '../services/rpg_character_service.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({
    super.key,
    required this.currentProfileId,
  });

  final String currentProfileId;

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final InventoryService _inventoryService = InventoryService();
  final MageSpellService _mageSpells = MageSpellService();
  final RpgCharacterService _characterService = RpgCharacterService();

  bool _addingTestItem = false;
   Future<int> _getCharacterLevel() async {
    final character = await _characterService.getCharacter(
      widget.currentProfileId,
    );

    return character?.level ?? 1;
  }
  Future<void> _addTestItem(String itemId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() {
      _addingTestItem = true;
    });

    try {
      final characterLevel = await _getCharacterLevel();
       await _inventoryService.addItem(
        userId: widget.currentProfileId,
        itemDefinitionId: itemId,
        itemLevel: characterLevel,
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error añadiendo objeto: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _addingTestItem = false;
        });
      }
    }
  }

  Future<void> _equipItem({
    required InventoryItemModel inventoryItem,
    required ItemDefinitionModel itemDefinition,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    String? preferredRingSlot;

    if (itemDefinition.slot == EquipmentSlot.ring) {
      preferredRingSlot = await showDialog<String>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: const Text('Elegir slot de anillo'),
            content: const Text('¿Dónde quieres equipar este anillo?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, 'ring_1'),
                child: const Text('Anillo 1'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, 'ring_2'),
                child: const Text('Anillo 2'),
              ),
            ],
          );
        },
      );

      if (preferredRingSlot == null) return;
    }

    try {
      await _inventoryService.equipItem(
        userId: widget.currentProfileId,
        inventoryItem: inventoryItem,
        itemDefinition: itemDefinition,
        preferredRingSlot: preferredRingSlot,
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error equipando objeto: $e')),
      );
    }
  }

  Future<void> _unequipItem(InventoryItemModel inventoryItem) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      await _inventoryService.unequipItem(
        userId: widget.currentProfileId,
        inventoryItemId: inventoryItem.id,
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error desequipando objeto: $e')),
      );
    }
  }

  Future<void> _useItem(InventoryItemModel inventoryItem) async {
    try {
      final definition = RpgItemCatalog.findById(inventoryItem.itemDefinitionId);
      if (definition?.consumableEffect == ConsumableEffect.manual) {
        final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
          title: Text('Canjear ${definition!.name}'),
          content: Text('${definition.description}\n\nEl objeto se consumirá y quedará registrado. '
              'Su resultado se acuerda fuera de la app.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Canjear')),
          ],
        ));
        if (confirmed != true || !mounted) return;
      }
      final message = await _inventoryService.useConsumable(
        userId: widget.currentProfileId,
        inventoryItemId: inventoryItem.id,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo consumir: $e')),
      );
    }
  }

  Future<void> _deleteItem(InventoryItemModel inventoryItem) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      await _inventoryService.removeItem(
        userId: widget.currentProfileId,
        inventoryItemId: inventoryItem.id,
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error eliminando objeto: $e')),
      );
    }
  }

  Widget _buildStatsSummary({
    required List<InventoryItemModel> inventory,
  }) {
    final equippedStats = _inventoryService.calculateEquippedStats(inventory);

    return FutureBuilder(
      future: FirebaseAuth.instance.currentUser == null
          ? Future.value(null)
          : _characterService.getCharacter(
            widget.currentProfileId,        ),
      builder: (context, snapshot) {
        final character = snapshot.data;

        StatsModel? finalStats;

        if (character != null) {
          finalStats = character.statsWithoutItems + equippedStats;
        }

        return Card(
          elevation: 3,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Stats con equipamiento',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),

                if (finalStats == null)
                  const Text('No se pudo cargar el personaje.')
                else ...[
                  Text('Vida: ${finalStats.health}'),
                  Text('Ataque: ${finalStats.attack}'),
                  Text('Defensa: ${finalStats.defense}'),
                  Text(
                    'Velocidad: ${finalStats.attackSpeed.toStringAsFixed(2)}',
                  ),
                  Text(
                    'Crítico: ${(finalStats.critChance * 100).toStringAsFixed(1)}%',
                  ),
                  Text(
                    'Daño crítico: x${finalStats.critMultiplier.toStringAsFixed(2)}',
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEquippedSection(List<InventoryItemModel> inventory) {
    InventoryItemModel? findEquipped(String slot) {
      try {
        return inventory.firstWhere((item) => item.equippedSlot == slot);
      } catch (_) {
        return null;
      }
    }

    final weapon = findEquipped('weapon');
    final armor = findEquipped('armor');
    final amulet = findEquipped('amulet');
    final ring1 = findEquipped('ring_1');
    final ring2 = findEquipped('ring_2');

    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Equipado',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            _buildEquippedRow('Arma', weapon),
            _buildEquippedRow('Armadura', armor),
            _buildEquippedRow('Amuleto', amulet),
            _buildEquippedRow('Anillo 1', ring1),
            _buildEquippedRow('Anillo 2', ring2),
          ],
        ),
      ),
    );
  }

  Widget _buildEquippedRow(
    String label,
    InventoryItemModel? inventoryItem,
  ) {
    final itemDefinition = inventoryItem == null
        ? null
        : RpgItemCatalog.findById(inventoryItem.itemDefinitionId);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 90,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: Text(
              itemDefinition?.name ?? 'Vacío',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInventoryItemCard(InventoryItemModel inventoryItem) {
    final itemDefinition = RpgItemCatalog.findById(
      inventoryItem.itemDefinitionId,
    );

    if (itemDefinition == null && inventoryItem.itemDefinitionId.startsWith('spell_card_')) {
      final id=inventoryItem.itemDefinitionId.substring(11);
      final spell=MageSpellCatalog.findById(id);
      if(spell!=null){
        return Card(
          color: const Color(0xFF24392F),
          shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16),
            side:const BorderSide(color:Color(0xFFD4AF37),width:1.4)),
          child: ListTile(
            leading:const Icon(Icons.style_rounded,color:Color(0xFFD4AF37)),
            title:Text('Carta IRL · ${spell.name}',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold)),
            subtitle:Text('Tier ${spell.tier} · ${spell.description}\n'
              'En tu inventario hasta que la canjees.',
              style:const TextStyle(color:Colors.white70)),
            isThreeLine:true,
            trailing:FilledButton(onPressed:() async {
              final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
                title:Text('Canjear ${spell.name}'),
                content:const Text('La carta desaparecerá del inventario. El efecto se resuelve en la vida real.'),
                actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancelar')),
                  FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Canjear'))],
              ));
              if(ok!=true||!mounted)return;
              try{
                final msg=await _mageSpells.redeemCard(ownerId:widget.currentProfileId,
                  inventoryItemId:inventoryItem.id);
                if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(msg)));
              }catch(e){
                if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Error: $e')));
              }
            },child:const Text('Canjear')),
          ),
        );
      }
    }
    if (itemDefinition == null) {
      return Card(
        child: ListTile(
          title: Text('Objeto desconocido: ${inventoryItem.itemDefinitionId}'),
          subtitle: const Text('No existe en el catálogo.'),
        ),
      );
    }

    return Card(
      child: ListTile(
        leading: Icon(_iconForItem(itemDefinition)),
        title: Text(itemDefinition.name),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(itemDefinition.description),
            const SizedBox(height: 2),
            Text(
              '${itemDefinition.tier.displayName}'
              '${itemDefinition.slot != null ? ' · ${itemDefinition.slot!.displayName}' : ''}'
              '${inventoryItem.equipped ? ' · Equipado en ${inventoryItem.equippedSlot}' : ''}',
            ),
          ],
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'equip') {
              _equipItem(
                inventoryItem: inventoryItem,
                itemDefinition: itemDefinition,
              );
            }

            if (value == 'unequip') {
              _unequipItem(inventoryItem);
            }
            if (value == 'use') {
              _useItem(inventoryItem);
            }

            if (value == 'delete') {
              _deleteItem(inventoryItem);
            }
          },
          itemBuilder: (context) {
            return [
              if (itemDefinition.type == ItemType.equipment && !inventoryItem.equipped)
                const PopupMenuItem(
                  value: 'equip',
                  child: Text('Equipar'),
                ),
              if (itemDefinition.type == ItemType.consumable)
                const PopupMenuItem(
                  value: 'use',
                  child: Text('Usar consumible'),
                ),
              if (inventoryItem.equipped)
                const PopupMenuItem(
                  value: 'unequip',
                  child: Text('Desequipar'),
                ),
              const PopupMenuItem(
                value: 'delete',
                child: Text('Eliminar'),
              ),
            ];
          },
        ),
      ),
    );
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
        title: const Text('Mochila'),
      ),
      body: StreamBuilder<List<InventoryItemModel>>(
        stream: _inventoryService.watchInventory(widget.currentProfileId),
        builder: (context, snapshot) {
          final inventory = snapshot.data ?? [];

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildStatsSummary(inventory: inventory),

              const SizedBox(height: 12),

              _buildEquippedSection(inventory),

              const SizedBox(height: 12),

              const Text(
                'Objetos',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 8),

              if (inventory.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(18),
                    child: Text('No tienes objetos todavía.'),
                  ),
                )
              else
                for (final item in inventory) _buildInventoryItemCard(item),
            ],
          );
        },
      ),
    );
  }
}