import 'package:cloud_firestore/cloud_firestore.dart';

class EconomyService {
  final FirebaseFirestore _firestore;

  EconomyService({
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _userDoc(String userId) {
    return _firestore.collection('users').doc(userId);
  }

  Future<int> getCoins(String userId) async {
    final doc = await _userDoc(userId).get();

    if (!doc.exists || doc.data() == null) {
      return 0;
    }

    return (doc.data()!['coins'] ?? 0).toInt();
  }

  Stream<int> watchCoins(String userId) {
    return _userDoc(userId).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) {
        return 0;
      }

      return (doc.data()!['coins'] ?? 0).toInt();
    });
  }

  Future<void> addCoins({
    required String userId,
    required int amount,
    String reason = 'unknown',
  }) async {
    if (amount <= 0) return;

    final userRef = _userDoc(userId);
    final logRef = _firestore.collection('economyLogs').doc();

    await _firestore.runTransaction((transaction) async {
      final userSnapshot = await transaction.get(userRef);

      final currentCoins = userSnapshot.exists
          ? ((userSnapshot.data()?['coins'] ?? 0).toInt())
          : 0;

      final newCoins = currentCoins + amount;

      transaction.set(
        userRef,
        {
          'coins': newCoins,
          'updatedAt': DateTime.now().toIso8601String(),
        },
        SetOptions(merge: true),
      );

      transaction.set(logRef, {
        'userId': userId,
        'type': 'add',
        'amount': amount,
        'reason': reason,
        'coinsBefore': currentCoins,
        'coinsAfter': newCoins,
        'createdAt': DateTime.now().toIso8601String(),
      });
    });
  }

  Future<void> spendCoins({
    required String userId,
    required int amount,
    String reason = 'unknown',
  }) async {
    if (amount <= 0) return;

    final userRef = _userDoc(userId);
    final logRef = _firestore.collection('economyLogs').doc();

    await _firestore.runTransaction((transaction) async {
      final userSnapshot = await transaction.get(userRef);

      final currentCoins = userSnapshot.exists
          ? ((userSnapshot.data()?['coins'] ?? 0).toInt())
          : 0;

      if (currentCoins < amount) {
        throw Exception('No tienes monedas suficientes.');
      }

      final newCoins = currentCoins - amount;

      transaction.set(
        userRef,
        {
          'coins': newCoins,
          'updatedAt': DateTime.now().toIso8601String(),
        },
        SetOptions(merge: true),
      );

      transaction.set(logRef, {
        'userId': userId,
        'type': 'spend',
        'amount': amount,
        'reason': reason,
        'coinsBefore': currentCoins,
        'coinsAfter': newCoins,
        'createdAt': DateTime.now().toIso8601String(),
      });
    });
  }

  Future<void> transferCoins({
    required String fromUserId,
    required String toUserId,
    required int amount,
    String reason = 'transfer',
  }) async {
    if (amount <= 0) return;

    final fromRef = _userDoc(fromUserId);
    final toRef = _userDoc(toUserId);
    final logRef = _firestore.collection('economyLogs').doc();

    await _firestore.runTransaction((transaction) async {
      final fromSnapshot = await transaction.get(fromRef);
      final toSnapshot = await transaction.get(toRef);

      final fromCoins = fromSnapshot.exists
          ? ((fromSnapshot.data()?['coins'] ?? 0).toInt())
          : 0;

      final toCoins = toSnapshot.exists
          ? ((toSnapshot.data()?['coins'] ?? 0).toInt())
          : 0;

      if (fromCoins < amount) {
        throw Exception('El usuario no tiene monedas suficientes.');
      }

      final newFromCoins = fromCoins - amount;
      final newToCoins = toCoins + amount;

      transaction.set(
        fromRef,
        {
          'coins': newFromCoins,
          'updatedAt': DateTime.now().toIso8601String(),
        },
        SetOptions(merge: true),
      );

      transaction.set(
        toRef,
        {
          'coins': newToCoins,
          'updatedAt': DateTime.now().toIso8601String(),
        },
        SetOptions(merge: true),
      );

      transaction.set(logRef, {
        'type': 'transfer',
        'fromUserId': fromUserId,
        'toUserId': toUserId,
        'amount': amount,
        'reason': reason,
        'fromCoinsBefore': fromCoins,
        'fromCoinsAfter': newFromCoins,
        'toCoinsBefore': toCoins,
        'toCoinsAfter': newToCoins,
        'createdAt': DateTime.now().toIso8601String(),
      });
    });
  }
}