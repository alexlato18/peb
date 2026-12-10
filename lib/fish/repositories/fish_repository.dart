import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/fish_definitions.dart';
import '../models/fish_models.dart';

/// Repositorio de la nueva granja. Los nombres públicos se conservan
/// por compatibilidad con los widgets existentes del Home de PEB.
/// Los documentos antiguos fishbowl/fish_meta NO se borran ni se convierten.
class FishRepository {
  FishRepository(this._db);

  final FirebaseFirestore _db;
  final Random _random = Random.secure();

  DocumentReference<Map<String, dynamic>> get _groupDoc =>
      _db.collection('groups').doc('peb');

  CollectionReference<Map<String, dynamic>> _inventoryCol(String profileId) =>
      _groupDoc.collection('profiles').doc(profileId).collection('animal_inventory');

  CollectionReference<Map<String, dynamic>> _farmCol(String profileId) =>
      _groupDoc.collection('profiles').doc(profileId).collection('farm_animals');

  DocumentReference<Map<String, dynamic>> _metaDoc(String profileId) =>
      _groupDoc.collection('profiles').doc(profileId).collection('farm_meta').doc('state');

  Stream<List<FishInstance>> watchInventory(String profileId) =>
      _inventoryCol(profileId)
          .orderBy('obtainedAt', descending: true)
          .snapshots()
          .map((s) => s.docs.map((d) => FishInstance.fromMap(d.id, d.data())).toList());

  Stream<List<FishInstance>> watchFishbowl(String profileId) =>
      _farmCol(profileId).snapshots().map(
            (s) => s.docs.map((d) => FishInstance.fromMap(d.id, d.data())).toList(),
          );

  /// Alias para pantallas nuevas. No rompe watchFishbowl existente.
  Stream<List<FishInstance>> watchFarm(String profileId) => watchFishbowl(profileId);

  Future<bool> canOpenPackToday(String profileId) async {
    final doc = await _metaDoc(profileId).get();
    return doc.data()?['lastPackDate'] != _todayKey() ||
        ((doc.data()?['extraPackCredits'] ?? 0) as num).toInt() > 0;
  }

