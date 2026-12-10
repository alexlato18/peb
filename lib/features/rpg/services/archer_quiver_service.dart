import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/character_class.dart';
import '../models/rpg_character_model.dart';

/// Solo se guarda el contador diario, sin historial ni objetivos.
class ArcherQuiverState {
  const ArcherQuiverState({required this.dayKey, required this.used});
  final String dayKey;
  final int used;

  int remaining({required int capacity, required String todayKey}) {
    final left = capacity - (dayKey == todayKey ? used : 0);
    return left < 0 ? 0 : left;
  }

  factory ArcherQuiverState.fromMap(Map<String, dynamic>? data) =>
      ArcherQuiverState(
        dayKey: data?['dayKey'] is String ? data!['dayKey'] as String : '',
        used: data?['used'] is num ? (data!['used'] as num).toInt() : 0,
      );
}

class ArcherQuiverService {
  ArcherQuiverService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _ref(String id) =>
      _db.collection('archerQuivers').doc(id);

  /// Misma fecha local que utiliza el RPG para la batalla diaria.
  String todayKey() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Stream<ArcherQuiverState> watchQuiver(String id) =>
      _ref(id).snapshots()
          .map((snap) => ArcherQuiverState.fromMap(snap.data()));

  /// Consume una única flecha. La transacción evita el doble gasto accidental.
  Future<int> shoot(String profileId) async {
    final today = todayKey();
    final characterRef = _db.collection('characters').doc(profileId);
    final quiverRef = _ref(profileId);
    return _db.runTransaction<int>((tx) async {
      final characterSnapshot = await tx.get(characterRef);
      final quiverSnapshot = await tx.get(quiverRef);
      final data = characterSnapshot.data();
      if (data == null) throw StateError('No se encuentra el personaje RPG.');
      final character = RpgCharacterModel.fromMap(data);
      if (character.characterClass != CharacterClass.archer) {
        throw StateError('Solo los Arqueros pueden disparar.');
      }
      final max = character.archerDailyArrows;
      final state = ArcherQuiverState.fromMap(quiverSnapshot.data());
      final used = state.dayKey == today ? state.used : 0;
      if (used >= max) {
        throw StateError('No te quedan flechas; vuelven mañana.');
      }
      tx.set(quiverRef, {
        'dayKey': today,
        'used': used + 1,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return max - used - 1;
    });
  }
}
