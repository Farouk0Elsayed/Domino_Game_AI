import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../core/theme.dart';
import '../game/domino_tile.dart';
import '../game/game_manager.dart';
import '../game/player.dart';
import 'ai_runner.dart';

const int animDurationMs = 280;

class TileAnimation {
  const TileAnimation({
    required this.side,
    required this.from,
    required this.fromTopCenter,
    required this.startedMs,
  });

  /// "left" or "right" (lower-case).
  final String side;

  /// Screen-space top-left source for human plays.
  final Offset? from;

  /// AI plays slide in from the turn-indicator position.
  final bool fromTopCenter;

  final int startedMs;
}

/// UI-facing controller for one game screen (port of `Game_Screen` state).
///
/// All timing is driven by a deterministic 20 ms tick counter so the
/// behaviour matches the Pygame loop (opening delay, AI minimum delay, auto
/// pass, draw/pass delays, 280 ms tile slide) and can be tested reliably.
class GameController extends ChangeNotifier {
  GameController({
    required this.gm,
    AiRunner? aiRunner,
    this.autoTick = true,
    this.tickInterval = const Duration(milliseconds: 20),
  }) : _aiRunner = aiRunner ?? computeAiAction {
    _resetRoundState();
    gm.start();
    _announceOpening();
    handover = gm.gameMode == 'pvp';
    if (autoTick) _startTimer();
  }

  final GameManager gm;
  final AiRunner _aiRunner;
  final bool autoTick;
  final Duration tickInterval;

  Timer? _timer;
  bool _disposed = false;

  /// Monotonic game time in milliseconds, advanced by [tick].
  int _nowMs = 0;
  int get nowMs => _nowMs;

  /// True while the app is paused (lifecycle inactive/paused).
  bool paused = false;

  /// Selected hand tile (waiting for left/right choice).
  DominoTile? selectedTile;

  /// Active slide animation, if any.
  TileAnimation? anim;

  /// True in PvP before the current player confirms "I'm ready".
  bool handover = false;

  String _message = '';
  int? _messageUntilMs;
  int? _nextActionAtMs;
  int? _passTimerAtMs;

  bool _aiStarted = false;
  bool _aiDone = false;
  GameAction? _aiResult;
  int _aiMinUntilMs = 0;
  int _aiRequestId = 0;

  bool get isAnimating =>
      anim != null && _nowMs - anim!.startedMs < animDurationMs;

  bool get isAiThinking => !gm.isGameOver() && gm.getCurrentPlayer().isAiPlayer;

  bool get _canGameTap =>
      !paused &&
      !gm.isGameOver() &&
      !handover &&
      !isAnimating &&
      gm.isHumanTurn();

  /// True when the human has no legal move and the boneyard can be tapped.
  bool get canHumanDrawNow {
    if (paused || !gm.isHumanTurn() || gm.isGameOver() || handover) {
      return false;
    }
    final player = gm.getCurrentPlayer();
    return gm.engine.getLegalMoves(player).isEmpty && gm.engine.canDraw(player);
  }

  /// True while the legal-move glow slots should be visible.
  bool get showSlotGlow =>
      selectedTile != null && !handover && !gm.isGameOver() && !paused;

