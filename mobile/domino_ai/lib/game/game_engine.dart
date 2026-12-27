import 'dart:math';

import 'domino_board.dart';
import 'domino_tile.dart';
import 'player.dart';

/// A legal move: a tile from the player's hand and the side to play it on.
class LegalMove {
  const LegalMove(this.tile, this.side);

  final DominoTile tile;

  /// "Left" or "Right".
  final String side;

  @override
  String toString() => '($tile, $side)';
}

/// What the AI is allowed to see: its own hand + public information.
///
/// The opponent's tiles are never part of this state (imperfect information),
/// matching `Game_Engine.get_ai_game_state()` in the Python reference.
class AiGameState {
  const AiGameState({
    required this.board,
    required this.leftEnd,
    required this.rightEnd,
    required this.aiHand,
    required this.opponentHandSize,
    required this.boneyardSize,
    required this.legalMoves,
    this.currentPlayer = 'AI',
    this.gameOver = false,
    this.winner,
  });

  final List<DominoTile> board;
  final int? leftEnd;
  final int? rightEnd;
  final List<DominoTile> aiHand;
  final int opponentHandSize;
  final int boneyardSize;
  final List<LegalMove> legalMoves;
  final String currentPlayer;
  final bool gameOver;
  final String? winner;

  Set<String> get keys => const {
    'board',
    'left_end',
    'right_end',
    'ai_hand',
    'opponent_hand_size',
    'boneyard_size',
    'legal_moves',
    'current_player',
    'game_over',
    'winner',
  };
}

/// Game engine: board, deck/boneyard, players and the rules of one round.
///
/// Conventions (same as the Python reference):
/// - Tiles are [DominoTile] objects everywhere (hands, board, boneyard).
/// - Side names are "Left" / "Right"; input is normalised, so "left"/"right"
///   are accepted too.
/// - [getLegalMoves] returns (tile, side) pairs.
/// - [getValidSides] returns lower-case side names for the UI.
/// - Playing a tile or passing switches the turn, drawing does not.
/// - The engine does not manage match scores - [GameManager] does.
class GameEngine {
  GameEngine(
    List<Player> players,
    this.gameMode, {
    this.totalScoreOfGame = 0,
    this.forcedOpener,
    Random? random,
    DominoDeck? deck,
  }) : player1 = players[0],
       player2 = players[1],
       deck = deck ?? DominoDeck(random: random);

  /// 1: Player vs Player, 2: Player vs AI.
  final int gameMode;
  int totalScoreOfGame;

  /// Winner of the previous round, or null for the classic opening rule.
  final Player? forcedOpener;

  final Player player1;
  final Player player2;

  int scorePlayer1 = 0;
  int scorePlayer2 = 0;

  final DominoBoard board = DominoBoard();
  final DominoDeck deck;

  Player? currentPlayer;
  Player? opener;
  bool roundOver = false;
  Player? winner;

  // ---------------------------------------------------------- lifecycle
  void startGame() {
    if (!board.isEmpty) {
      // The Game is Already Started (Python prints and returns).
      return;
    }

    // Deal 7 + 7 tiles; the remaining 14 stay in the deck (boneyard).
    while (true) {
      deck.generate();
      deck.shuffle();

      player1.hand = deck.tiles.sublist(0, 7);
      player2.hand = deck.tiles.sublist(7, 14);

      if (checkInitialDistribution()) break;
    }

    deck.tiles = deck.tiles.sublist(14);

    late Player openingPlayer;
    late DominoTile opening;

    if (identical(forcedOpener, player1) || identical(forcedOpener, player2)) {
      // The winner of the previous round opens; they play their own best
      // tile (highest double, else the heaviest tile).
      openingPlayer = forcedOpener!;
      opening = _openingTile(openingPlayer);
    } else {
      // First game of the match: the owner of the highest double opens;
      // with no double at all, the heaviest tile opens (house rule).
      final double1 = _highestDouble(player1);
      final double2 = _highestDouble(player2);
      if (double1 != null || double2 != null) {
        if (double1 != null &&
            (double2 == null || double1.points > double2.points)) {
          openingPlayer = player1;
          opening = double1;
        } else {
          openingPlayer = player2;
          opening = double2!;
        }
      } else {
        final best1 = _heaviest(player1);
        final best2 = _heaviest(player2);
        if (best1.points >= best2.points) {
          openingPlayer = player1;
          opening = best1;
        } else {
          openingPlayer = player2;
          opening = best2;
        }
      }
    }

    board.addFirstTile(opening);
    openingPlayer.removeTile(opening);
    opener = openingPlayer;
    currentPlayer = otherPlayer(openingPlayer);
    roundOver = false;
    winner = null;
  }

  DominoTile? _highestDouble(Player player) {
    DominoTile? best;
    for (final tile in player.hand) {
      if (!tile.isDouble) continue;
      if (best == null || tile.points > best.points) best = tile;
    }
    return best;
  }

  /// The tile a forced opener plays: their highest double, else heaviest.
  DominoTile _openingTile(Player player) {
    final double = _highestDouble(player);
    if (double != null) return double;
    return _heaviest(player);
  }

  DominoTile _heaviest(Player player) {
    var best = player.hand.first;
    for (final tile in player.hand.skip(1)) {
      if (tile.points > best.points) best = tile;
    }
    return best;
  }

  Player otherPlayer(Player player) =>
      identical(player, player1) ? player2 : player1;

