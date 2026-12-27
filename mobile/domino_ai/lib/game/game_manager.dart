import 'dart:math';

import '../ai/agent.dart';
import '../ai/heuristic.dart';
import 'domino_tile.dart';
import 'game_engine.dart';
import 'player.dart';

/// Raised when a game rule rejects an action (mirrors `ValueError` in Python).
class GameRuleException implements Exception {
  GameRuleException(this.message);

  final String message;

  @override
  String toString() => 'GameRuleException: $message';
}

/// An action sent to [GameManager.applyAction].
sealed class GameAction {
  const GameAction();

  String get kind;
}

class PlayAction extends GameAction {
  const PlayAction(this.tile, this.side);

  final DominoTile tile;
  final String side;

  @override
  String get kind => 'play';

  @override
  String toString() => 'play($tile, $side)';
}

class DrawAction extends GameAction {
  const DrawAction();

  @override
  String get kind => 'draw';

  @override
  String toString() => 'draw';
}

class PassAction extends GameAction {
  const PassAction();

  @override
  String get kind => 'pass';

  @override
  String toString() => 'pass';
}

/// The last action applied (or the synthetic opening action on a new round).
/// Mirrors the Python 4-tuple `(player, kind, tile, actor)`.
class LastAction {
  const LastAction({
    required this.player,
    required this.kind,
    required this.tile,
    required this.actor,
  });

  final Player? player;
  final String kind;
  final DominoTile? tile;

  /// Starter on the opening action, otherwise the acting player.
  final Player? actor;
}

/// Result of a finished round.
class RoundResult {
  const RoundResult({
    required this.winner,
    required this.reason,
    required this.points,
  });

  final Player? winner;

  /// "domino", "blocked" or "draw".
  final String reason;
  final int points;
}

/// Facade between the UI, the game engine and the AI agent.
///
/// Port of `game/game_manager.py`:
/// - match scores live here, keyed by player name;
/// - rounds repeat until a player reaches [targetScore] (classic 151);
/// - the first round is opened by the highest double, every later round by
///   the previous round's winner (drawn rounds fall back to highest double).
class GameManager {
  GameManager({
    this.gameMode = 'pve',
    this.difficulty = 'medium',
    int? targetScore,
    Random? random,
  }) : targetScore = (targetScore != null && targetScore != 0)
           ? targetScore
           : classicTarget,
       // ignore: prefer_initializing_formals
       _random = random;

  static const int classicTarget = 151;

  final String gameMode; // "pve" or "pvp"
  final String difficulty;
  final int targetScore;
  final Random? _random;

  List<Player> players = <Player>[];
  Map<String, int> scores = <String, int>{};
  GameEngine? _engine;
  DominoAI? agent;
  RoundResult? roundResult;
  LastAction? lastAction;

  /// Winner of the last finished round: opens the next one.
  /// Null (no round played, a drawn round, or a new match) falls back to the
  /// classic highest-double opening.
  Player? lastRoundWinner;

  /// The current round engine. Throws if accessed before [start]/[newRound].
  GameEngine get engine => _engine!;
  bool get hasEngine => _engine != null;

  // ------------------------------------------------------------- setup
  void createPlayers() {
    if (gameMode == 'pve') {
      players = [Player('Player 1', 'human'), Player('AI', 'ai')];
    } else {
      players = [Player('Player 1', 'human'), Player('Player 2', 'human')];
    }
    scores = <String, int>{for (final player in players) player.name: 0};
  }

  void initializeGame() {
    if (players.isEmpty) createPlayers();
    if (gameMode == 'pve' && agent == null) {
      agent = DominoAI(DominoHeuristic(), difficulty, random: _random);
    }
  }

  void start() => newRound();

  /// Deal a fresh round, keeping players and match scores.
  void newRound() {
    initializeGame();
    final engineMode = gameMode == 'pve' ? 2 : 1;
    _engine = GameEngine(
      players,
      engineMode,
      totalScoreOfGame: targetScore,
      forcedOpener: lastRoundWinner,
      random: _random,
    );
    engine.startGame();
    roundResult = null;
    final starter = engine.opener;
    lastAction = LastAction(
      player: starter,
      kind: 'play',
      tile: null,
      actor: starter,
    );
    _syncMatchState();
  }

