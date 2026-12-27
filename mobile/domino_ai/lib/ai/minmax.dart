import 'dart:math';

import '../game/domino_tile.dart';
import '../game/game_engine.dart';
import 'heuristic.dart';

const double winScore = 10000;

/// A simulated search state (same fields as the Python dict).
class SimState {
  SimState({
    required this.board,
    required this.leftEnd,
    required this.rightEnd,
    required this.aiHand,
    required this.oppHand,
    required this.currentPlayer,
    required this.gameOver,
    required this.winner,
  });

  final List<DominoTile> board;
  int? leftEnd;
  int? rightEnd;
  List<DominoTile> aiHand;
  List<DominoTile> oppHand;
  String currentPlayer;
  bool gameOver;
  String? winner;

  SimState shallowCopy() => SimState(
    board: List<DominoTile>.of(board),
    leftEnd: leftEnd,
    rightEnd: rightEnd,
    aiHand: List<DominoTile>.of(aiHand),
    oppHand: List<DominoTile>.of(oppHand),
    currentPlayer: currentPlayer,
    gameOver: gameOver,
    winner: winner,
  );
}

/// Produces [count] sampled opponent tiles from [unseen].
typedef OpponentSampler = List<DominoTile> Function(
  List<DominoTile> unseen,
  int count,
);

/// Minimax with Alpha-Beta pruning for the Domino AI (Hard difficulty).
///
/// Imperfect information: the opponent's real hand is never read. The search
/// models the unknown hand by sampling plausible hands from the tiles the AI
/// cannot see (opponent hand + boneyard) and averages scores over the samples.
class MinMax {
  MinMax(
    this.heuristic, {
    this.depth = 3,
    this.samples = 3,
    this.timeLimit = 1.0,
    Random? random,
  }) : _random = random ?? Random();

  final DominoHeuristic heuristic;
  final int depth;
  final int samples;
  final double timeLimit;
  final Random _random;
  int nodes = 0;

  // ------------------------------------------------------------------ api
  /// Return the best (tile, side) move, or null when there is none.
  LegalMove? getBestMove(
    AiGameState gameState, [
    List<LegalMove>? legalMoves,
    OpponentSampler? sampler,
  ]) {
    final moves = legalMoves ?? gameState.legalMoves;
    if (moves.isEmpty) return null;
    if (moves.length == 1) return moves[0];

    nodes = 0;
    final unseen = unseenTiles(gameState);
    final opponentSize = min(gameState.opponentHandSize, unseen.length);

    final totals = [for (final move in moves) _MoveTotal(move)];
    final stopwatch = Stopwatch()..start();
    final sampleOpponent = sampler ?? _defaultSample;

    for (var sampleIndex = 0; sampleIndex < samples; sampleIndex++) {
      if (stopwatch.elapsedMicroseconds / 1000000.0 > timeLimit) break;
      final oppHand = opponentSize > 0
          ? sampleOpponent(unseen, opponentSize)
          : <DominoTile>[];
      final state = rootState(gameState, oppHand);
      for (final entry in totals) {
        final nextState = simulateMove(state, entry.move);
        entry.score += alphaBetaPruning(nextState, depth - 1);
        entry.used += 1;
      }
    }

    LegalMove? bestMove;
    var bestScore = double.negativeInfinity;
    for (final entry in totals) {
      if (entry.used == 0) continue;
      final average = entry.score / entry.used;
      if (average > bestScore) {
        bestMove = entry.move;
        bestScore = average;
      }
    }

    // Time budget exhausted before any sample.
    return bestMove ?? moves[0];
  }

  List<DominoTile> _defaultSample(List<DominoTile> unseen, int count) {
    // Partial Fisher-Yates: equivalent to random.sample(unseen, count).
    final pool = List<DominoTile>.of(unseen);
    final n = pool.length;
    for (var i = 0; i < count && i < n; i++) {
      final j = i + _random.nextInt(n - i);
      final tmp = pool[i];
      pool[i] = pool[j];
      pool[j] = tmp;
    }
    return pool.sublist(0, min(count, n));
  }

  // ------------------------------------------------------------ modelling
  /// Tiles the AI cannot see: everything not on the board and not in its
  /// own hand (i.e. opponent hand + boneyard).
  List<DominoTile> unseenTiles(AiGameState gameState) {
    final seen = <DominoTile>[...gameState.board, ...gameState.aiHand];
    final unseen = <DominoTile>[];
    for (var left = 0; left < 7; left++) {
      for (var right = left; right < 7; right++) {
        final tile = DominoTile(left, right);
        if (!seen.contains(tile)) unseen.add(tile);
      }
    }
    return unseen;
  }

