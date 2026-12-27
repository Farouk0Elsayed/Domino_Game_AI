import 'dart:math' as math;

import '../game/domino_tile.dart';
import '../game/game_engine.dart';

/// Result of scoring every legal move in Greedy Best-First Search.
class HeuristicChoice {
  const HeuristicChoice(this.tile, this.side, this.score);

  final DominoTile tile;
  final String side;
  final int score;
}

/// Heuristic evaluation for the Domino AI (port of `ai/heuristic.py`).
///
/// The AI only ever receives public information plus its own hand (the state
/// is built by [GameEngine.getAiGameState]).
class DominoHeuristic {
  DominoHeuristic();

  /// Open ends after playing [move], matching `evaluate_open_ends`.
  (int?, int?) evaluateOpenEnds(AiGameState gameState, LegalMove move) {
    var leftEnd = gameState.leftEnd;
    var rightEnd = gameState.rightEnd;
    final tile = move.tile;
    final side = move.side;

    if (side == 'Left') {
      leftEnd = tile.left == leftEnd ? tile.right : tile.left;
    } else if (side == 'Right') {
      rightEnd = tile.left == rightEnd ? tile.right : tile.left;
    }
    return (leftEnd, rightEnd);
  }

  /// How many tiles of [hand] fit on each open end.
  (int, int) calculateMoveAvailability(
    List<DominoTile> hand,
    int? leftEnd,
    int? rightEnd,
  ) {
    var leftMoves = 0;
    var rightMoves = 0;
    for (final tile in hand) {
      if (tile.left == leftEnd || tile.right == leftEnd) leftMoves += 1;
      if (tile.left == rightEnd || tile.right == rightEnd) rightMoves += 1;
    }
    return (leftMoves, rightMoves);
  }

  /// Score of playing [move] = (tile, side) from the AI's hand.
  int evaluateMove(AiGameState gameState, LegalMove move) {
    final (leftEnd, rightEnd) = evaluateOpenEnds(gameState, move);

    final remainingHand = List<DominoTile>.of(gameState.aiHand);
    final index = remainingHand.indexOf(move.tile);
    if (index >= 0) remainingHand.removeAt(index);

    var score = evaluateRemainingHandInNextTurn(
      remainingHand,
      leftEnd,
      rightEnd,
    );
    score += evaluateDouble(move.tile);
    return score;
  }

  /// Doubles are good to get rid of (they only match one number).
  int evaluateDouble(DominoTile tile) => tile.left == tile.right ? 4 : 0;

  /// Estimated availability of the remaining hand on the next turn:
  /// floor(0.5 * max(left_fit, right_fit)).
  int evaluateRemainingHandInNextTurn(
    List<DominoTile> hand,
    int? leftEnd,
    int? rightEnd,
  ) {
    final edgesForLeftSide = <DominoTile>[];
    final edgesForRightSide = <DominoTile>[];

    for (final tile in hand) {
      if (tile.left == leftEnd || tile.right == leftEnd) {
        edgesForLeftSide.add(tile.left == leftEnd ? tile : tile.flip());
      }
      if (tile.left == rightEnd || tile.right == rightEnd) {
        edgesForRightSide.add(tile.left == rightEnd ? tile : tile.flip());
      }
    }

    final probability =
        (0.5 * math.max(edgesForLeftSide.length, edgesForRightSide.length))
            .floor();
    return probability;
  }

  /// First strict maximum, or the Python sentinel when there are no moves.
  HeuristicChoice getBestTile(List<HeuristicChoice> scoredMoves) {
    var tile = const DominoTile(-1, -1);
    var side = '';
    var maxProbability = -1;

    for (final entry in scoredMoves) {
      if (entry.score > maxProbability) {
        tile = entry.tile;
        side = entry.side;
        maxProbability = entry.score;
      }
    }
    return HeuristicChoice(tile, side, maxProbability);
  }

  /// Greedy Best-First Search: evaluate every legal move, return the best.
  HeuristicChoice greedyBestFirstSearch(
    AiGameState gameState,
    List<LegalMove> legalMoves,
  ) {
    final scored = <HeuristicChoice>[];
    for (final move in legalMoves) {
      final probability = evaluateMove(gameState, move);
      scored.add(HeuristicChoice(move.tile, move.side, probability));
    }
    return getBestTile(scored);
  }
}
