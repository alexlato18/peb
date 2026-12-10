import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/casino_log_model.dart';
import '../models/character_class.dart';
import '../models/rpg_character_model.dart';
import 'economy_service.dart';
import 'rpg_character_service.dart';

class CasinoPlayResult {
  final String game;
  final String result;
  final int bet;
  final int payout;
  final int profit;
  final Map<String, dynamic> data;

  const CasinoPlayResult({
    required this.game,
    required this.result,
    required this.bet,
    required this.payout,
    required this.profit,
    required this.data,
  });

  bool get won => profit > 0;
  bool get lost => profit < 0;
  bool get pushed => profit == 0;
}

class RouletteResult {
  final int number;
  final String color;

  const RouletteResult({
    required this.number,
    required this.color,
  });
}

class BingoResult {
  final List<int> cardNumbers;
  final List<int> drawnNumbers;
  final bool lineCompleted;
  final bool bingoCompleted;

  const BingoResult({
    required this.cardNumbers,
    required this.drawnNumbers,
    required this.lineCompleted,
    required this.bingoCompleted,
  });
}

class CasinoService {
  final FirebaseFirestore _firestore;
  final EconomyService _economyService;
  final RpgCharacterService _characterService;
  final Random _random;

  CasinoService({
    FirebaseFirestore? firestore,
    EconomyService? economyService,
    RpgCharacterService? characterService,
    Random? random,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _economyService = economyService ?? EconomyService(),
        _characterService = characterService ?? RpgCharacterService(),
        _random = random ?? Random();

  CollectionReference<Map<String, dynamic>> get _casinoLogsRef {
    return _firestore.collection('casinoLogs');
  }

  Future<RpgCharacterModel> _getCharacterOrThrow(String userId) async {
    final character = await _characterService.getCharacter(userId);

    if (character == null) {
      throw Exception('No tienes personaje RPG creado.');
    }

    return character;
  }

  int applyBardBonus({
    required int bet,
    required int basePayout,
    required RpgCharacterModel character,
  }) {
    if (basePayout <= bet) {
      return basePayout;
    }

    if (character.characterClass != CharacterClass.bard) {
      return basePayout;
    }

    final profit = basePayout - bet;
    final bonus = (profit * character.bardCasinoBonus).round();

    return basePayout + bonus;
  }

  Future<void> _logCasinoPlay({
    required String userId,
    required CasinoPlayResult result,
  }) async {
    final ref = _casinoLogsRef.doc();

    final log = CasinoLogModel(
      id: ref.id,
      userId: userId,
      game: result.game,
      bet: result.bet,
      payout: result.payout,
      profit: result.profit,
      result: result.result,
      createdAt: DateTime.now(),
    );

    await ref.set({
      ...log.toMap(),
      'data': result.data,
    });
  }

  /// Consume una única carga del Dado trucado; usar después de cobrar apuesta.
  /// Las operaciones del casino deben trasladarse a Functions para evitar
  /// falsificar premios desde el cliente.
  Future<bool> consumeGuaranteedWin(String userId) async {
    final ref=_firestore.collection('casinoLuck').doc(userId);
    return _firestore.runTransaction<bool>((tx) async {
      final snap=await tx.get(ref);
      final amount=((snap.data()?['charges']??0) as num).toInt();
      if(amount<1)return false;
      tx.set(ref,{'charges':amount-1,'usedAt':FieldValue.serverTimestamp()},
        SetOptions(merge:true));
      return true;
    });
  }

  Future<void> _chargeBet({
    required String userId,
    required int bet,
    required String game,
  }) async {
    if (bet <= 0) {
      throw Exception('La apuesta debe ser mayor que 0.');
    }

    await _economyService.spendCoins(
      userId: userId,
      amount: bet,
      reason: 'casino_${game}_bet',
    );
  }

  Future<void> _payReward({
    required String userId,
    required int payout,
    required String game,
  }) async {
    if (payout <= 0) return;

    await _economyService.addCoins(
      userId: userId,
      amount: payout,
      reason: 'casino_${game}_payout',
    );
  }

  Future<CasinoPlayResult> playRoulette({
    required String userId,
    required int bet,
    required String betType,
    int? chosenNumber,
  }) async {
    final character = await _getCharacterOrThrow(userId);
    if(betType=='number' &&
        (chosenNumber==null||chosenNumber<0||chosenNumber>36)){
      throw StateError('El número elegido debe estar entre 0 y 36.');
    }
    if(!const {'red','black','even','odd','number'}.contains(betType)){
      throw StateError('Tipo de apuesta inválido.');
    }

    await _chargeBet(
      userId: userId,
      bet: bet,
      game: 'roulette',
    );

    final guaranteed=await consumeGuaranteedWin(userId);
    final number = guaranteed ? switch(betType){
      'red'=>1,'black'=>2,'even'=>2,'odd'=>1,
      'number'=>chosenNumber??-1,_=>-1,
    } : _random.nextInt(37);
    if(number<0||number>36) throw StateError('Apuesta no válida.');
    final color = _rouletteColor(number);

    var basePayout = 0;
    var won = false;

    switch (betType) {
      case 'red':
        won = color == 'red';
        basePayout = won ? bet * 2 : 0;
        break;
      case 'black':
        won = color == 'black';
        basePayout = won ? bet * 2 : 0;
        break;
      case 'even':
        won = number != 0 && number.isEven;
        basePayout = won ? bet * 2 : 0;
        break;
      case 'odd':
        won = number != 0 && number.isOdd;
        basePayout = won ? bet * 2 : 0;
        break;
      case 'number':
        if (chosenNumber == null || chosenNumber < 0 || chosenNumber > 36) {
          throw Exception('Número elegido no válido.');
        }
        won = number == chosenNumber;
        basePayout = won ? bet * 35 : 0;
        break;
      default:
        throw Exception('Tipo de apuesta no válido.');
    }

    final payout = applyBardBonus(
      bet: bet,
      basePayout: basePayout,
      character: character,
    );

    await _payReward(
      userId: userId,
      payout: payout,
      game: 'roulette',
    );

    final result = CasinoPlayResult(
      game: 'roulette',
      result: won ? 'win' : 'lose',
      bet: bet,
      payout: payout,
      profit: payout - bet,
      data: {
        'betType': betType,
        'chosenNumber': chosenNumber,
        'number': number,
        'color': color,
      },
    );

    await _logCasinoPlay(
      userId: userId,
      result: result,
    );

    return result;
  }

  String _rouletteColor(int number) {
    if (number == 0) return 'green';

    const redNumbers = {
      1,
      3,
      5,
      7,
      9,
      12,
      14,
      16,
      18,
      19,
      21,
      23,
      25,
      27,
      30,
      32,
      34,
      36,
    };

    return redNumbers.contains(number) ? 'red' : 'black';
  }
  Future<void> logExternalCasinoPlay({
  required String userId,
  required CasinoPlayResult result,
}) async {
  await _logCasinoPlay(
    userId: userId,
    result: result,
  );
}
  Future<CasinoPlayResult> playBingo({
    required String userId,
    required int bet,
  }) async {
    final character = await _getCharacterOrThrow(userId);

    await _chargeBet(
      userId: userId,
      bet: bet,
      game: 'bingo',
    );

    final guaranteed=await consumeGuaranteedWin(userId);
    final cardNumbers = _generateBingoCard();
    final drawnNumbers = _drawBingoNumbers();
    if(guaranteed) drawnNumbers.addAll(cardNumbers.where((n)=>!drawnNumbers.contains(n)));

    final lineCompleted = _hasCompletedLine(
      cardNumbers: cardNumbers,
      drawnNumbers: drawnNumbers,
    );

    final bingoCompleted = cardNumbers.every(drawnNumbers.contains);

    var basePayout = 0;
    var resultText = 'lose';

    if (bingoCompleted) {
      basePayout = bet * 10;
      resultText = 'bingo';
    } else if (lineCompleted) {
      basePayout = bet * 2;
      resultText = 'line';
    }

    final payout = applyBardBonus(
      bet: bet,
      basePayout: basePayout,
      character: character,
    );

    await _payReward(
      userId: userId,
      payout: payout,
      game: 'bingo',
    );

    final result = CasinoPlayResult(
      game: 'bingo',
      result: resultText,
      bet: bet,
      payout: payout,
      profit: payout - bet,
      data: {
        'cardNumbers': cardNumbers,
        'drawnNumbers': drawnNumbers,
        'lineCompleted': lineCompleted,
        'bingoCompleted': bingoCompleted,
      },
    );

    await _logCasinoPlay(
      userId: userId,
      result: result,
    );

    return result;
  }

  List<int> _generateBingoCard() {
    final numbers = List<int>.generate(30, (index) => index + 1);
    numbers.shuffle(_random);

    return numbers.take(9).toList();
  }

  List<int> _drawBingoNumbers() {
    final numbers = List<int>.generate(30, (index) => index + 1);
    numbers.shuffle(_random);

    return numbers.take(12).toList();
  }

  bool _hasCompletedLine({
    required List<int> cardNumbers,
    required List<int> drawnNumbers,
  }) {
    if (cardNumbers.length != 9) return false;

    final lines = [
      [cardNumbers[0], cardNumbers[1], cardNumbers[2]],
      [cardNumbers[3], cardNumbers[4], cardNumbers[5]],
      [cardNumbers[6], cardNumbers[7], cardNumbers[8]],
    ];

    for (final line in lines) {
      final completed = line.every(drawnNumbers.contains);

      if (completed) {
        return true;
      }
    }

    return false;
  }
}