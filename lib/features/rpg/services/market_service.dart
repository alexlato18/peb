import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:peb/features/rpg/models/item_defintion_model.dart';

import '../data/rpg_item_catalog.dart';
import '../models/character_class.dart';
import '../models/market_model.dart';
import '../models/rpg_character_model.dart';
import 'economy_service.dart';
import 'inventory_service.dart';
import 'rpg_character_service.dart';

class MarketService {
  final FirebaseFirestore _firestore;
  final EconomyService _economyService;
  final InventoryService _inventoryService;
  final RpgCharacterService _characterService;
  final Random _random;

  MarketService({
    FirebaseFirestore? firestore,
    EconomyService? economyService,
    InventoryService? inventoryService,
    RpgCharacterService? characterService,
    Random? random,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _economyService = economyService ?? EconomyService(),
        _inventoryService = inventoryService ?? InventoryService(),
        _characterService = characterService ?? RpgCharacterService(),
        _random = random ?? Random();

  DocumentReference<Map<String, dynamic>> _marketDoc(String userId) {
    return _firestore.collection('markets').doc(userId);
  }

  String getTodayKey() {
    final now = DateTime.now();

    final year = now.year.toString().padLeft(4, '0');
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  Stream<MarketModel?> watchMarket(String userId) {
    return _marketDoc(userId).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) {
        return null;
      }

      return MarketModel.fromMap(doc.data()!);
    });
  }

  Stream<int> watchFreeRerolls(String userId) => _firestore
      .collection('marketCredits').doc(userId).snapshots()
      .map((snapshot) => ((snapshot.data()?['freeRerolls'] ?? 0) as num).toInt());

  Future<MarketModel> getOrCreateTodayMarket(String userId) async {
    final todayKey = getTodayKey();

    final doc = await _marketDoc(userId).get();

    if (doc.exists && doc.data() != null) {
      final existingMarket = MarketModel.fromMap(doc.data()!);

      if (existingMarket.dateKey == todayKey) {
        return existingMarket;
      }
    }

    final character = await _characterService.getCharacter(userId);

    if (character == null) {
      throw Exception('No tienes personaje RPG creado.');
    }

    final newMarket = _generateMarket(
      userId: userId,
      dateKey: todayKey,
      character: character,
      rerollsToday: 0,
    );

    await _marketDoc(userId).set(newMarket.toMap());

    return newMarket;
  }

  Future<MarketModel?> getMarket(String userId) async {
    final doc = await _marketDoc(userId).get();

    if (!doc.exists || doc.data() == null) {
      return null;
    }

    return MarketModel.fromMap(doc.data()!);
  }