  /// Reject deals where one number appears more than 5 times in a hand.
  bool checkInitialDistribution() {
    for (final player in [player1, player2]) {
      final suitCount = List<int>.filled(7, 0);
      for (final tile in player.hand) {
        suitCount[tile.left] += 1;
        if (tile.left != tile.right) suitCount[tile.right] += 1;
      }
      if (suitCount.reduce(max) > 5) return false;
    }
    return true;
  }

  // ------------------------------------------------------- moves & turns
  static String _normalizeSide(String side) {
    if (side.isEmpty) return side;
    return side[0].toUpperCase() + side.substring(1).toLowerCase();
  }

  /// All legal moves for [player] as (tile, "Left"|"Right") pairs.
  List<LegalMove> getLegalMoves(Player player) {
    final moves = <LegalMove>[];
    final leftValue = board.getLeftEnd();
    final rightValue = board.getRightEnd();
    for (final tile in player.hand) {
      if (leftValue != null && tile.matches(leftValue)) {
        moves.add(LegalMove(tile, 'Left'));
      }
      if (rightValue != null && tile.matches(rightValue)) {
        moves.add(LegalMove(tile, 'Right'));
      }
    }
    return moves;
  }

  /// Lower-case side names for the UI: [], ["left"], ["right"] or both.
  List<String> getValidSides(DominoTile tile) {
    final sides = <String>[];
    final leftValue = board.getLeftEnd();
    final rightValue = board.getRightEnd();
    if (leftValue != null && tile.matches(leftValue)) sides.add('left');
    if (rightValue != null && tile.matches(rightValue)) sides.add('right');
    return sides;
  }

  bool isValidMove(DominoTile tile, String side) {
    final normalized = _normalizeSide(side);
    if (normalized == 'Center') return board.isEmpty;
    if (normalized == 'Left') {
      final leftValue = board.getLeftEnd();
      return leftValue != null && tile.matches(leftValue);
    }
    if (normalized == 'Right') {
      final rightValue = board.getRightEnd();
      return rightValue != null && tile.matches(rightValue);
    }
    return false;
  }

  /// Play [tile] on [side]. Returns false (state untouched) if illegal.
  bool makeMove(Player player, DominoTile tile, String side) {
    final normalized = _normalizeSide(side);
    if (!player.hasTile(tile)) return false;
    if (!isValidMove(tile, normalized)) return false;
    if (normalized == 'Center') {
      if (!board.isEmpty) return false;
      board.addFirstTile(tile);
    } else if (normalized == 'Left') {
      board.placeLeft(tile);
    } else if (normalized == 'Right') {
      board.placeRight(tile);
    } else {
      return false;
    }

    player.removeTile(tile);

    if (player.hasEmptyHand) {
      roundOver = true;
      winner = player;
    } else {
      currentPlayer = otherPlayer(player);
    }
    return true;
  }

  /// Take one tile from the boneyard into [player]'s hand.
  /// Drawing does not change whose turn it is.
  DominoTile? drawTile(Player player) {
    final tile = deck.draw();
    if (tile == null) return null;
    player.addTile(tile);
    return tile;
  }

  /// True while the boneyard still has tiles.
  bool canDraw(Player player) => !deck.isEmpty;

  /// Pass: only legal with no matching tile and an empty boneyard.
  bool passTurn(Player player) {
    if (getLegalMoves(player).isNotEmpty) return false;
    if (canDraw(player)) return false;
    currentPlayer = otherPlayer(player);
    return true;
  }

  // -------------------------------------------------------- end of round
  bool checkBlockedGame() =>
      deck.isEmpty &&
      getLegalMoves(player1).isEmpty &&
      getLegalMoves(player2).isEmpty;

  /// Pure detection: empty hand wins, else blocked game -> lower points.
  Player? getWinner() {
    if (player1.hasEmptyHand) return player1;
    if (player2.hasEmptyHand) return player2;
    if (checkBlockedGame()) {
      final points1 = player1.totalPoints;
      final points2 = player2.totalPoints;
      if (points1 < points2) return player1;
      if (points2 < points1) return player2;
    }
    return null;
  }

  /// Backward-compatible alias: same as [getWinner].
  Player? checkWinner() => getWinner();

  /// The round is over when someone emptied a hand OR the game is blocked.
  /// The blocked check also covers the equal-points tie (winner == null).
  bool isRoundOver() =>
      roundOver || checkWinner() != null || checkBlockedGame();

  Player? getCurrentPlayer() => currentPlayer;

  /// Match-level target score. 0 means single rounds -> never over here.
  bool isGameOver() {
    if (totalScoreOfGame <= 0) return false;
    return scorePlayer1 >= totalScoreOfGame || scorePlayer2 >= totalScoreOfGame;
  }

  /// What the AI is allowed to see: its own hand + public information.
  /// The opponent's tiles are never included.
  AiGameState getAiGameState() {
    final currentWinner = getWinner();
    return AiGameState(
      board: board.getTiles(),
      leftEnd: board.getLeftEnd(),
      rightEnd: board.getRightEnd(),
      aiHand: player2.getHand(),
      opponentHandSize: player1.handSize,
      boneyardSize: deck.remainingCount,
      legalMoves: getLegalMoves(player2),
      currentPlayer: 'AI',
      gameOver: isRoundOver(),
      winner: currentWinner?.name,
    );
  }
}
