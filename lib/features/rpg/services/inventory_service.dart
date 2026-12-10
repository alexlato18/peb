import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:peb/features/rpg/models/item_defintion_model.dart';

import '../data/rpg_item_catalog.dart';
import '../models/inventory_item_model.dart';
import '../models/stats_model.dart';
import '../models/rpg_character_model.dart';

class InventoryService {
  final FirebaseFirestore _firestore;

  InventoryService({
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _inventoryRef(String userId) {
    return _firestore
        .collection('inventories')
        .doc(userId)
        .collection('items');
  }

  DocumentReference<Map<String, dynamic>> _inventoryItemDoc({
    required String userId,
    required String inventoryItemId,
  }) {
    return _inventoryRef(userId).doc(inventoryItemId);
  }

  Stream<List<InventoryItemModel>> watchInventory(String userId) {
    return _inventoryRef(userId)
        .orderBy('acquiredAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => InventoryItemModel.fromMap(doc.data()))
          .toList();
    });
  }

  Future<List<InventoryItemModel>> getInventory(String userId) async {
    final snapshot = await _inventoryRef(userId).get();

    return snapshot.docs
        .map((doc) => InventoryItemModel.fromMap(doc.data()))
        .toList();
  }

  Future<void> addItem({
    required String userId,
    required String itemDefinitionId,
    required int itemLevel,
    int quantity = 1,
  }) async {
    final doc = _inventoryRef(userId).doc();

    final item = InventoryItemModel.create(
      id: doc.id,
      itemDefinitionId: itemDefinitionId,
      itemLevel: itemLevel,
      quantity: quantity,
    );

    await doc.set(item.toMap());
  }

  /// Consume un objeto mediante Cloud Functions, sin escrituras privilegiadas
  /// directas desde Flutter. El backend valida, descuenta y aplica el efecto.
  Future<String> useConsumable({
    required String userId,
    required String inventoryItemId,
  }) async {
    final callable = FirebaseFunctions.instanceFor(region: 'europe-west1')
        .httpsCallable('pebUseConsumable');
    try {
      final result = await callable.call(<String, dynamic>{
        'profileId': userId,
        'inventoryItemId': inventoryItemId,
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      return data['message'] as String? ?? 'Consumible utilizado.';
    } on FirebaseFunctionsException catch (error) {
      throw StateError(error.message ?? 'Error del servidor: ${error.code}');
    }
  }

  Future<void> removeItem({
    required String userId,
    required String inventoryItemId,
  }) async {
    await _inventoryItemDoc(
      userId: userId,
      inventoryItemId: inventoryItemId,
    ).delete();
  }

  Future<void> unequipItem({
    required String userId,
    required String inventoryItemId,
  }) async {
    await _inventoryItemDoc(
      userId: userId,
      inventoryItemId: inventoryItemId,
    ).update({
      'equipped': false,
      'equippedSlot': null,
    });
  }

  Future<void> equipItem({
    required String userId,
    required InventoryItemModel inventoryItem,
    required ItemDefinitionModel itemDefinition,
    String? preferredRingSlot,
  }) async {
    if (itemDefinition.type != ItemType.equipment || itemDefinition.slot == null) {
      throw Exception('Este objeto no es equipable.');
    }

    final targetSlot = _getTargetEquippedSlot(
      itemDefinition: itemDefinition,
      preferredRingSlot: preferredRingSlot,
    );

    await _firestore.runTransaction((transaction) async {
      final inventorySnapshot = await _inventoryRef(userId).get();

      final currentItems = inventorySnapshot.docs
          .map((doc) => InventoryItemModel.fromMap(doc.data()))
          .toList();

      final itemAlreadyExists = currentItems.any(
        (item) => item.id == inventoryItem.id,
      );

      if (!itemAlreadyExists) {
        throw Exception('El objeto no existe en la mochila.');
      }

      for (final item in currentItems) {
        if (item.equippedSlot == targetSlot && item.id != inventoryItem.id) {
          final ref = _inventoryItemDoc(
            userId: userId,
            inventoryItemId: item.id,
          );

          transaction.update(ref, {
            'equipped': false,
            'equippedSlot': null,
          });
        }
      }

      final targetRef = _inventoryItemDoc(
        userId: userId,
        inventoryItemId: inventoryItem.id,
      );

      transaction.update(targetRef, {
        'equipped': true,
        'equippedSlot': targetSlot,
      });
    });
  }

  String _getTargetEquippedSlot({
    required ItemDefinitionModel itemDefinition,
    String? preferredRingSlot,
  }) {
    switch (itemDefinition.slot!) {
      case EquipmentSlot.weapon:
        return 'weapon';

      case EquipmentSlot.armor:
        return 'armor';

      case EquipmentSlot.amulet:
        return 'amulet';

      case EquipmentSlot.ring:
        if (preferredRingSlot == 'ring_1' || preferredRingSlot == 'ring_2') {
          return preferredRingSlot!;
        }

        return 'ring_1';
    }
  }

  StatsModel calculateEquippedStats(List<InventoryItemModel> items) {
    var total = StatsModel.empty();

    for (final item in items) {
      if (!item.equipped) continue;

      final definition = RpgItemCatalog.findById(item.itemDefinitionId);
      if (definition == null) continue;

      total = total + definition.statsForLevel(item.itemLevel);
    }

    return total;
  }

  Future<StatsModel> getEquippedStats(String userId) async {
    final items = await getInventory(userId);
    return calculateEquippedStats(items);
  }
}