  /// Reroll atómico: utiliza primero un vale gratis, si existe;
  /// en caso contrario descuenta monedas. Mantiene el historial económico.
  Future<void> rerollMarket(String userId) async {
    final character = await _characterService.getCharacter(userId);
    if (character == null) {
      throw Exception('No tienes personaje RPG creado.');
    }
    await getOrCreateTodayMarket(userId);
    final marketRef = _marketDoc(userId);
    final creditRef = _firestore.collection('marketCredits').doc(userId);
    final userRef = _firestore.collection('users').doc(userId);
    final logRef = _firestore.collection('economyLogs').doc();

    await _firestore.runTransaction((tx) async {
      final marketSnap = await tx.get(marketRef);
      final creditSnap = await tx.get(creditRef);
      final userSnap = await tx.get(userRef);
      if (!marketSnap.exists || marketSnap.data() == null) {
        throw StateError('No se encontró el mercado del día.');
      }
      final market = MarketModel.fromMap(marketSnap.data()!);
      if (market.dateKey != getTodayKey()) {
        throw StateError('El mercado cambió de fecha. Vuelve a abrirlo.');
      }
      final free = ((creditSnap.data()?['freeRerolls'] ?? 0) as num).toInt();
      final cost = calculateRerollCost(
        rerollsToday: market.rerollsToday, character: character,
      );
      final now = DateTime.now().toIso8601String();
      if (free > 0) {
        tx.set(creditRef, {
          'freeRerolls': free - 1,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } else {
        final before = ((userSnap.data()?['coins'] ?? 0) as num).toInt();
        if (before < cost) throw StateError('No tienes monedas suficientes.');
        tx.set(userRef, {'coins': before - cost, 'updatedAt': now},
            SetOptions(merge: true));
        tx.set(logRef, {
          'userId': userId, 'type': 'spend', 'amount': cost,
          'reason': 'market_reroll', 'coinsBefore': before,
          'coinsAfter': before - cost, 'createdAt': now,
        });
      }
      final updatedMarket = _generateMarket(
        userId: userId,
        dateKey: market.dateKey,
        character: character,
        rerollsToday: market.rerollsToday + 1,
      );
      tx.set(marketRef, updatedMarket.toMap());
    });
  }

  Future<void> buyMarketItem({
    required String userId,
    required int marketItemIndex,
  }) async {
    final market = await getOrCreateTodayMarket(userId);

    if (marketItemIndex < 0 || marketItemIndex >= market.items.length) {
      throw Exception('Objeto de mercado no válido.');
    }

    final marketItem = market.items[marketItemIndex];

    if (marketItem.purchased) {
      throw Exception('Este objeto ya está comprado.');
    }

    final itemDefinition = RpgItemCatalog.findById(
      marketItem.itemDefinitionId,
    );

    if (itemDefinition == null) {
      throw Exception('El objeto no existe en el catálogo.');
    }

    await _economyService.spendCoins(
      userId: userId,
      amount: marketItem.price,
      reason: 'market_buy_${itemDefinition.id}_lvl_${marketItem.itemLevel}',
    );

    await _inventoryService.addItem(
      userId: userId,
      itemDefinitionId: itemDefinition.id,
      itemLevel: marketItem.itemLevel,
    );

    final updatedItems = [...market.items];

    updatedItems[marketItemIndex] = marketItem.copyWith(
      purchased: true,
    );

    final updatedMarket = MarketModel(
      userId: market.userId,
      dateKey: market.dateKey,
      rerollsToday: market.rerollsToday,
      items: updatedItems,
      updatedAt: DateTime.now(),
    );

    await _marketDoc(userId).set(updatedMarket.toMap());
  }

  MarketModel _generateMarket({
    required String userId,
    required String dateKey,
    required RpgCharacterModel character,
    required int rerollsToday,
  }) {
    final selectedItems = _pickRandomItems(
      amount: 4,
    );

    final marketItems = selectedItems.map((item) {
      final itemLevel = _generateItemLevelForCharacter(character.level);

      final finalPrice = calculateItemPriceForCharacter(
        item: item,
        character: character,
        itemLevel: itemLevel,
      );

      return MarketItemModel(
        itemDefinitionId: item.id,
        itemLevel: itemLevel,
        price: finalPrice,
        purchased: false,
      );
    }).toList();

    return MarketModel(
      userId: userId,
      dateKey: dateKey,
      rerollsToday: rerollsToday,
      items: marketItems,
      updatedAt: DateTime.now(),
    );
  }

  int _generateItemLevelForCharacter(int characterLevel) {
    final safeCharacterLevel = characterLevel < 1 ? 1 : characterLevel;

    final roll = _random.nextInt(100);

    int levelOffset;

    if (roll < 10) {
      levelOffset = -2;
    } else if (roll < 30) {
      levelOffset = -1;
    } else if (roll < 70) {
      levelOffset = 0;
    } else if (roll < 90) {
      levelOffset = 1;
    } else {
      levelOffset = 2;
    }

    final itemLevel = safeCharacterLevel + levelOffset;

    if (itemLevel < 1) {
      return 1;
    }

    return itemLevel;
  }

  List<ItemDefinitionModel> _pickRandomItems({
    required int amount,
  }) {
    // Rareza ponderada (54/25/13/6/2): no basta con mezclar el catálogo,
    // porque un catálogo grande de legendarios los haría aparecer continuamente.
    final pool = [...RpgItemCatalog.items];
    final picks = <ItemDefinitionModel>[];
    for (var i = 0; i < amount && pool.isNotEmpty; i++) {
      // Tres piezas de equipo y un consumible por tienda de cuatro ofertas.
      final desiredType = i == amount - 1
          ? ItemType.consumable
          : ItemType.equipment;
      final typeOptions = pool.where((it) => it.type == desiredType).toList();
      final typedPool = typeOptions.isNotEmpty ? typeOptions : pool;
      final rarityRoll = _random.nextInt(100);
      final desiredTier = rarityRoll < 54
          ? ItemTier.common
          : rarityRoll < 79
              ? ItemTier.uncommon
              : rarityRoll < 92
                  ? ItemTier.rare
                  : rarityRoll < 98
                      ? ItemTier.epic
                      : ItemTier.legendary;
      final sameTier = typedPool.where((it) => it.tier == desiredTier).toList();
      final options = sameTier.isNotEmpty ? sameTier : typedPool;
      final chosen = options[_random.nextInt(options.length)];
      picks.add(chosen);
      pool.remove(chosen);
    }
    return picks;
  }

  int calculateItemPriceForCharacter({
    required ItemDefinitionModel item,
    required RpgCharacterModel character,
    required int itemLevel,
  }) {
    final basePrice = item.priceForLevel(itemLevel);
    final discount = character.bardMarketDiscount;

    final price = basePrice * (1 - discount);

    final rounded = price.round();

    if (rounded < 1) {
      return 1;
    }

    return rounded;
  }

  int calculateRerollCost({
    required int rerollsToday,
    required RpgCharacterModel character,
  }) {
    final baseCost = 50 * pow(2, rerollsToday);

    var finalCost = baseCost.round();

    if (character.characterClass == CharacterClass.bard) {
      finalCost = (finalCost * 0.90).round();
    }

    if (finalCost < 1) {
      finalCost = 1;
    }

    return finalCost;
  }
}