  // ------------------------------------------------------------- lifecycle
  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(tickInterval, (_) => tick());
  }

  void _resetRoundState() {
    selectedTile = null;
    anim = null;
    _message = '';
    _messageUntilMs = null;
    _nextActionAtMs = null;
    _passTimerAtMs = null;
    handover = false;
    _cancelAi();
  }

  void _cancelAi() {
    _aiRequestId += 1;
    _aiStarted = false;
    _aiDone = false;
    _aiResult = null;
    _aiMinUntilMs = 0;
  }

  void newRound() {
    _resetRoundState();
    gm.newRound();
    _announceOpening();
    handover = gm.gameMode == 'pvp';
    _emit();
  }

  /// Reset the match score and deal a fresh round (after the match ended).
  void newMatch() {
    _resetRoundState();
    gm.newMatch();
    _announceOpening();
    handover = gm.gameMode == 'pvp';
    _emit();
  }

  void _announceOpening() {
    final starter = gm.lastAction?.actor;
    _setMessage(AppTexts.tr('opens', [displayName(starter?.name ?? '')]), 2500);
    _nextActionAtMs = _nowMs + 900;
  }

  void _setMessage(String text, int durationMs) {
    _message = text;
    _messageUntilMs = _nowMs + durationMs;
  }

  void pause() {
    if (paused || _disposed) return;
    paused = true;
    _timer?.cancel();
    _timer = null;
    _emit();
  }

  void resume() {
    if (!paused || _disposed) return;
    paused = false;
    if (autoTick) _startTimer();
    _emit();
  }

  // ----------------------------------------------------------------- tick
  /// Advance the simulation by one tick step (called by the periodic timer).
  /// Every tick notifies listeners so animations and the "AI is thinking..."
  /// dots keep animating, mirroring the 60 FPS redraw of the Pygame loop.
  void tick() {
    if (_disposed || paused) return;
    _nowMs += tickInterval.inMilliseconds;
    _update();
    _emit();
  }

  /// Advance by a number of milliseconds in deterministic tick steps
  /// (useful in tests with `autoTick: false`).
  void advance(int milliseconds) {
    var remaining = milliseconds;
    final step = math.max(1, tickInterval.inMilliseconds);
    while (remaining > 0) {
      if (_disposed || paused) return;
      final delta = math.min(step, remaining);
      _nowMs += delta;
      _update();
      _emit();
      remaining -= delta;
    }
  }

  void _update() {
    if (_messageUntilMs != null && _nowMs >= _messageUntilMs!) {
      _message = '';
      _messageUntilMs = null;
    }

    if (anim != null && _nowMs - anim!.startedMs >= animDurationMs) {
      anim = null;
    }

    if (!gm.isGameOver()) {
      gm.checkRoundEnd();
    }

    if (gm.isGameOver() ||
        handover ||
        isAnimating ||
        (_nextActionAtMs != null && _nowMs < _nextActionAtMs!)) {
      return;
    }

    final player = gm.getCurrentPlayer();
    if (player.isAiPlayer) {
      _updateAi();
    } else {
      _updateHuman();
    }
  }

  void _updateAi() {
    if (!_aiStarted) {
      _startAi();
      return;
    }
    if (_aiDone && _nowMs >= _aiMinUntilMs) {
      final action = _aiResult!;
      _aiStarted = false;
      _aiDone = false;
      _aiResult = null;
      _aiMinUntilMs = 0;
      _apply(action, fromTopCenter: true);
    }
  }

  void _startAi() {
    _aiStarted = true;
    _aiDone = false;
    _aiResult = null;
    _aiMinUntilMs = _nowMs + 700;
    final requestId = ++_aiRequestId;

    _runAiSafely().then((action) {
      if (_disposed || requestId != _aiRequestId) return;
      _aiResult = action;
      _aiDone = true;
      _emit();
    });
  }

  Future<GameAction> _runAiSafely() async {
    try {
      return await _aiRunner(gm);
    } catch (_) {
      // AI error: use the deterministic fallback move, like the Python
      // worker thread does.
      return fallbackAiAction(gm);
    }
  }

  void _updateHuman() {
    final player = gm.getCurrentPlayer();
    if (gm.engine.getLegalMoves(player).isNotEmpty) {
      _passTimerAtMs = null;
      return;
    }
    if (gm.engine.canDraw(player)) {
      _passTimerAtMs = null;
      return;
    }
    if (_passTimerAtMs == null) {
      _passTimerAtMs = _nowMs + 1400;
      _setMessage(AppTexts.tr('auto_pass'), 1400);
    } else if (_nowMs >= _passTimerAtMs!) {
      _passTimerAtMs = null;
      _apply(const PassAction());
    }
  }

  // -------------------------------------------------------------- actions
  void _apply(
    GameAction action, {
    Offset? fromPos,
    bool fromTopCenter = false,
  }) {
    final player = gm.getCurrentPlayer();
    final now = _nowMs;

    if (action is PlayAction) {
      anim = TileAnimation(
        side: action.side.toLowerCase(),
        from: fromPos,
        fromTopCenter: fromTopCenter,
        startedMs: now,
      );
      gm.applyAction(action);
    } else if (action is DrawAction) {
      gm.applyAction(action);
      _nextActionAtMs = now + 550;
      if (player.isAiPlayer) {
        _setMessage(AppTexts.tr('drew', [displayName(player.name)]), 1200);
      }
    } else {
      gm.applyAction(action);
      _nextActionAtMs = now + 700;
      _setMessage(AppTexts.tr('passed', [displayName(player.name)]), 1600);
    }

    selectedTile = null;
    _passTimerAtMs = null;
    if (gm.gameMode == 'pvp' &&
        !gm.isGameOver() &&
        !identical(gm.getCurrentPlayer(), player)) {
      handover = true;
    }
    _emit();
  }

  // ------------------------------------------------------------ user input
  /// Tap on one of the viewer's hand tiles.
  void tapHandTile(DominoTile tile, Offset sourceTopLeft) {
    if (!_canGameTap) return;
    final sides = gm.engine.getValidSides(tile);
    if (sides.isEmpty) {
      _setMessage(AppTexts.tr('no_match'), 1200);
      _emit();
    } else if (sides.length == 1) {
      _apply(PlayAction(tile, sides[0]), fromPos: sourceTopLeft);
    } else if (selectedTile == tile) {
      selectedTile = null;
      _emit();
    } else {
      selectedTile = tile;
      _emit();
    }
  }

  /// Tap on a glowing board slot belonging to [side] ("left" / "right").
  void tapSlot(String side, Offset? sourceTopLeft) {
    if (!_canGameTap) return;
    final tile = selectedTile;
    if (tile == null) return;
    final sides = gm.engine.getValidSides(tile);
    if (!sides.contains(side)) return;
    _apply(PlayAction(tile, side), fromPos: sourceTopLeft);
  }

  /// Tap anywhere that is neither a hand tile, slot nor the boneyard.
  void tapBoardBackground() {
    if (!_canGameTap) return;
    if (selectedTile != null) {
      selectedTile = null;
      _emit();
    }
  }

  /// Tap on the boneyard: draw only when the player has no legal move.
  void tapBoneyard() {
    if (!_canGameTap) return;
    final player = gm.getCurrentPlayer();
    if (gm.engine.getLegalMoves(player).isEmpty && gm.engine.canDraw(player)) {
      _apply(const DrawAction());
    }
  }

  /// Confirm the hot-seat handover ("I'm ready").
  void tapReady() {
    if (paused || !handover) return;
    handover = false;
    _emit();
  }

  /// Result dialog: "Play again" / "New match".
  void tapAgain() {
    if (paused || !gm.isGameOver() || isAnimating) return;
    if (gm.isMatchOver()) {
      newMatch();
    } else {
      newRound();
    }
  }

  // ------------------------------------------------------------- UI state
  /// The label shown in the turn-indicator row.
  String get turnIndicatorLabel {
    if (gm.isGameOver()) return '';
    if (_message.isNotEmpty &&
        _messageUntilMs != null &&
        _nowMs < _messageUntilMs!) {
      return _message;
    }
    final player = gm.getCurrentPlayer();
    if (player.isAiPlayer) {
      final base = AppTexts.tr('ai_thinking').replaceFirst(RegExp(r'\.+$'), '');
      final dots = 1 + ((_nowMs ~/ 400) % 3);
      return '$base${'.' * dots}';
    }
    if (gm.engine.canDraw(player) && gm.engine.getLegalMoves(player).isEmpty) {
      return AppTexts.tr('draw_hint');
    }
    if (gm.gameMode == 'pve') return AppTexts.tr('your_turn');
    return AppTexts.tr('turn_of', [displayName(player.name)]);
  }

  /// Colour of the turn-indicator label (draw hint uses a warm gold).
  Color get turnIndicatorColor {
    if (_message.isNotEmpty &&
        _messageUntilMs != null &&
        _nowMs < _messageUntilMs!) {
      return AppColors.goldLight;
    }
    final player = gm.getCurrentPlayer();
    if (!player.isAiPlayer &&
        gm.engine.canDraw(player) &&
        gm.engine.getLegalMoves(player).isEmpty) {
      return const Color(0xFFFFC878);
    }
    return AppColors.goldLight;
  }

  /// Whether the "Draw" glow text is shown on the boneyard.
  bool get showBoneyardDrawOffer => canHumanDrawNow;

  /// Winner dialog visibility: game over and the final tile slide finished.
  bool get showWinnerOverlay => gm.isGameOver() && !isAnimating;

  /// Hot-seat handover overlay visibility.
  bool get showHandoverOverlay => !showWinnerOverlay && handover;

  /// Whose hand is shown face-up at the bottom.
  Player get viewPlayer =>
      gm.gameMode == 'pve' ? gm.players[0] : gm.getCurrentPlayer();

  Player get otherPlayer {
    final viewer = viewPlayer;
    return gm.players.firstWhere((p) => !identical(p, viewer));
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _aiRequestId += 1;
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }
}