  Future<List<FishInstance>> generatePackOptions(String profileId) async {
    final metaRef = _metaDoc(profileId);
    final today = _todayKey();
    // Transacción: dos dispositivos nunca sustituyen el mismo sobre pendiente.
    return _db.runTransaction<List<FishInstance>>((tx) async {
      final meta = await tx.get(metaRef);
      final data = meta.data();
      if (data?['pendingPackDate'] == today && data?['pendingPackOptions'] is List) {
        return (data!['pendingPackOptions'] as List)
            .map((e) => FishInstance.fromPendingMap(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      final isExtra = data?['lastPackDate'] == today;
      if (isExtra && ((data?['extraPackCredits'] ?? 0) as num).toInt() < 1) {
        throw StateError('Ya has usado el sobre de hoy y no quedan sobres extra.');
      }
      final options = <FishInstance>[];
      while (options.length < 5) {
        final def = _randomAnimalByRarity();
        if (options.any((e) => e.fishId == def.id)) continue;
        final shiny = _random.nextDouble() < 0.01;
        options.add(FishInstance(
          id: 'animal_${DateTime.now().microsecondsSinceEpoch}_${_random.nextInt(1 << 30)}',
          fishId: def.id,
          shiny: shiny,
          shinyHue: shiny ? _random.nextDouble() * 360 : null,
          modifiers: _rollModifiers(),
          ownerProfileId: profileId,
          obtainedAt: Timestamp.now(),
        ));
      }
      tx.set(metaRef, {
        'pendingPackDate': today,
        'pendingPackExtra': isExtra,
        'pendingPackOptions': options.map((e) => e.toPendingMap()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return options;
    });
  }

  Future<void> claimFish({
    required String profileId,
    required FishInstance fish,
    required bool addToOwnFishbowl,
  }) async {
    final date = _todayKey();
    final metaRef = _metaDoc(profileId);
    await _db.runTransaction((tx) async {
      final metaSnap = await tx.get(metaRef);
      _validatePending(metaSnap.data(), fish, profileId, date);
      tx.set(_inventoryCol(profileId).doc(fish.id), fish.toMap());
      if (addToOwnFishbowl) {
        tx.set(_farmCol(profileId).doc(fish.id), fish.toMap());
      }
      tx.set(metaRef, _claimedMeta(date, metaSnap.data()), SetOptions(merge: true));
    });
  }

  Future<void> sendFishToProfile({
    required String fromProfileId,
    required String toProfileId,
    required FishInstance fish,
  }) async {
    if (toProfileId == fromProfileId) {
      throw StateError('Para quedártelo usa el botón Granja.');
    }
    final date = _todayKey();
    final metaRef = _metaDoc(fromProfileId);
    final recipientRef = _groupDoc.collection('profiles').doc(toProfileId);
    final sent = fish.copyWith(
      ownerProfileId: toProfileId,
      senderProfileId: fromProfileId,
      obtainedAt: Timestamp.now(),
    );

    await _db.runTransaction((tx) async {
      final metaSnap = await tx.get(metaRef);
      final recipientSnap = await tx.get(recipientRef);
      _validatePending(metaSnap.data(), fish, fromProfileId, date);
      if (!recipientSnap.exists) throw StateError('El destinatario no existe.');
      tx.set(_farmCol(toProfileId).doc(sent.id), sent.toMap());
      tx.set(metaRef, _claimedMeta(date, metaSnap.data()), SetOptions(merge: true));
    });
  }

  void _validatePending(
    Map<String, dynamic>? data,
    FishInstance animal,
    String profileId,
    String date,
  ) {
    if (data?['lastPackDate'] == date && data?['pendingPackExtra'] != true) {
      throw StateError('Ya has utilizado el sobre de hoy.');
    }
    if (data?['pendingPackDate'] != date) {
      throw StateError('El sobre ha caducado; abre el del día de hoy.');
    }
    final candidates = data?['pendingPackOptions'];
    if (candidates is! List) throw StateError('No existe un sobre pendiente.');
    final valid = candidates.any((raw) {
      final option = FishInstance.fromPendingMap(Map<String, dynamic>.from(raw as Map));
      return option.id == animal.id && option.fishId == animal.fishId &&
          option.shiny == animal.shiny && option.shinyHue == animal.shinyHue &&
          option.modifiers.join('|') == animal.modifiers.join('|') &&
          option.ownerProfileId == profileId;
    });
    if (!valid) throw StateError('Este animal no pertenece al sobre pendiente.');
  }

  Map<String, dynamic> _claimedMeta(String date, Map<String, dynamic>? data) {
    final extra = data?['pendingPackExtra'] == true;
    final credits = ((data?['extraPackCredits'] ?? 0) as num).toInt();
    if (extra && credits < 1) throw StateError('No tienes sobres extra.');
    return {
        'lastPackDate': date,
        if (extra) 'extraPackCredits': credits - 1,
        'pendingPackExtra': FieldValue.delete(),
        'pendingPackDate': FieldValue.delete(),
        'pendingPackOptions': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
  }

  FishDefinition _randomAnimalByRarity() {
    final r = _rollRarity();
    final matches = fishDefinitions.where((d) => d.rarity == r).toList();
    return matches[_random.nextInt(matches.length)];
  }

  FishRarity _rollRarity() {
    final roll = _random.nextDouble() * 100;
    if (roll < 65) return FishRarity.comun;
    if (roll < 90) return FishRarity.pocoComun;
    if (roll < 98.5) return FishRarity.epico;
    return FishRarity.legendario;
  }

  List<String> _rollModifiers() {
    final roll = _random.nextDouble() * 100;
    final count = roll < 72 ? 0 : roll < 95 ? 1 : roll < 99.5 ? 2 : 3;
    final values = FishModifier.values.map((m) => m.name).toList()..shuffle(_random);
    return values.take(count).toList();
  }

  String _todayKey() {
    final d = DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
}