  /// Start a brand new match: reset scores, then deal a fresh round.
  void newMatch() {
    scores = <String, int>{for (final player in players) player.name: 0};
    lastRoundWinner = null;
    newRound();
  }

  /// Mirror the match score into the engine so its own isGameOver agrees.
  void _syncMatchState() {
    final current = _engine;
    if (current == null) return;
    current.totalScoreOfGame = targetScore;
    current.scorePlayer1 = scores[current.player1.name] ?? 0;
    current.scorePlayer2 = scores[current.player2.name] ?? 0;
  }

  // -------------------------------------------------------------- turns
  Player getCurrentPlayer() => engine.getCurrentPlayer()!;

  /// Compatibility helper: hand the turn to the other player.
  void nextTurn({
    bool Function(Player)? player1Condition,
    bool Function(Player)? player2Condition,
  }) {
    final current = getCurrentPlayer();
    engine.currentPlayer = engine.otherPlayer(current);
  }

  bool isHumanTurn() => _engine != null && !getCurrentPlayer().isAiPlayer;

  bool isAiTurn() => _engine != null && getCurrentPlayer().isAiPlayer;

  Player handleTurn() => getCurrentPlayer();

  /// True once the current round is finished (result available).
  bool isGameOver() => roundResult != null;

  /// True once a player's cumulative score reached [targetScore].
  bool isMatchOver() => scores.values.any((score) => score >= targetScore);

  /// Player with the highest total once the match is over, else null.
  Player? getMatchWinner() {
    if (!isMatchOver() || players.isEmpty) return null;
    String? bestName;
    var bestScore = -0x7fffffff;
    for (final entry in scores.entries) {
      if (entry.value > bestScore) {
        bestScore = entry.value;
        bestName = entry.key;
      }
    }
    for (final player in players) {
      if (player.name == bestName) return player;
    }
    return null;
  }

  /// Winner of the last finished round (null while it is still running).
  Player? getWinner() => roundResult?.winner;

  // -------------------------------------------------------------- AI
  /// Ask the agent for its next action ("play"/"draw"/"pass").
  GameAction aiThink() {
    final player = getCurrentPlayer();
    final move = agent!.makeDecision(engine, player);
    if (move != null) return PlayAction(move.tile, move.side);
    if (engine.canDraw(player)) return const DrawAction();
    return const PassAction();
  }

  // -------------------------------------------------------------- actions
  /// Public safety net used by the UI: a finished round can never loop.
  void checkRoundEnd() => _checkRoundEnd();

  void applyAction(GameAction action) {
    final player = getCurrentPlayer();

    switch (action) {
      case PlayAction(tile: final tile, side: final side):
        if (!engine.makeMove(player, tile, side)) {
          throw GameRuleException('Invalid move rejected: $tile on $side');
        }
        lastAction = LastAction(
          player: player,
          kind: 'play',
          tile: tile,
          actor: player,
        );
      case DrawAction():
        // Drawing is only allowed when the player has no legal move.
        if (engine.getLegalMoves(player).isNotEmpty) {
          throw GameRuleException('Drawing is only allowed with no legal move');
        }
        if (!engine.canDraw(player)) {
          throw GameRuleException('The boneyard is empty');
        }
        engine.drawTile(player);
        lastAction = LastAction(
          player: player,
          kind: 'draw',
          tile: null,
          actor: player,
        );
      case PassAction():
        if (!engine.passTurn(player)) {
          throw GameRuleException(
            'Passing requires no legal move and an empty boneyard',
          );
        }
        lastAction = LastAction(
          player: player,
          kind: 'pass',
          tile: null,
          actor: player,
        );
    }

    _checkRoundEnd();
  }

  /// Detect the end of the round, update scores and build [roundResult].
  void _checkRoundEnd() {
    if (roundResult != null || !engine.isRoundOver()) return;

    final winner = engine.getWinner();
    var reason = 'blocked';
    var points = 0;
    if (winner != null) {
      if (winner.hasEmptyHand) reason = 'domino';
      final loser = engine.otherPlayer(winner);
      points = loser.totalPoints;
      scores[winner.name] = (scores[winner.name] ?? 0) + points;
    } else {
      reason = 'draw'; // blocked game with equal points
    }

    engine.roundOver = true;
    engine.winner = winner;
    roundResult = RoundResult(winner: winner, reason: reason, points: points);
    lastRoundWinner = winner; // opens the next round
    _syncMatchState();
  }
}
