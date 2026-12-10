import 'package:cloud_functions/cloud_functions.dart';

/// XP diaria: la entrega ocurre en el servidor (no usando UID como perfil).
/// Toda reclamacion se verifica contra sesion + resultado + marca idempotente.
class DailyGameXpService {
  DailyGameXpService({FirebaseFunctions? functions})
      : _functions = functions ??
            FirebaseFunctions.instanceFor(region: 'europe-west1');

  final FirebaseFunctions _functions;

  Future<Map<String, dynamic>> rewardDailyGameCompletion({
    required String gameId,
    required String profileId,
  }) async {
    final res = await _functions.httpsCallable('pebClaimDailyXp').call({
      'gameId': gameId,
      'profileId': profileId,
    });
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> rewardDailyBattleCompletion({
    required String profileId,
  }) async {
    final res = await _functions.httpsCallable('pebClaimDailyXp').call({
      'gameId': 'battle',
      'profileId': profileId,
    });
    return Map<String, dynamic>.from(res.data as Map);
  }

  /// Reintenta premios de todos los juegos de hoy, incluida batalla diaria.
  /// El servidor detecta cuales estan completados y cuales ya se cobraron.
  Future<Map<String, dynamic>> syncTodayRewards({
    required String profileId,
  }) async {
    final res = await _functions.httpsCallable('pebClaimDailyXp').call({
      'syncToday': true,
      'profileId': profileId,
    });
    return Map<String, dynamic>.from(res.data as Map);
  }
}
