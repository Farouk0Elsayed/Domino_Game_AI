import 'dart:math';

import '../game/game_engine.dart';
import '../game/player.dart';
import 'heuristic.dart';
import 'minmax.dart';

class DifficultyConfig {
  const DifficultyConfig({
    required this.label,
    required this.algo,
    required this.depth,
    required this.samples,
    required this.time,
  });

  final String label;
  final String algo;
  final int depth;
  final int samples;
  final double time;
}

/// Same configuration as `DIFFICULTY_LEVELS` in `ai/agent.py`.
const Map<String, DifficultyConfig> difficultyLevels = {
  'medium': DifficultyConfig(
    label: 'Medium',
    algo: 'greedy',
    depth: 3,
    samples: 3,
    time: 1.0,
  ),
  'hard': DifficultyConfig(
    label: 'Hard',
    algo: 'MinMax',
    depth: 3,
    samples: 3,
    time: 1.0,
  ),
};

/// AI agent: chooses moves for the computer player.
///
/// Medium -> Greedy Best-First Search over the heuristic evaluation.
/// Hard   -> Minimax with Alpha-Beta pruning; the hidden opponent hand is
///           modelled by sampling from the unseen tiles (never read directly).
class DominoAI {
  DominoAI(this.heuristic, this.difficulty, {Random? random})
    : config = difficultyLevels[difficulty] ?? difficultyLevels['hard']!,
      minMax = MinMax(
        heuristic,
        depth: difficultyLevels[difficulty]?.depth ?? 3,
        samples: difficultyLevels[difficulty]?.samples ?? 3,
        timeLimit: difficultyLevels[difficulty]?.time ?? 1.0,
        random: random,
      );

  final String difficulty;
  final DifficultyConfig config;
  final DominoHeuristic heuristic;
  final MinMax minMax;
  String lastReport = '';

  bool hasAvailableMoves(List<LegalMove> legalMoves) => legalMoves.isNotEmpty;

  /// Return (tile, side) or null when the player has no legal move.
  LegalMove? makeDecision(
    GameEngine gameEngine,
    Player player, {
    OpponentSampler? sampler,
  }) {
    final legalMoves = gameEngine.getLegalMoves(player);
    if (!hasAvailableMoves(legalMoves)) return null;
    final gameState = gameEngine.getAiGameState();
    return chooseMove(gameState, legalMoves, sampler: sampler);
  }

  LegalMove? chooseMove(
    AiGameState gameState,
    List<LegalMove> legalMoves, {
    OpponentSampler? sampler,
  }) {
    if (legalMoves.length == 1) {
      lastReport = 'Only one legal move';
      return legalMoves[0];
    }

    if (difficulty == 'medium') {
      final choice = heuristic.greedyBestFirstSearch(gameState, legalMoves);
      lastReport = 'Greedy best-first (score ${choice.score})';
      return LegalMove(choice.tile, choice.side);
    }

    if (difficulty == 'hard') {
      final move = minMax.getBestMove(gameState, legalMoves, sampler);
      lastReport =
          'Minimax d=${config.depth} (${minMax.nodes} nodes, ${config.samples} samples)';
      return move;
    }

    // Unknown difficulty: safe deterministic fallback.
    lastReport = '';
    return legalMoves.first;
  }
}

/// Build the AI's decision input synchronously from public engine state.
/// Used before dispatching the search to a background isolate.
class AiDecisionRequest {
  const AiDecisionRequest({
    required this.state,
    required this.legalMoves,
    required this.canDraw,
  });

  final AiGameState state;
  final List<LegalMove> legalMoves;
  final bool canDraw;
}
