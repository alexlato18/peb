import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/character_class.dart';
import '../models/rogue_steal_model.dart';
import 'economy_service.dart';
import 'rpg_character_service.dart';
class RogueTargetProfile {
  final String profileId;
  final String uid;
  final String displayName;

  const RogueTargetProfile({
    required this.profileId,
    required this.uid,
    required this.displayName,
  });
}
class RogueService {
  final FirebaseFirestore _firestore;
  final RpgCharacterService _characterService;
  final EconomyService _economyService;

  RogueService({
    FirebaseFirestore? firestore,
    RpgCharacterService? characterService,
    EconomyService? economyService,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _characterService = characterService ?? RpgCharacterService(),
        _economyService = economyService ?? EconomyService();

  CollectionReference<Map<String, dynamic>> get _stealsRef {
    return _firestore.collection('rogueSteals');
  }

  DocumentReference<Map<String, dynamic>> _userDoc(String userId) {
    return _firestore.collection('users').doc(userId);
  }

  String getCurrentWeekKey() {
    final now = DateTime.now();

    final firstDayOfYear = DateTime(now.year, 1, 1);
    final dayOfYear = now.difference(firstDayOfYear).inDays + 1;
    final week = ((dayOfYear - now.weekday + 10) / 7).floor();

    return '${now.year}-W${week.toString().padLeft(2, '0')}';
  }

  String _stealId({
    required String rogueUserId,
    required String weekKey,
  }) {
    return '${rogueUserId}_$weekKey';
  }
  Stream<List<RogueTargetProfile>> watchAvailableTargets({
  required String currentProfileId,
}) {
  return _firestore
      .collection('groups')
      .doc('peb')
      .collection('profiles')
      .snapshots()
      .map((snapshot) {
    final profiles = snapshot.docs.map((doc) {
      final data = doc.data();

      return RogueTargetProfile(
        profileId: doc.id,
        uid: data['uid'] ?? '',
        displayName: data['name'] ?? data['displayName'] ?? doc.id,
      );
    }).where((profile) {
      return profile.profileId != currentProfileId && profile.uid.isNotEmpty;
    }).toList();

    profiles.sort(
      (a, b) => a.displayName.toLowerCase().compareTo(
            b.displayName.toLowerCase(),
          ),
    );

    return profiles;
  });
}
  Future<RogueStealModel?> getThisWeekSteal(String rogueUserId) async {
    final weekKey = getCurrentWeekKey();
    final id = _stealId(
      rogueUserId: rogueUserId,
      weekKey: weekKey,
    );

    final doc = await _stealsRef.doc(id).get();

    if (!doc.exists || doc.data() == null) {
      return null;
    }

    return RogueStealModel.fromMap(doc.data()!);
  }

  Stream<RogueStealModel?> watchThisWeekSteal(String rogueUserId) {
    final weekKey = getCurrentWeekKey();
    final id = _stealId(
      rogueUserId: rogueUserId,
      weekKey: weekKey,
    );

    return _stealsRef.doc(id).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) {
        return null;
      }

      return RogueStealModel.fromMap(doc.data()!);
    });
  }

  Future<int> calculateStealPreview({
    required String rogueUserId,
    required String targetUserId,
  }) async {
    final rogueCharacter = await _characterService.getCharacter(rogueUserId);

    if (rogueCharacter == null) {
      throw Exception('No tienes personaje RPG creado.');
    }

    if (rogueCharacter.characterClass != CharacterClass.rogue) {
      throw Exception('Solo los Rogue pueden robar.');
    }

    final targetCoins = await _economyService.getCoins(targetUserId);

    final baseAmount = rogueCharacter.rogueWeeklyStealAmount;
    final maxByVictimCoins = (targetCoins * 0.10).floor();

    final amount = baseAmount < maxByVictimCoins
        ? baseAmount
        : maxByVictimCoins;

    if (amount < 1) {
      return 0;
    }

    return amount;
  }

  Future<RogueStealModel> stealFromUser({
    required String rogueUserId,
    required String targetUserId,
  }) async {
    if (rogueUserId == targetUserId) {
      throw Exception('No puedes robarte a ti mismo.');
    }

    final rogueCharacter = await _characterService.getCharacter(rogueUserId);

    if (rogueCharacter == null) {
      throw Exception('No tienes personaje RPG creado.');
    }

    if (rogueCharacter.characterClass != CharacterClass.rogue) {
      throw Exception('Solo los Rogue pueden robar.');
    }

    final weekKey = getCurrentWeekKey();
    final stealId = _stealId(
      rogueUserId: rogueUserId,
      weekKey: weekKey,
    );

    final stealRef = _stealsRef.doc(stealId);
    final targetRef = _userDoc(targetUserId);
    final shieldRef = _firestore.collection('rogueShields').doc(targetUserId);
    var wasBlocked = false;

    late RogueStealModel finalSteal;

    await _firestore.runTransaction((transaction) async {
      final stealSnapshot = await transaction.get(stealRef);

      if (stealSnapshot.exists) {
        throw Exception('Ya has usado tu robo semanal.');
      }

      final targetSnapshot = await transaction.get(targetRef);
      final shieldSnapshot = await transaction.get(shieldRef);
      final expiry = shieldSnapshot.data()?['expiresAt'];
      wasBlocked = expiry is Timestamp && DateTime.now().isBefore(expiry.toDate());
      if(wasBlocked){
        finalSteal = RogueStealModel(
          id:stealId,rogueUserId:rogueUserId,targetUserId:targetUserId,
          coinsStolen:0,rogueLevel:rogueCharacter.level,
          weekKey:weekKey,createdAt:DateTime.now(),
        );
        transaction.set(stealRef,{...finalSteal.toMap(),'blockedByShield':true});
        transaction.delete(shieldRef);
        return;
      }

      final targetCoins = targetSnapshot.exists
          ? ((targetSnapshot.data()?['coins'] ?? 0).toInt())
          : 0;

      final baseAmount = rogueCharacter.rogueWeeklyStealAmount;
      final maxByVictimCoins = (targetCoins * 0.10).floor();

      var amount = baseAmount < maxByVictimCoins
          ? baseAmount
          : maxByVictimCoins;

      if (amount < 1) {
        throw Exception('Ese usuario no tiene suficientes monedas para robar.');
      }

      finalSteal = RogueStealModel(
        id: stealId,
        rogueUserId: rogueUserId,
        targetUserId: targetUserId,
        coinsStolen: amount,
        rogueLevel: rogueCharacter.level,
        weekKey: weekKey,
        createdAt: DateTime.now(),
      );

      transaction.set(stealRef, finalSteal.toMap());
    });

    if(wasBlocked) return finalSteal;
    await _economyService.transferCoins(
      fromUserId: targetUserId,
      toUserId: rogueUserId,
      amount: finalSteal.coinsStolen,
      reason: 'rogue_weekly_steal',
    );

    return finalSteal;
  }
}