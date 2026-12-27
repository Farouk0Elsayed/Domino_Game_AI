import 'dart:isolate';

import '../ai/agent.dart';
import '../ai/heuristic.dart';
import '../game/game_manager.dart';
import '../game/player.dart';

/// Computes the AI action for the current turn. Can be replaced in tests.
typedef AiRunner = Future<GameAction> Function(GameManager gm);

/// First legal/draw/pass fallback, matching the Python AI worker fallback.
GameAction fallbackAiAction(GameManager gm) {
  final player = gm.getCurrentPlayer();
  final moves = gm.engine.getLegalMoves(player);
  if (moves.isNotEmpty) {
    return PlayAction(moves.first.tile, moves.first.side);
  }
  if (gm.engine.canDraw(player)) return const DrawAction();
  return const PassAction();
}

/// Runs the AI search in a background isolate so the UI never freezes.
///
/// Only public state plus the AI's own hand is snapshotted (the opponent's
/// hidden hand is never read). The returned future resolves to the action
/// that [GameManager.aiThink] would produce.
Future<GameAction> computeAiAction(GameManager gm) async {
  final player = gm.getCurrentPlayer();
  if (!player.isAiPlayer) {
    return fallbackAiAction(gm);
  }

  final engine = gm.engine;
  final legalMoves = engine.getLegalMoves(player);
  final canDraw = engine.canDraw(player);
  if (legalMoves.isEmpty) {
    return canDraw ? const DrawAction() : const PassAction();
  }

  final state = engine.getAiGameState();
  final difficulty = gm.difficulty;

  final chosen = await Isolate.run(() {
    final agent = DominoAI(DominoHeuristic(), difficulty);
    return agent.chooseMove(state, legalMoves);
  });

  if (chosen != null) return PlayAction(chosen.tile, chosen.side);
  return canDraw ? const DrawAction() : const PassAction();
}

/// Synchronous variant used by unit tests and diagnostics.
GameAction computeAiActionSync(GameManager gm) {
  final player = gm.getCurrentPlayer();
  final agent = gm.agent;
  if (agent == null || !player.isAiPlayer) return fallbackAiAction(gm);
  gm.initializeGame();
  final move = gm.agent!.makeDecision(gm.engine, player);
  if (move != null) return PlayAction(move.tile, move.side);
  if (gm.engine.canDraw(player)) return const DrawAction();
  return const PassAction();
}

Player? currentAiPlayer(GameManager gm) {
  final player = gm.hasEngine ? gm.getCurrentPlayer() : null;
  return player;
}
