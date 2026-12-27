import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/layout.dart';
import '../core/theme.dart';
import '../game/board_layout.dart';
import '../game/game_manager.dart';
import '../models/game_config.dart';
import '../services/game_controller.dart';
import '../ui/game_geometry.dart';
import '../ui/painters.dart';
import '../ui/widgets.dart';

/// The active game screen: table, snake board, hands, boneyard, animations,
/// hot-seat handover and winner dialog.
///
/// Visual and behavioural port of `Game_Screen` (`gui/game_screen.py`).
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.config,
    this.controller,
    this.onExitToMenu,
    this.autoTick = true,
  });

  final GameConfig config;

  /// Optional externally-owned controller (used by tests); when omitted a
  /// [GameManager] and [GameController] are created from [config].
  final GameController? controller;
  final VoidCallback? onExitToMenu;
  final bool autoTick;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  late final GameController _controller;
  late final bool _ownsController;
  final BoardLayoutSolver _solver = BoardLayoutSolver();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final external = widget.controller;
    if (external != null) {
      _controller = external;
      _ownsController = false;
    } else {
      final gm = GameManager(
        gameMode: widget.config.mode,
        difficulty: widget.config.difficulty ?? 'medium',
        targetScore: widget.config.targetScore,
      );
      _controller = GameController(gm: gm, autoTick: widget.autoTick);
      _ownsController = true;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _controller.resume();
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _controller.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  void _handleGameTap(
    GameLayout m,
    Offset pos,
    List<HandTileView> handViews,
    BoardLayoutResult boardLayout,
  ) {
    final c = _controller;
    final gm = c.gm;
    if (!gm.isHumanTurn() ||
        gm.isGameOver() ||
        c.paused ||
        c.handover ||
        c.isAnimating) {
      return;
    }

    final selected = c.selectedTile;
    if (selected != null) {
      final sides = gm.engine.getValidSides(selected);
      for (final side in const ['left', 'right']) {
        final rect = boardLayout.slots[side];
        if (sides.contains(side) &&
            rect != null &&
            rect.inflate(16).contains(pos)) {
          var source = Offset((m.w / 2).floorToDouble(), m.handY);
          for (final view in handViews) {
            if (view.tile == selected) {
              source = view.rect.topLeft;
              break;
            }
          }
          c.tapSlot(side, source);
          return;
        }
      }
    }

    for (final view in handViews.reversed) {
      if (view.rect.contains(pos)) {
        c.tapHandTile(view.tile, view.rect.topLeft);
        return;
      }
    }

    if (m.boneyard.contains(pos)) {
      c.tapBoneyard();
      return;
    }
    c.tapBoardBackground();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        widget.onExitToMenu?.call();
      },
      child: ColoredBox(
        color: const Color(0xFF18120E),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final layout = GameLayout(
                constraints.maxWidth,
                constraints.maxHeight,
              );
              return AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => _buildGame(layout),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildGame(GameLayout m) {
    final c = _controller;
    final gm = c.gm;
    final engine = gm.engine;
    final viewer = c.viewPlayer;
    final opponent = c.otherPlayer;

    final boardTiles = engine.board.getTiles();
    final boardLayout = _solver.solve(
      tiles: boardTiles,
      startIndex: engine.board.startIndex,
      layout: m,
    );
    final handViews = computeHandTiles(
      layout: m,
      tiles: viewer.getHand(),
      selectedTile: c.selectedTile,
      visible: !c.handover,
      myTurn: identical(gm.getCurrentPlayer(), viewer) && !gm.isGameOver(),
      validSides: engine.getValidSides,
    );
    final selected = c.selectedTile;
    final glowingSides = c.showSlotGlow && selected != null
        ? engine.getValidSides(selected)
        : const <String>[];
    final anim = c.isAnimating ? c.anim : null;

    final children = <Widget>[
      Positioned.fill(
        child: CustomPaint(
          painter: GameScenePainter(
            layout: m,
            tiles: boardTiles,
            boardLayout: boardLayout,
            anim: anim,
            glowingSides: glowingSides,
            boneyardCount: engine.deck.remainingCount,
            showDrawOffer: c.showBoneyardDrawOffer,
            handTiles: handViews,
            opponentBackCount: opponent.handSize,
            animProgressGetter: () => anim == null
                ? 1.0
                : (c.nowMs - anim.startedMs) / animDurationMs,
            nowMsGetter: () => c.nowMs,
          ),
        ),
      ),
      PositionedEgyptianButton(
        key: const ValueKey('game-menu-button'),
        rect: m.menuButton,
        label: AppTexts.tr('menu'),
        onTap: () => widget.onExitToMenu?.call(),
      ),
    ];

    // Opponent info (name, remaining tile count, difficulty level).
    final halfWidth = (m.w / 2).floorToDouble();
    children.add(
      AnchoredFitText(
        text:
            '${displayName(opponent.name)}  •  '
            '${AppTexts.tr('opp_tiles', [opponent.handSize])}',
        position: m.oppText,
        maxWidth: halfWidth,
        baseSize: m.font(24),
        minSize: 10,
        styleBuilder: (size) =>
            bodyStyle(size: size, color: AppColors.gold, bold: true),
        anchor: TextAnchor.left,
      ),
    );
    if (gm.gameMode == 'pve') {
      children.add(
        AnchoredFitText(
          text: AppTexts.tr('level', [AppTexts.tr(gm.difficulty)]),
          position: m.oppLevel,
          maxWidth: halfWidth,
          baseSize: m.font(18),
          minSize: 10,
          styleBuilder: (size) => bodyStyle(size: size, color: AppColors.sand),
          anchor: TextAnchor.left,
        ),
      );
    }

    _addBoneyardLabels(
      children,
      m,
      engine.deck.remainingCount,
      c.showBoneyardDrawOffer,
    );

    // Hand label.
    final handLabel = gm.gameMode == 'pvp'
        ? AppTexts.tr('hand_of', [displayName(viewer.name)])
        : AppTexts.tr('you');
    children.add(
      AnchoredFitText(
        text: handLabel,
        position: m.handLabel,
        maxWidth: m.w,
        baseSize: m.font(22),
        minSize: m.font(22),
        styleBuilder: (size) => bodyStyle(
          size: size,
          color: AppColors.lapisDark,
          bold: true,
          shadow: false,
        ),
        anchor: TextAnchor.left,
      ),
    );

    // Turn indicator (hidden when the round is over).
    if (!gm.isGameOver()) {
      children.add(
        AnchoredFitText(
          text: c.turnIndicatorLabel,
          position: m.turnPos,
          maxWidth: m.w - m.font(40),
          baseSize: m.font(28),
          minSize: 10,
          styleBuilder: (size) =>
              bodyStyle(size: size, color: c.turnIndicatorColor, bold: true),
        ),
      );
    }

    _addStatusTexts(children, m, gm);

    if (c.showWinnerOverlay) {
      _addWinnerOverlay(children, m, c, gm);
    } else if (c.showHandoverOverlay) {
      _addHandoverOverlay(children, m, c, gm);
    }

    return SizedBox(
      width: m.w,
      height: m.h,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) =>
            _handleGameTap(m, details.localPosition, handViews, boardLayout),
        child: Stack(clipBehavior: Clip.hardEdge, children: children),
      ),
    );
  }

  void _addBoneyardLabels(
    List<Widget> children,
    GameLayout m,
    int count,
    bool showDrawOffer,
  ) {
    final rect = m.boneyard;
    final margin = math.max(8, m.font(12)).toDouble();
    const grey = Color(0xFFA0A0A0);
    const emDash = '—';

    if (m.portrait) {
      final short = math.max(
        12.0,
        ((rect.height - 2 * margin) / 2).floorToDouble(),
      );
      final centerY = rect.top + (rect.height / 2).floorToDouble();
      final centerX = rect.left + (rect.width / 2).floorToDouble();
      if (count == 0) {
        children.add(
          AnchoredFitText(
            text: emDash,
            position: Offset(rect.left + margin + short, centerY),
            maxWidth: m.w,
            baseSize: m.font(40),
            minSize: m.font(40),
            styleBuilder: (size) => bodyStyle(size: size, color: grey),
          ),
        );
      }
      children.add(
        AnchoredFitText(
          text: AppTexts.tr('boneyard', [count]),
          position: Offset(centerX + (short / 2).floorToDouble(), centerY),
          maxWidth: m.w,
          baseSize: m.font(20),
          minSize: m.font(20),
          styleBuilder: (size) => bodyStyle(size: size, color: AppColors.ivory),
        ),
      );
      if (showDrawOffer) {
        children.add(
          AnchoredFitText(
            text: AppTexts.tr('draw'),
            position: Offset(rect.right - margin, centerY),
            maxWidth: (rect.width / 3).floorToDouble(),
            baseSize: m.font(32),
            minSize: 10,
            styleBuilder: (size) =>
                bodyStyle(size: size, color: AppColors.goldLight, bold: true),
            anchor: TextAnchor.right,
          ),
        );
      }
      return;
    }

    final cx = rect.left + (rect.width / 2).floorToDouble();
    final cy = rect.top + (rect.height * 0.335).floorToDouble();
    if (count == 0) {
      children.add(
        AnchoredFitText(
          text: emDash,
          position: Offset(cx, cy),
          maxWidth: m.w,
          baseSize: m.font(40),
          minSize: m.font(40),
          styleBuilder: (size) => bodyStyle(size: size, color: grey),
        ),
      );
    }
    children.add(
      AnchoredFitText(
        text: AppTexts.tr('boneyard', [count]),
        position: Offset(cx, rect.top + (rect.height * 0.67).floorToDouble()),
        maxWidth: m.w,
        baseSize: m.font(20),
        minSize: m.font(20),
        styleBuilder: (size) => bodyStyle(size: size, color: AppColors.ivory),
      ),
    );
    if (showDrawOffer) {
      children.add(
        AnchoredFitText(
          text: AppTexts.tr('draw'),
          position: Offset(
            cx,
            rect.top + (rect.height * 0.825).floorToDouble(),
          ),
          maxWidth: rect.width,
          baseSize: m.font(32),
          minSize: 10,
          styleBuilder: (size) =>
              bodyStyle(size: size, color: AppColors.goldLight, bold: true),
        ),
      );
    }
  }

  void _addStatusTexts(List<Widget> children, GameLayout m, GameManager gm) {
    final a = gm.players[0];
    final b = gm.players[1];
    if (m.portrait) {
      final line =
          '${displayName(a.name)} ${gm.scores[a.name]}  •  '
          '${displayName(b.name)} ${gm.scores[b.name]}';
      children.addAll([
        AnchoredFitText(
          text: line,
          position: m.scoresPos,
          maxWidth: (m.w / 2).floorToDouble(),
          baseSize: m.font(20),
          minSize: 10,
          styleBuilder: (size) => bodyStyle(size: size, color: AppColors.ivory),
          anchor: TextAnchor.right,
        ),
        AnchoredFitText(
          text: AppTexts.tr('first_to', [gm.targetScore]),
          position: m.targetPos,
          maxWidth: (m.w / 2).floorToDouble(),
          baseSize: m.font(15),
          minSize: 10,
          styleBuilder: (size) => bodyStyle(size: size, color: AppColors.sand),
          anchor: TextAnchor.right,
        ),
      ]);
      return;
    }

    final line1 =
        '${AppTexts.tr('score')}:  ${displayName(a.name)} '
        '${gm.scores[a.name]}';
    final line2 = '${displayName(b.name)} ${gm.scores[b.name]}';
    children.addAll([
      AnchoredFitText(
        text: line1,
        position: m.scoresPos,
        maxWidth: m.w,
        baseSize: m.font(20),
        minSize: m.font(20),
        styleBuilder: (size) => bodyStyle(size: size, color: AppColors.ivory),
        anchor: TextAnchor.right,
      ),
      AnchoredFitText(
        text: line2,
        position: m.score2Pos,
        maxWidth: m.w,
        baseSize: m.font(20),
        minSize: m.font(20),
        styleBuilder: (size) => bodyStyle(size: size, color: AppColors.ivory),
        anchor: TextAnchor.right,
      ),
      AnchoredFitText(
        text: AppTexts.tr('first_to', [gm.targetScore]),
        position: m.targetPos,
        maxWidth: m.w,
        baseSize: m.font(16),
        minSize: m.font(16),
        styleBuilder: (size) => bodyStyle(size: size, color: AppColors.sand),
        anchor: TextAnchor.right,
      ),
    ]);
  }

  void _addWinnerOverlay(
    List<Widget> children,
    GameLayout m,
    GameController c,
    GameManager gm,
  ) {
    final result = gm.roundResult!;
    final matchOver = gm.isMatchOver();
    final winner = result.winner;
    final panel = m.winnerPanel;
    final cx = panel.left + (panel.width / 2).floorToDouble();
    final friezeRect = Rect.fromLTWH(
      panel.left + 20,
      panel.top + 14,
      panel.width - 40,
      math.max(14, m.font(36)),
    );

    children.addAll([
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {},
          child: const ColoredBox(color: Color.fromARGB(150, 0, 0, 0)),
        ),
      ),
      PanelBox(
        rect: panel,
        color: const Color.fromARGB(240, 10, 22, 64),
        border: AppColors.gold,
        radius: 22,
      ),
      Positioned.fromRect(
        rect: friezeRect,
        child: const CustomPaint(painter: FriezePainter()),
      ),
    ]);

    String title;
    if (matchOver) {
      final champion = gm.getMatchWinner();
      title = champion == null
          ? AppTexts.tr('draw_game')
          : AppTexts.tr('match_wins', [displayName(champion.name)]);
    } else {
      title = winner == null
          ? AppTexts.tr('draw_game')
          : AppTexts.tr('wins', [displayName(winner.name)]);
    }
    final reasonKey = switch (result.reason) {
      'domino' => 'domino',
      'blocked' => 'blocked',
      _ => 'blocked_draw',
    };

    children.add(
      AnchoredFitText(
        text: title,
        position: Offset(cx, m.winnerTextPos(0.22)),
        maxWidth: panel.width - m.font(30),
        baseSize: m.font(64),
        minSize: m.font(20),
        styleBuilder: (size) =>
            titleStyle(size: size, color: AppColors.gold, bold: true),
      ),
    );
    children.add(
      AnchoredFitText(
        text: AppTexts.tr(reasonKey),
        position: Offset(cx, m.winnerTextPos(0.415)),
        maxWidth: panel.width - m.font(40),
        baseSize: m.font(26),
        minSize: m.font(14),
        styleBuilder: (size) => bodyStyle(size: size, color: AppColors.ivory),
      ),
    );
    if (winner != null) {
      children.add(
        AnchoredFitText(
          text: AppTexts.tr('points', [result.points]),
          position: Offset(cx, m.winnerTextPos(0.535)),
          maxWidth: panel.width - m.font(40),
          baseSize: m.font(34),
          minSize: m.font(16),
          styleBuilder: (size) =>
              bodyStyle(size: size, color: AppColors.goldLight, bold: true),
        ),
      );
    }

    final a = gm.players[0];
    final b = gm.players[1];
    final line = matchOver
        ? AppTexts.tr('final_score', [gm.scores[a.name], gm.scores[b.name]])
        : AppTexts.tr('match_score', [
            '${displayName(a.name)} ${gm.scores[a.name]} - '
                '${gm.scores[b.name]} ${displayName(b.name)}',
          ]);
    children.add(
      AnchoredFitText(
        text: line,
        position: Offset(cx, m.winnerTextPos(0.64)),
        maxWidth: panel.width - m.font(40),
        baseSize: matchOver ? m.font(26) : m.font(22),
        minSize: m.font(13),
        styleBuilder: (size) => bodyStyle(size: size, color: AppColors.ivory),
      ),
    );

    children.addAll([
      PositionedEgyptianButton(
        key: const ValueKey('winner-again-button'),
        rect: m.againButton,
        label: AppTexts.tr(matchOver ? 'new_match' : 'again'),
        onTap: c.tapAgain,
      ),
      PositionedEgyptianButton(
        key: const ValueKey('winner-menu-button'),
        rect: m.menuButtonBig,
        label: AppTexts.tr('menu'),
        onTap: () => widget.onExitToMenu?.call(),
      ),
    ]);
  }

  void _addHandoverOverlay(
    List<Widget> children,
    GameLayout m,
    GameController c,
    GameManager gm,
  ) {
    children.add(
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {},
          child: const ColoredBox(color: Color.fromARGB(250, 8, 16, 40)),
        ),
      ),
    );
    for (final band in m.handoverFriezes) {
      children.add(
        Positioned.fromRect(
          rect: band,
          child: const CustomPaint(painter: FriezePainter()),
        ),
      );
    }
    children.add(
      AnchoredFitText(
        text: AppTexts.tr('pass_device', [
          displayName(gm.getCurrentPlayer().name),
        ]),
        position: m.handoverText,
        maxWidth: m.w - 2 * m.margin,
        baseSize: m.font(54),
        minSize: m.font(20),
        styleBuilder: (size) =>
            titleStyle(size: size, color: AppColors.gold, bold: true),
      ),
    );
    children.add(
      PositionedEgyptianButton(
        key: const ValueKey('handover-ready-button'),
        rect: m.readyButton,
        label: AppTexts.tr('ready'),
        onTap: c.tapReady,
      ),
    );
  }
}
