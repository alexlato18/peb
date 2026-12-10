import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../data/mage_spell_catalog.dart';
import '../models/character_class.dart';
import '../models/mage_spell_model.dart';
import '../models/rpg_character_model.dart';

/// El cliente solo APRENDE hechizos en Firestore.
/// Lanzar, descontar cooldowns y canjear cartas se realizan en Cloud Functions.
class MageSpellService {
  MageSpellService({FirebaseFirestore? firestore, FirebaseFunctions? functions})
      : _db = firestore ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instanceFor(region: 'europe-west1');

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  DocumentReference<Map<String,dynamic>> _grim(String id) =>
      _db.collection('mageGrimoires').doc(id);
  CollectionReference<Map<String,dynamic>> _states(String id) =>
      _db.collection('mageSpellStates').doc(id).collection('spells');

  Stream<List<String>> watchLearnedSpells(String id) =>
      _grim(id).snapshots().map((s) =>
          ((s.data()?['learnedIds'] as List?) ?? []).whereType<String>().toList());

  Stream<Map<String, DateTime>> watchCooldowns(String id) =>
      _states(id).snapshots().map((snap) => {
        for (final d in snap.docs)
          if (d.data()['nextAvailableAt'] is Timestamp)
            d.id: (d.data()['nextAvailableAt'] as Timestamp).toDate(),
      });

  Future<void> learn({required String mageId, required String spellId}) async {
    final spell = MageSpellCatalog.findById(spellId);
    if (spell == null) throw StateError('Hechizo desconocido.');
    final charRef = _db.collection('characters').doc(mageId);
    final grimRef = _grim(mageId);
    await _db.runTransaction((tx) async {
      final charSnap = await tx.get(charRef);
      final grim = await tx.get(grimRef);
      if (charSnap.data() == null) throw StateError('No existe el personaje.');
      final character = RpgCharacterModel.fromMap(charSnap.data()!);
      if (character.characterClass != CharacterClass.mage) {
        throw StateError('Solo para magos.');
      }
      if (character.level < spell.requiredLevel) {
        throw StateError('Necesitas nivel ${spell.requiredLevel}.');
      }
      final known = ((grim.data()?['learnedIds'] as List?) ?? [])
          .whereType<String>().toSet();
      if (known.contains(spellId)) throw StateError('Ya conoces este hechizo.');
      if (known.length >= MageSpellCatalog.learningSlotsAtLevel(character.level)) {
        throw StateError('No te quedan puntos de aprendizaje.');
      }
      known.add(spellId);
      tx.set(grimRef, {
        'learnedIds': known.toList()..sort(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });
  }

  Future<String> cast({
    required String mageId,
    required MageSpellModel spell,
    String? targetId,
    String? targetName,
    String? details,
    String? option,
  }) async {
    try {
      final reply = await _functions.httpsCallable('pebCastMageSpell').call({
        'mageId': mageId,
        'spellId': spell.id,
        'targetId': targetId,
        'targetName': targetName,
        'details': details,
        'option': option,
      });
      final data = Map<String, dynamic>.from(reply.data as Map);
      return (data['message'] ?? 'Hechizo lanzado.').toString();
    } on FirebaseFunctionsException catch (e) {
      throw StateError('Magia: ${e.message ?? e.code} (${e.code})');
    }
  }

  /// La lista se consulta al servidor para no abrir el inventario completo
  /// de otros miembros en las reglas de Firestore.
  Future<List<Map<String, String>>> getEquippedChoices({
    required String mageId,
    required String targetId,
  }) async {
    final result = await _functions.httpsCallable('pebMagicEquippedChoices').call({
      'mageId': mageId,
      'targetId': targetId,
    });
    final data = Map<String, dynamic>.from(result.data as Map);
    return ((data['items'] as List?) ?? [])
        .whereType<Map>()
        .map((item) => {
          'id': (item['id'] ?? '').toString(),
          'itemDefinitionId': (item['itemDefinitionId'] ?? '').toString(),
        }).toList();
  }

  /// Canje de carta presencial sin escritura directa en Firestore.
  Future<String> redeemCard({
    required String ownerId,
    required String inventoryItemId,
  }) async {
    try {
      final result = await _functions.httpsCallable('pebRedeemMageCard').call({
        'ownerId': ownerId,
        'inventoryItemId': inventoryItemId,
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      return (data['message'] ?? 'Carta canjeada.').toString();
    } on FirebaseFunctionsException catch (e) {
      throw StateError('Canje: ${e.message ?? e.code} (${e.code})');
    }
  }
}
