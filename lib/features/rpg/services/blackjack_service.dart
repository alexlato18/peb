import 'dart:math';

import 'package:peb/poker/models/playing_card.dart';

class BlackjackHand {
  final List<PlayingCard> cards;

  const BlackjackHand({
    required this.cards,
  });

  int get value {
    var total = 0;
    var aces = 0;

    for (final card in cards) {
      if (card.rank >= 11 && card.rank <= 13) {
        total += 10;
      } else if (card.rank == 14) {
        total += 11;
        aces++;
      } else {
        total += card.rank;
      }
    }

    while (total > 21 && aces > 0) {
      total -= 10;
      aces--;
    }

    return total;
  }

  bool get isBust => value > 21;

  bool get isBlackjack {
    return cards.length == 2 && value == 21;
  }

  BlackjackHand addCard(PlayingCard card) {
    return BlackjackHand(
      cards: [...cards, card],
    );
  }

  List<String> get cardIds {
    return cards.map((card) => card.id).toList();
  }
}

enum BlackjackGameStatus {
  playing,
  playerBust,
  dealerBust,
  playerWin,
  dealerWin,
  push,
  playerBlackjack,
}

class BlackjackGameState {
  final List<PlayingCard> deck;
  final BlackjackHand playerHand;
  final BlackjackHand dealerHand;
  final BlackjackGameStatus status;
  final bool dealerHidden;

  const BlackjackGameState({
    required this.deck,
    required this.playerHand,
    required this.dealerHand,
    required this.status,
    required this.dealerHidden,
  });

  bool get isFinished {
    return status != BlackjackGameStatus.playing;
  }

  BlackjackGameState copyWith({
    List<PlayingCard>? deck,
    BlackjackHand? playerHand,
    BlackjackHand? dealerHand,
    BlackjackGameStatus? status,
    bool? dealerHidden,
  }) {
    return BlackjackGameState(
      deck: deck ?? this.deck,
      playerHand: playerHand ?? this.playerHand,
      dealerHand: dealerHand ?? this.dealerHand,
      status: status ?? this.status,
      dealerHidden: dealerHidden ?? this.dealerHidden,
    );
  }
}

class BlackjackService {
  final Random _random;

  BlackjackService({
    Random? random,
  }) : _random = random ?? Random();

  BlackjackGameState startGame() {
    final deck = _createDeck()..shuffle(_random);

    final playerCards = [
      deck.removeLast(),
      deck.removeLast(),
    ];

    final dealerCards = [
      deck.removeLast(),
      deck.removeLast(),
    ];

    final playerHand = BlackjackHand(cards: playerCards);
    final dealerHand = BlackjackHand(cards: dealerCards);

    final initialStatus = _resolveInitialStatus(
      playerHand: playerHand,
      dealerHand: dealerHand,
    );

    return BlackjackGameState(
      deck: deck,
      playerHand: playerHand,
      dealerHand: dealerHand,
      status: initialStatus,
      dealerHidden: initialStatus == BlackjackGameStatus.playing,
    );
  }

  BlackjackGameState hit(BlackjackGameState state) {
    if (state.isFinished) return state;

    final deck = [...state.deck];

    if (deck.isEmpty) {
      return state;
    }

    final newCard = deck.removeLast();

    final newPlayerHand = state.playerHand.addCard(newCard);

    if (newPlayerHand.isBust) {
      return state.copyWith(
        deck: deck,
        playerHand: newPlayerHand,
        status: BlackjackGameStatus.playerBust,
        dealerHidden: false,
      );
    }

    return state.copyWith(
      deck: deck,
      playerHand: newPlayerHand,
    );
  }

  BlackjackGameState stand(BlackjackGameState state) {
    if (state.isFinished) return state;

    final deck = [...state.deck];
    var dealerHand = state.dealerHand;

    while (dealerHand.value < 17 && deck.isNotEmpty) {
      dealerHand = dealerHand.addCard(deck.removeLast());
    }

    final status = _resolveFinalStatus(
      playerHand: state.playerHand,
      dealerHand: dealerHand,
    );

    return state.copyWith(
      deck: deck,
      dealerHand: dealerHand,
      status: status,
      dealerHidden: false,
    );
  }

  BlackjackGameStatus _resolveInitialStatus({
    required BlackjackHand playerHand,
    required BlackjackHand dealerHand,
  }) {
    final playerBlackjack = playerHand.isBlackjack;
    final dealerBlackjack = dealerHand.isBlackjack;

    if (playerBlackjack && dealerBlackjack) {
      return BlackjackGameStatus.push;
    }

    if (playerBlackjack) {
      return BlackjackGameStatus.playerBlackjack;
    }

    if (dealerBlackjack) {
      return BlackjackGameStatus.dealerWin;
    }

    return BlackjackGameStatus.playing;
  }

  BlackjackGameStatus _resolveFinalStatus({
    required BlackjackHand playerHand,
    required BlackjackHand dealerHand,
  }) {
    if (playerHand.isBust) {
      return BlackjackGameStatus.playerBust;
    }

    if (dealerHand.isBust) {
      return BlackjackGameStatus.dealerBust;
    }

    if (playerHand.value > dealerHand.value) {
      return BlackjackGameStatus.playerWin;
    }

    if (playerHand.value < dealerHand.value) {
      return BlackjackGameStatus.dealerWin;
    }

    return BlackjackGameStatus.push;
  }

  int calculateBasePayout({
    required int bet,
    required BlackjackGameStatus status,
  }) {
    switch (status) {
      case BlackjackGameStatus.playerBlackjack:
        return (bet * 2.5).round();

      case BlackjackGameStatus.playerWin:
      case BlackjackGameStatus.dealerBust:
        return bet * 2;

      case BlackjackGameStatus.push:
        return bet;

      case BlackjackGameStatus.dealerWin:
      case BlackjackGameStatus.playerBust:
      case BlackjackGameStatus.playing:
        return 0;
    }
  }

  String statusText(BlackjackGameStatus status) {
    switch (status) {
      case BlackjackGameStatus.playing:
        return 'Jugando';

      case BlackjackGameStatus.playerBust:
        return 'Te pasaste de 21';

      case BlackjackGameStatus.dealerBust:
        return 'El crupier se pasó';

      case BlackjackGameStatus.playerWin:
        return 'Has ganado';

      case BlackjackGameStatus.dealerWin:
        return 'Gana el crupier';

      case BlackjackGameStatus.push:
        return 'Empate';

      case BlackjackGameStatus.playerBlackjack:
        return 'Blackjack';
    }
  }

  List<PlayingCard> _createDeck() {
    final cards = <PlayingCard>[];

    for (final suit in Suit.values) {
      for (var rank = 2; rank <= 14; rank++) {
        cards.add(
          PlayingCard(rank, suit),
        );
      }
    }

    return cards;
  }
}