import 'dart:async';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:peb/poker/widgets/poker_card.dart';

import '../models/character_class.dart';
import '../models/rpg_character_model.dart';
import '../services/blackjack_service.dart';
import '../services/casino_service.dart';
import '../services/economy_service.dart';
import '../services/rpg_character_service.dart';

class CasinoScreen extends StatefulWidget {
  const CasinoScreen({
    super.key,
    required this.currentProfileId,
  });

  final String currentProfileId;

  @override
  State<CasinoScreen> createState() => _CasinoScreenState();
}

class _CasinoScreenState extends State<CasinoScreen>
    with SingleTickerProviderStateMixin {
  final CasinoService _casinoService = CasinoService();
  final EconomyService _economyService = EconomyService();
  final RpgCharacterService _characterService = RpgCharacterService();
  final BlackjackService _blackjackService = BlackjackService();
  final Random _random = Random();

  late final TabController _tabController;
  late final Stream<int> _coinsStream;
  late final Future<RpgCharacterModel?> _characterFuture;

  // El saldo real llega por Firestore antes de terminar las animaciones.
  // Durante la ronda mostramos solo el saldo tras descontar la apuesta;
  // el resultado real se revela a la vez que la animación finaliza.
  int? _latestCoins;
  int? _lockedBalanceAtStart;
  int _lockedWager = 0;

  void _lockVisualBalance(int wager) {
    _lockedBalanceAtStart = _latestCoins;
    _lockedWager = wager;
  }

  void _releaseVisualBalance() {
    _lockedBalanceAtStart = null;
    _lockedWager = 0;
  }

  final TextEditingController _rouletteBetController =
      TextEditingController(text: '100');
  final TextEditingController _rouletteNumberController =
      TextEditingController(text: '7');

  final TextEditingController _bingoBetController =
      TextEditingController(text: '100');

  final TextEditingController _blackjackBetController =
      TextEditingController(text: '100');

  String _rouletteBetType = 'red';

  bool _loading = false;

  // Ruleta animada
  bool _rouletteSpinning = false;
  int? _rouletteDisplayNumber;
  String? _rouletteDisplayColor;
  CasinoPlayResult? _lastRouletteResult;

  // Bingo animado
  bool _bingoDrawing = false;
  List<int> _visibleBingoDraws = [];
  List<int> _currentBingoCardNumbers = [];
  CasinoPlayResult? _lastBingoResult;
  // Blackjack animado
  BlackjackGameState? _blackjackState;
  int? _blackjackBet;
  CasinoPlayResult? _lastBlackjackResult;
  bool _blackjackForcedWin = false;
  bool _blackjackBetCharged = false;
  bool _blackjackDealing = false;
  bool _blackjackDealerDrawing = false;
  bool _blackjackHoleCardRevealed = false;
  List<String> _visiblePlayerCards = [];
  List<String> _visibleDealerCards = [];

  @override
  void initState() {
    super.initState();

    _tabController = TabController(
      length: 3,
      vsync: this,
    );
    _coinsStream = _economyService.watchCoins(widget.currentProfileId);
    _characterFuture = _characterService.getCharacter(widget.currentProfileId);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _rouletteBetController.dispose();
    _rouletteNumberController.dispose();
    _bingoBetController.dispose();
    _blackjackBetController.dispose();
    super.dispose();
  }

  int _readBet(TextEditingController controller) {
    return int.tryParse(controller.text.trim()) ?? 0;
  }

  Future<RpgCharacterModel?> _getCurrentCharacter() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    return _characterService.getCharacter(widget.currentProfileId);
  }

  String _colorForRouletteNumber(int number) {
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

  Color _rouletteColor(String? color) {
    switch (color) {
      case 'red':
        return Colors.red.shade700;
      case 'black':
        return Colors.black87;
      case 'green':
        return Colors.green.shade700;
      default:
        return Colors.grey.shade700;
    }
  }

  Future<void> _playRoulette() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final bet = _readBet(_rouletteBetController);

    setState(() {
      _loading = true;
      _rouletteSpinning = true;
      _lastRouletteResult = null;
      _rouletteDisplayNumber = null;
      _rouletteDisplayColor = null;
      _lockVisualBalance(bet);
    });

    try {
      final chosenNumber = _rouletteBetType == 'number'
          ? int.tryParse(_rouletteNumberController.text.trim())
          : null;

      final result = await _casinoService.playRoulette(
        userId: widget.currentProfileId,
        bet: bet,
        betType: _rouletteBetType,
        chosenNumber: chosenNumber,
      );

      final finalNumber = (result.data['number'] as num).toInt();
      final finalColor = result.data['color'] as String;

      for (var i = 0; i < 28; i++) {
        if (!mounted) return;

        final isLast = i == 27;
        final number = isLast ? finalNumber : _random.nextInt(37);
        final color = isLast ? finalColor : _colorForRouletteNumber(number);

        setState(() {
          _rouletteDisplayNumber = number;
          _rouletteDisplayColor = color;
        });

        await Future.delayed(
          Duration(milliseconds: 55 + (i * 7)),
        );
      }

      if (!mounted) return;

      setState(() {
        _lastRouletteResult = result;
        _rouletteSpinning = false;
        _releaseVisualBalance();
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _rouletteSpinning = false;
        _releaseVisualBalance();
      });

      _showError(e);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _playBingo() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final bet = _readBet(_bingoBetController);

    setState(() {
      _loading = true;
      _bingoDrawing = true;
      _lastBingoResult = null;
      _visibleBingoDraws = [];
      _currentBingoCardNumbers = [];
      _lockVisualBalance(bet);
    });

    try {
      final result = await _casinoService.playBingo(
        userId: widget.currentProfileId,
        bet: bet,
      );

      final cardNumbersRaw = result.data['cardNumbers'] as List;
      final cardNumbers = cardNumbersRaw
          .map((e) => (e as num).toInt())
          .toList();

      final drawnNumbersRaw = result.data['drawnNumbers'] as List;
      final drawnNumbers = drawnNumbersRaw
          .map((e) => (e as num).toInt())
          .toList();

      if (!mounted) return;

      setState(() {
        _currentBingoCardNumbers = cardNumbers;
      });

      for (final number in drawnNumbers) {
        if (!mounted) return;

        await Future.delayed(const Duration(milliseconds: 450));

        setState(() {
          _visibleBingoDraws.add(number);
        });
      }

      if (!mounted) return;

      setState(() {
        _lastBingoResult = result;
        _bingoDrawing = false;
        _releaseVisualBalance();
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _bingoDrawing = false;
        _releaseVisualBalance();
      });

      _showError(e);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _startBlackjack() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final bet = _readBet(_blackjackBetController);

    if (bet <= 0) {
      _showError('La apuesta debe ser mayor que 0.');
      return;
    }

    setState(() {
      _loading = true;
      _blackjackDealing = true;
      _blackjackDealerDrawing = false;
      _blackjackHoleCardRevealed = false;
      _blackjackForcedWin = false;
      _blackjackBetCharged = false;
      _blackjackBet = null;
      _lastBlackjackResult = null;
      _blackjackState = null;
      _visiblePlayerCards = [];
      _visibleDealerCards = [];
      _lockVisualBalance(bet);
    });

    try {
      await _economyService.spendCoins(
        userId: widget.currentProfileId,
        amount: bet,
        reason: 'casino_blackjack_bet',
      );

      // Registrar inmediatamente el cobro: si falla el consumo del hechizo,
      // no debemos tratar el dinero como si nunca se hubiese descontado.
      _blackjackBetCharged = true;
      _blackjackForcedWin = await _casinoService.consumeGuaranteedWin(widget.currentProfileId);
      final gameState = _blackjackService.startGame();

      setState(() {
        _blackjackBet = bet;
        _blackjackState = gameState;
        _blackjackBetCharged = true;
      });

      final playerIds = gameState.playerHand.cardIds;
      final dealerIds = gameState.dealerHand.cardIds;

      await Future.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      setState(() {
        _visiblePlayerCards.add(playerIds[0]);
      });

      await Future.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      setState(() {
        _visibleDealerCards.add(dealerIds[0]);
      });

      await Future.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      setState(() {
        _visiblePlayerCards.add(playerIds[1]);
      });

      await Future.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      setState(() {
        _visibleDealerCards.add(dealerIds[1]);
        _blackjackDealing = false;
      });

      if (gameState.isFinished) {
        await Future.delayed(const Duration(milliseconds: 450));
        if (!mounted) return;
        setState(() => _blackjackHoleCardRevealed = true);
        await Future.delayed(const Duration(milliseconds: 400));
        await _finishBlackjack(gameState);
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _blackjackDealing = false;
        _releaseVisualBalance();
      });

      _showError(e);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _blackjackHit() async {
    final state = _blackjackState;
    if (state == null || state.isFinished) return;

    final oldCardCount = state.playerHand.cards.length;
    final newState = _blackjackService.hit(state);

    setState(() {
      _loading = true;
      _blackjackState = newState;
    });

    try {
      if (newState.playerHand.cards.length > oldCardCount) {
        final newCardId = newState.playerHand.cards.last.id;

        await Future.delayed(const Duration(milliseconds: 300));

        if (!mounted) return;

        setState(() {
          _visiblePlayerCards.add(newCardId);
        });
      }

      if (newState.isFinished) {
        await Future.delayed(const Duration(milliseconds: 350));
        if (!mounted) return;
        setState(() => _blackjackHoleCardRevealed = true);
        await Future.delayed(const Duration(milliseconds: 350));
        await _finishBlackjack(newState);
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _blackjackStand() async {
    final state = _blackjackState;
    if (state == null || state.isFinished) return;

    setState(() {
      _loading = true;
      _blackjackDealerDrawing = true;
    });

    try {
      final oldDealerCount = state.dealerHand.cards.length;
      final newState = _blackjackService.stand(state);

      setState(() {
        _blackjackState = newState;
      });

      final dealerIds = newState.dealerHand.cardIds;

      // La carta oculta se gira primero; las nuevas cartas llegan después.
      await Future.delayed(const Duration(milliseconds: 400));
      if (!mounted) return;
      setState(() => _blackjackHoleCardRevealed = true);

      for (var i = oldDealerCount; i < dealerIds.length; i++) {
        await Future.delayed(const Duration(milliseconds: 450));

        if (!mounted) return;

        setState(() {
          if (!_visibleDealerCards.contains(dealerIds[i])) {
            _visibleDealerCards.add(dealerIds[i]);
          }
        });
      }

      await Future.delayed(const Duration(milliseconds: 450));

      if (!mounted) return;

      setState(() {
        _blackjackDealerDrawing = false;
      });

      await _finishBlackjack(newState);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _blackjackDealerDrawing = false;
        _releaseVisualBalance();
      });

      _showError(e);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _finishBlackjack(BlackjackGameState finalState) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final bet = _blackjackBet;

    if (bet == null || !_blackjackBetCharged) {
      return;
    }

    setState(() {
      _loading = true;
    });

    try {
      final character = await _getCurrentCharacter();

      if (character == null) {
        throw Exception('No tienes personaje RPG creado.');
      }

      final basePayout = _blackjackForcedWin ? bet*2 :
        _blackjackService.calculateBasePayout(
          bet: bet,
          status: finalState.status,
        );

      final payout = _casinoService.applyBardBonus(
        bet: bet,
        basePayout: basePayout,
        character: character,
      );

      if (payout > 0) {
        await _economyService.addCoins(
          userId: widget.currentProfileId,
          amount: payout,
          reason: 'casino_blackjack_payout',
        );
      }

      final result = CasinoPlayResult(
        game: 'blackjack',
        result: _blackjackForcedWin ? 'playerWin' : finalState.status.name,
        bet: bet,
        payout: payout,
        profit: payout - bet,
        data: {
          'playerCards': finalState.playerHand.cardIds,
          'dealerCards': finalState.dealerHand.cardIds,
          'playerValue': finalState.playerHand.value,
          'dealerValue': finalState.dealerHand.value,
          'status': _blackjackForcedWin ? 'playerWin' : finalState.status.name,
          'magicGuaranteed': _blackjackForcedWin,
        },
      );

      await _logBlackjackResult(
        userId: widget.currentProfileId,
        result: result,
      );

      if (!mounted) return;

      setState(() {
        _lastBlackjackResult = result;
        _blackjackBetCharged = false;
        _blackjackForcedWin = false;
        _blackjackDealing = false;
        _blackjackDealerDrawing = false;
        _releaseVisualBalance();
      });
    } catch (e) {
      if (!mounted) return;
      setState(_releaseVisualBalance);
      _showError(e);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _logBlackjackResult({
    required String userId,
    required CasinoPlayResult result,
  }) async {
    await _casinoService.logExternalCasinoPlay(
      userId: userId,
      result: result,
    );
  }

  void _showError(Object error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Error: $error'),
      ),
    );
  }

  Widget _buildCasinoHeader({
    required int coins,
    required RpgCharacterModel? character,
    required bool settlementPending,
  }) {
    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            const Icon(Icons.casino, size: 38),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Casino',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text('Monedas: $coins'),
                  if (settlementPending)
                    const Text(
                      'Apuesta en curso · premio oculto hasta el resultado',
                      style: TextStyle(fontSize: 11, color: Colors.amber),
                    ),
                  if (character?.characterClass == CharacterClass.bard)
                    Text(
                      'Bonus Bardo: +${((character?.bardCasinoBonus ?? 0) * 100).toStringAsFixed(0)}% sobre beneficio',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBetField({
    required TextEditingController controller,
    required String label,
  }) {
    return TextField(
      controller: controller,
      enabled: !_loading,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    );
  }

  Widget _buildRouletteVisual() {
    final number = _rouletteDisplayNumber;

    if (number == null) {
      return const SizedBox.shrink();
    }

    final color = _rouletteColor(_rouletteDisplayColor);

    return Column(
      children: [
        AnimatedRotation(
          turns: _rouletteSpinning ? 4 : 0,
          duration: const Duration(seconds: 2),
          child: Container(
            width: 150,
            height: 150,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              border: Border.all(
                color: Colors.amber.shade700,
                width: 5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.25),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              '$number',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 44,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          _rouletteSpinning ? 'Girando...' : 'Resultado final',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildRouletteTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildBetField(
          controller: _rouletteBetController,
          label: 'Apuesta',
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _rouletteBetType,
          decoration: const InputDecoration(
            labelText: 'Tipo de apuesta',
            border: OutlineInputBorder(),
          ),
          items: const [
            DropdownMenuItem(value: 'red', child: Text('Rojo x2')),
            DropdownMenuItem(value: 'black', child: Text('Negro x2')),
            DropdownMenuItem(value: 'even', child: Text('Par x2')),
            DropdownMenuItem(value: 'odd', child: Text('Impar x2')),
            DropdownMenuItem(value: 'number', child: Text('Número exacto x35')),
          ],
          onChanged: _loading
              ? null
              : (value) {
                  if (value == null) return;

                  setState(() {
                    _rouletteBetType = value;
                  });
                },
        ),
        if (_rouletteBetType == 'number') ...[
          const SizedBox(height: 12),
          TextField(
            controller: _rouletteNumberController,
            enabled: !_loading,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Número elegido 0-36',
              border: OutlineInputBorder(),
            ),
          ),
        ],
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: _loading ? null : _playRoulette,
          icon: const Icon(Icons.circle),
          label: Text(_rouletteSpinning ? 'Girando...' : 'Girar ruleta'),
        ),
        const SizedBox(height: 22),
        _buildRouletteVisual(),
        const SizedBox(height: 16),
        if (_lastRouletteResult != null)
          _CasinoResultCard(result: _lastRouletteResult!),
      ],
    );
  }

  Widget _buildBingoTab() {
  final result = _lastBingoResult;
  final cardNumbers = result?.data['cardNumbers'];
  final drawnNumbers = result?.data['drawnNumbers'];

  final finalCardNumbers = cardNumbers is List
      ? cardNumbers.map((e) => (e as num).toInt()).toList()
      : <int>[];

  final finalDrawnNumbers = drawnNumbers is List
      ? drawnNumbers.map((e) => (e as num).toInt()).toList()
      : <int>[];

  final cardNumbersToShow = _bingoDrawing
      ? _currentBingoCardNumbers
      : finalCardNumbers;

  final drawnToShow = _bingoDrawing
      ? _visibleBingoDraws
      : finalDrawnNumbers;

  return ListView(
    padding: const EdgeInsets.all(16),
    children: [
      _buildBetField(
        controller: _bingoBetController,
        label: 'Apuesta',
      ),
      const SizedBox(height: 12),
      const Text(
        'Mini bingo: cartón 3x3 con números del 1 al 30. '
        'Se sacan 12 bolas. Línea paga x2, bingo paga x10.',
      ),
      const SizedBox(height: 16),
      ElevatedButton.icon(
        onPressed: _loading ? null : _playBingo,
        icon: const Icon(Icons.grid_3x3),
        label: Text(_bingoDrawing ? 'Sacando bolas...' : 'Jugar bingo'),
      ),
      const SizedBox(height: 16),

      if (_bingoDrawing && _visibleBingoDraws.isEmpty)
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Preparando cartón...',
              textAlign: TextAlign.center,
            ),
          ),
        ),

      if (_visibleBingoDraws.isNotEmpty) ...[
        Center(
          child: CircleAvatar(
            radius: 42,
            backgroundColor: Colors.amber.shade700,
            child: Text(
              _visibleBingoDraws.last.toString(),
              style: const TextStyle(
                fontSize: 32,
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],

      if (cardNumbersToShow.isNotEmpty)
        _BingoBoard(
          cardNumbers: cardNumbersToShow,
          drawnNumbers: drawnToShow,
        ),

      const SizedBox(height: 16),

      if (result != null && !_bingoDrawing)
        _CasinoResultCard(result: result),
    ],
  );
}

  Widget _buildBlackjackTab() {
    final state = _blackjackState;
    final result = _lastBlackjackResult;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildBetField(
          controller: _blackjackBetController,
          label: 'Apuesta',
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: _loading || (state != null && !state.isFinished)
              ? null
              : _startBlackjack,
          icon: const Icon(Icons.style),
          label: Text(_blackjackDealing ? 'Repartiendo...' : 'Nueva partida'),
        ),
        const SizedBox(height: 16),
        if (state != null)
          _BlackjackBoard(
            state: state,
            visiblePlayerCards: _visiblePlayerCards,
            visibleDealerCards: _visibleDealerCards,
            dealing: _blackjackDealing,
            dealerDrawing: _blackjackDealerDrawing,
            holeCardRevealed: _blackjackHoleCardRevealed,
          ),
        if (state != null && !state.isFinished && !_blackjackDealing) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: _loading ? null : _blackjackHit,
                  child: const Text('Pedir carta'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: _loading ? null : _blackjackStand,
                  child: const Text('Plantarse'),
                ),
              ),
            ],
          ),
        ],
        if (state != null && state.isFinished && result != null) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                _blackjackForcedWin || result.data['magicGuaranteed'] == true
                    ? 'Victoria con Dado trucado'
                    : _blackjackService.statusText(state.status),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (result != null) _CasinoResultCard(result: result),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Scaffold(
        body: Center(
          child: Text('Debes iniciar sesión.'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Casino'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Ruleta'),
            Tab(text: 'Blackjack'),
            Tab(text: 'Bingo'),
          ],
        ),
      ),
      body: FutureBuilder<RpgCharacterModel?>(
        future: _characterFuture,
        builder: (context, characterSnapshot) {
          final character = characterSnapshot.data;

          return StreamBuilder<int>(
            stream: _coinsStream,
            builder: (context, coinsSnapshot) {
              final coins = coinsSnapshot.data ?? _latestCoins ?? 0;
              _latestCoins = coins;
              final held = _lockedBalanceAtStart;
              // Durante el reparto, la ruleta o el bingo, no mostrar el
              // pago recibido aunque Firestore ya lo haya confirmado.
              final displayCoins = held == null
                  ? coins
                  : max(0, held - _lockedWager);

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: _buildCasinoHeader(
                      coins: displayCoins,
                      character: character,
                      settlementPending: held != null,
                    ),
                  ),
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildRouletteTab(),
                        _buildBlackjackTab(),
                        _buildBingoTab(),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _CasinoResultCard extends StatelessWidget {
  final CasinoPlayResult result;

  const _CasinoResultCard({
    required this.result,
  });

  @override
  Widget build(BuildContext context) {
    String title;

    if (result.profit > 0) {
      title = 'Has ganado';
    } else if (result.profit == 0) {
      title = 'Empate';
    } else {
      title = 'Has perdido';
    }

    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text('Juego: ${result.game}'),
            Text('Resultado: ${result.result}'),
            Text('Apuesta: ${result.bet}'),
            Text('Pago recibido: ${result.payout}'),
            Text('Beneficio neto: ${result.profit}'),
          ],
        ),
      ),
    );
  }
}

class _BingoBoard extends StatelessWidget {
  final List<int> cardNumbers;
  final List<int> drawnNumbers;

  const _BingoBoard({
    required this.cardNumbers,
    required this.drawnNumbers,
  });

  @override
  Widget build(BuildContext context) {
    if (cardNumbers.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      children: [
        const Text(
          'Cartón',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cardNumbers.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
          ),
          itemBuilder: (context, index) {
            final number = cardNumbers[index];
            final marked = drawnNumbers.contains(number);

            return AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: marked ? Colors.amber.shade200 : Colors.grey.shade200,
                border: Border.all(
                  color: marked ? Colors.amber.shade800 : Colors.grey.shade400,
                  width: marked ? 2 : 1,
                ),
              ),
              child: Text(
                number.toString(),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        const Text(
          'Números sacados',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final number in drawnNumbers)
              Chip(
                label: Text(number.toString()),
              ),
          ],
        ),
      ],
    );
  }
}

class _BlackjackBoard extends StatelessWidget {
  final BlackjackGameState state;
  final List<String> visiblePlayerCards;
  final List<String> visibleDealerCards;
  final bool dealing;
  final bool dealerDrawing;
  final bool holeCardRevealed;

  const _BlackjackBoard({
    required this.state,
    required this.visiblePlayerCards,
    required this.visibleDealerCards,
    required this.dealing,
    required this.dealerDrawing,
    required this.holeCardRevealed,
  });

  @override
  Widget build(BuildContext context) {
    // Nunca usar state.*Hand como alternativa: contiene las cartas que
    // todavía no se han repartido y las revela antes de la animación.
    final dealerCards = visibleDealerCards;
    final playerCards = visiblePlayerCards;
    final completeDealerHand = dealerCards.length == state.dealerHand.cards.length;
    final completePlayerHand = playerCards.length == state.playerHand.cards.length;
    final dealerValueVisible = holeCardRevealed &&
        completeDealerHand && !dealerDrawing && !dealing;
    final playerValueVisible = completePlayerHand && !dealing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          dealerValueVisible
              ? 'Crupier: ${state.dealerHand.value}'
              : 'Crupier: ?',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        if (dealerDrawing)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('El crupier está robando cartas...'),
          ),
        const SizedBox(height: 8),
        SizedBox(
          height: 115,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: dealerCards.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final hidden = index == 1 && !holeCardRevealed;
              return _CasinoDealtCard(
                key: ValueKey('dealer-${dealerCards[index]}-$index'),
                cardId: dealerCards[index],
                faceUp: !hidden,
                fromLeft: false,
              );
            },
          ),
        ),
        const SizedBox(height: 20),
        Text(
          playerValueVisible
              ? 'Tú: ${state.playerHand.value}'
              : 'Tú: ...',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 115,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: playerCards.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              return _CasinoDealtCard(
                key: ValueKey('player-${playerCards[index]}-$index'),
                cardId: playerCards[index],
                faceUp: true,
                fromLeft: true,
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Animación individual al entrar una carta al tapete.
/// No necesita assets ni paquetes adicionales y mantiene PokerCardView.
class _CasinoDealtCard extends StatelessWidget {
  final String cardId;
  final bool faceUp;
  final bool fromLeft;

  const _CasinoDealtCard({
    super.key,
    required this.cardId,
    required this.faceUp,
    required this.fromLeft,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        return Opacity(
          opacity: t.clamp(0.0, 1.0).toDouble(),
          child: Transform.translate(
            offset: Offset((1 - t) * (fromLeft ? -42 : 42), (1 - t) * -20),
            child: Transform.scale(
              scale: 0.86 + t * 0.14,
              child: child,
            ),
          ),
        );
      },
      child: SizedBox(
        width: 78,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(scale: animation, child: child),
          ),
          child: KeyedSubtree(
            key: ValueKey('$cardId-$faceUp'),
            child: PokerCardView(
              faceUp: faceUp,
              cardId: cardId,
            ),
          ),
        ),
      ),
    );
  }
}
