import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/character_class.dart';
import '../models/rpg_character_model.dart';

class RpgCharacterService {
  final FirebaseFirestore _firestore;

  RpgCharacterService({
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _charactersRef {
    return _firestore.collection('characters');
  }

  DocumentReference<Map<String, dynamic>> _characterDoc(String userId) {
    return _charactersRef.doc(userId);
  }

  Future<RpgCharacterModel?> getCharacter(String userId) async {
    final doc = await _characterDoc(userId).get();

    if (!doc.exists || doc.data() == null) {
      return null;
    }

    return RpgCharacterModel.fromMap(doc.data()!);
  }

  Stream<RpgCharacterModel?> watchCharacter(String userId) {
    return _characterDoc(userId).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) {
        return null;
      }

      return RpgCharacterModel.fromMap(doc.data()!);
    });
  }

  Future<RpgCharacterModel> createCharacter({
    required String userId,
    required CharacterClass characterClass,
  }) async {
    final existingCharacter = await getCharacter(userId);

    if (existingCharacter != null) {
      return existingCharacter;
    }

    final character = RpgCharacterModel.create(
      userId: userId,
      characterClass: characterClass,
    );

    await _characterDoc(userId).set(character.toMap());

    return character;
  }

  Future<void> addXp({
    required String userId,
    required int amount,
  }) async {
    if (amount <= 0) return;

    await _firestore.runTransaction((transaction) async {
      final ref = _characterDoc(userId);
      final snapshot = await transaction.get(ref);

      if (!snapshot.exists || snapshot.data() == null) {
        throw Exception('El usuario no tiene personaje RPG creado.');
      }

      var character = RpgCharacterModel.fromMap(snapshot.data()!);

      var newXp = character.xp + amount;
      var newLevel = character.level;

      var xpNeeded = 100 + (newLevel * 50);

      while (newXp >= xpNeeded) {
        newXp -= xpNeeded;
        newLevel++;

        xpNeeded = 100 + (newLevel * 50);
      }

      character = character.copyWith(
        xp: newXp,
        level: newLevel,
        updatedAt: DateTime.now(),
      );

      transaction.update(ref, character.toMap());
    });
  }

  Future<void> deleteCharacter(String userId) async {
    await _characterDoc(userId).delete();
  }
}