  SimState rootState(AiGameState gameState, List<DominoTile> oppHand) {
    return SimState(
      board: List<DominoTile>.of(gameState.board),
      leftEnd: gameState.leftEnd,
      rightEnd: gameState.rightEnd,
      aiHand: List<DominoTile>.of(gameState.aiHand),
      oppHand: List<DominoTile>.of(oppHand),
      currentPlayer: 'AI',
      gameOver: false,
      winner: null,
    );
  }

  /// Apply [move] on a copied state; the original is never modified.
  SimState simulateMove(SimState gameState, LegalMove move) {
    final tile = move.tile;
    final side = move.side;

    final newState = gameState.shallowCopy();
    final currentPlayer = gameState.currentPlayer;
    final hand = currentPlayer == 'AI' ? newState.aiHand : newState.oppHand;

    final leftEnd = gameState.leftEnd;
    final rightEnd = gameState.rightEnd;

    if (side == 'Left') {
      newState.leftEnd = tile.left == leftEnd ? tile.right : tile.left;
    } else if (side == 'Right') {
      newState.rightEnd = tile.left == rightEnd ? tile.right : tile.left;
    }

    final index = hand.indexOf(tile);
    if (index >= 0) hand.removeAt(index);

    if (hand.isEmpty) {
      newState.gameOver = true;
      newState.winner = currentPlayer;
    }

    newState.currentPlayer = currentPlayer == 'AI' ? 'OPP' : 'AI';
    return newState;
  }

  List<LegalMove> _legalMoves(
    List<DominoTile> hand,
    int? leftEnd,
    int? rightEnd,
  ) {
    final moves = <LegalMove>[];
    for (final tile in hand) {
      if (leftEnd != null && tile.matches(leftEnd)) {
        moves.add(LegalMove(tile, 'Left'));
      }
      if (rightEnd != null && tile.matches(rightEnd)) {
        moves.add(LegalMove(tile, 'Right'));
      }
    }
    return moves;
  }

  // -------------------------------------------------------------- search
  double alphaBetaPruning(
    SimState gameState,
    int depth, [
    double alpha = double.negativeInfinity,
    double beta = double.infinity,
  ]) {
    nodes += 1;

    if (gameState.gameOver) {
      if (gameState.winner == 'AI') return winScore;
      if (gameState.winner == 'OPP') return -winScore;
      return 0;
    }
    if (depth == 0) return evaluateState(gameState);

    final current = gameState.currentPlayer;
    final hand = current == 'AI' ? gameState.aiHand : gameState.oppHand;
    final moves = _legalMoves(hand, gameState.leftEnd, gameState.rightEnd);

    if (moves.isEmpty) {
      // Simulated player cannot move and cannot draw: pass.
      final next = gameState.shallowCopy();
      next.currentPlayer = current == 'AI' ? 'OPP' : 'AI';
      return alphaBetaPruning(next, depth - 1, alpha, beta);
    }

    if (current == 'AI') {
      var value = double.negativeInfinity;
      for (final move in moves) {
        final score = alphaBetaPruning(
          simulateMove(gameState, move),
          depth - 1,
          alpha,
          beta,
        );
        value = max(value, score);
        alpha = max(alpha, value);
        if (beta <= alpha) break;
      }
      return value;
    }

    var value = double.infinity;
    for (final move in moves) {
      final score = alphaBetaPruning(
        simulateMove(gameState, move),
        depth - 1,
        alpha,
        beta,
      );
      value = min(value, score);
      beta = min(beta, value);
      if (beta <= alpha) break;
    }
    return value;
  }

  /// Classic minimax entry kept for API compatibility (pruned inside).
  double minimax(
    SimState gameState,
    int depth, {
    double alpha = double.negativeInfinity,
    double beta = double.infinity,
    bool maximizing = true,
  }) => alphaBetaPruning(gameState, depth, alpha, beta);

  // ---------------------------------------------------------- evaluation
  /// Heuristic value of a simulated state from the AI's point of view.
  double evaluateState(SimState gameState) {
    if (gameState.gameOver) {
      if (gameState.winner == 'AI') return winScore;
      if (gameState.winner == 'OPP') return -winScore;
      return 0;
    }

    final aiHand = gameState.aiHand;
    final opponentSize = gameState.oppHand.length;

    var aiPoints = 0;
    for (final tile in aiHand) {
      aiPoints += tile.points;
    }

    final (aiLeftMoves, aiRightMoves) = heuristic.calculateMoveAvailability(
      aiHand,
      gameState.leftEnd,
      gameState.rightEnd,
    );
    final aiMobility = max(aiLeftMoves, aiRightMoves);

    var score = 0.0;
    score += (opponentSize - aiHand.length) * 5; // hand-size advantage
    score -= aiPoints * 2; // shed heavy tiles
    score += aiMobility * 3; // keep flexible
    return score;
  }
}

class _MoveTotal {
  _MoveTotal(this.move);

  final LegalMove move;
  double score = 0.0;
  int used = 0;
}
