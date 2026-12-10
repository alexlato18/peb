import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:peb/diarios/services/daily_game_xp_service.dart';
import 'package:peb/features/rpg/models/character_class.dart';
import 'package:peb/features/rpg/services/inventory_service.dart';

import '../models/daily_battle_run_model.dart';
import '../models/rpg_character_model.dart';
import '../models/stats_model.dart';
import 'battle_service.dart';
import 'economy_service.dart';

class DailyBattleService {
  final FirebaseFirestore _firestore;
  final EconomyService _economyService;
  final BattleService _battleService;
  final InventoryService _inventoryService;
 DailyBattleService({
    FirebaseFirestore? firestore,
    EconomyService? economyService,
    BattleService? battleService,
    InventoryService? inventoryService,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _economyService = economyService ?? EconomyService(),
        _battleService = battleService ?? BattleService(),
        _inventoryService = inventoryService ?? InventoryService();

  CollectionReference<Map<String, dynamic>> get _runsRef {
    return _firestore.collection('dailyBattleRuns');
  }

  String getTodayKey() {
    final now = DateTime.now();

    final year = now.year.toString().padLeft(4, '0');
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  String _runIdForUserAndDate({
    required String userId,
    required String dateKey,
  }) {
    return '${userId}_$dateKey';
  }

  DocumentReference<Map<String, dynamic>> _todayRunRef(String userId) {
    final dateKey = getTodayKey();
    final runId = _runIdForUserAndDate(
      userId: userId,
      dateKey: dateKey,
    );

    return _runsRef.doc(runId);
  }

  Future<DailyBattleRunModel?> getTodayRun(String userId) async {
    final doc = await _todayRunRef(userId).get();

    if (!doc.exists || doc.data() == null) {
      return null;
    }

    return DailyBattleRunModel.fromMap(doc.data()!);
  }

  Stream<DailyBattleRunModel?> watchTodayRun(String userId) {
    return _todayRunRef(userId).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) {
        return null;
      }

      return DailyBattleRunModel.fromMap(doc.data()!);
    });
  }

  Stream<int> watchExtraCredits(String userId) => _firestore
      .collection('battleExtraCredits').doc(userId).snapshots()
      .map((s)=>((s.data()?['credits']??0) as num).toInt());

  Future<BattleResult> runDailyBattle({
    required String userId,
    required String playerName,
    required RpgCharacterModel character,
  }) async {
    final dateKey = getTodayKey();
    final runId = _runIdForUserAndDate(
      userId: userId,
      dateKey: dateKey,
    );

    final runRef = _runsRef.doc(runId);

    final equippedItems = await _inventoryService.getInventory(userId);
    final disarmRef = _firestore.collection('battleDisarms').doc(userId);
    final disarmSnap = await disarmRef.get();
    final expires = disarmSnap.data()?['expiresAt'];
final disarmData = disarmSnap.data();

final bool isDisarmed = expires != null &&
    DateTime.now().isBefore(expires.toDate());

final String? disarmedItemId = isDisarmed
    ? (disarmData?['itemId'] as String?)
    : null;

    final equippedStats = _inventoryService.calculateEquippedStats(
      equippedItems.where((item)=>item.id!=disarmedItemId).toList());
    final buffRef = _firestore.collection('battleConsumables').doc(userId);
    final buffSnapshot = await buffRef.get();
    final buffStats = StatsModel.fromMap(buffSnapshot.data()?['stats']);
    final finalPlayerStats = character.statsWithoutItems + equippedStats + buffStats;

    final result = _battleService.runDailyBattle(
      playerName: playerName,
      playerStats: finalPlayerStats,
    );

    final run = DailyBattleRunModel(
      id: runId,
      userId: userId,
      dateKey: dateKey,
      monstersDefeated: result.monstersDefeated,
      coinsEarned: result.coinsEarned,
      characterLevel: character.level,
      characterClass: character.characterClass.id,
      createdAt: DateTime.now(),
    );

    await _firestore.runTransaction((transaction) async {
      final runSnapshot = await transaction.get(runRef);
      final creditRef = _firestore.collection('battleExtraCredits').doc(userId);
      final credit = await transaction.get(creditRef);
      final actualBuff = await transaction.get(buffRef);
      final currentDisarm = await transaction.get(disarmRef);
      final remaining=((credit.data()?['credits']??0) as num).toInt();
      final alreadyUsed=((credit.data()?['usedToday']??0) as num).toInt();
      final lastUseDay=credit.data()?['usedDate'];
      final usedToday=lastUseDay==dateKey?alreadyUsed:0;
      if(runSnapshot.exists && remaining<1){
        throw StateError('Ya has hecho tu batalla diaria. Necesitas un crédito de Batalla extra.');
      }
      final actualRunRef=runSnapshot.exists?
          _runsRef.doc('${runId}_extra_${usedToday+1}'):runRef;
      final existingExtra=runSnapshot.exists?await transaction.get(actualRunRef):null;
      if(existingExtra?.exists==true) throw StateError('Batalla extra ya utilizada.');
      // Si el potenciador ha cambiado durante la simulación, abortar.
      if (buffSnapshot.exists != actualBuff.exists ||
          (buffSnapshot.exists &&
              buffSnapshot.data()?['itemDefinitionId'] !=
                  actualBuff.data()?['itemDefinitionId'])) {
        throw StateError('Ha cambiado el consumible preparado. Repite el intento.');
      }
      transaction.set(actualRunRef, {...run.toMap(),'id':actualRunRef.id});
      if (runSnapshot.exists) {
        transaction.set(creditRef,{
          'credits':remaining-1,'usedDate':dateKey,'usedToday':usedToday+1,
        },SetOptions(merge:true));
      }
      if (isDisarmed && currentDisarm.exists &&
          currentDisarm.data()?['itemId']==disarmedItemId){
        transaction.delete(disarmRef);
      }
      if (actualBuff.exists) transaction.delete(buffRef);
    });

    // La run ya esta guardada. Solo la PRIMERA run del dia da 25 XP;
    // los extras no la duplican gracias a la marca del backend.
    try {
      await DailyGameXpService().rewardDailyBattleCompletion(
        profileId: userId,
      );
    } catch (error, stack) {
      debugPrint('[PEB/XP] No se pudo acreditar batalla diaria: $error');
      debugPrintStack(stackTrace: stack);
      // Se puede recuperar al volver a abrir Juegos diarios.
    }

    if (result.coinsEarned > 0) {
      await _economyService.addCoins(
        userId: userId,
        amount: result.coinsEarned,
        reason: 'daily_battle',
      );
    }

    return result;
  }

  Future<List<DailyBattleRunModel>> getRecentRuns({
    required String userId,
    int limit = 10,
  }) async {
    final query = await _runsRef
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();

    return query.docs
        .map((doc) => DailyBattleRunModel.fromMap(doc.data()))
        .toList();
  }
}