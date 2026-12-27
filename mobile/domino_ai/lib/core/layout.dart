import 'dart:math' as math;
import 'dart:ui';

/// Port of the Python `gui/layout.py` module. Every coordinate is computed
/// from the real surface size so the interface reflows to any phone or tablet
/// in portrait and landscape without hard-coded screen resolutions.

const double referenceWidth = 1280;
const double referenceHeight = 720;

double clampD(num value, double low, double high) =>
    math.max(low, math.min(high, value.toDouble()));

/// Python `int(value)` for non-negative layout values (truncates to int).
double pyInt(num value) => value.truncateToDouble();

/// Python 3 `round()` (round half to even) returning an integer-valued double.
double pyRound(num value) {
  final floor = value.floorToDouble();
  final diff = value - floor;
  if (diff > 0.5) return floor + 1;
  if (diff < 0.5) return floor;
  return floor % 2 == 0 ? floor : floor + 1;
}

/// Responsive metrics shared by every screen (port of `Layout`).
class DominoLayout {
  DominoLayout(double width, double height)
    : w = math.max(1, pyInt(width)),
      h = math.max(1, pyInt(height)) {
    portrait = h > w;
    compact = math.min(w, h) < 520;
    // Text/UI scale from the short side: 1.0 at the 1280x720 reference,
    // clamped so text stays readable on phones and sane on 4K screens.
    ui = clampD(math.min(w, h) / referenceHeight, 0.5, 2.0);
    sx = w / referenceWidth;
    sy = h / referenceHeight;
  }

  final double w;
  final double h;
  late final bool portrait;
  late final bool compact;
  late final double ui;
  late final double sx;
  late final double sy;

  Size get size => Size(w, h);

  /// Scaled font size, never below [minimum].
  double font(double base, [double minimum = 10]) =>
      math.max(minimum, pyRound(base * ui));

  /// Scale a reference (1280x720) rect to the current screen.
  Rect scaled(double x, double y, double width, double height) => Rect.fromLTWH(
    pyRound(x * sx),
    pyRound(y * sy),
    math.max(1, pyRound(width * sx)),
    math.max(1, pyRound(height * sy)),
  );

  Offset scaledPoint(double x, double y) =>
      Offset(pyRound(x * sx), pyRound(y * sy));

  /// A rect of the given size, horizontally centred at [y].
  Rect centered(double y, double width, double height) =>
      Rect.fromLTWH(((w - width) / 2).floorToDouble(), y, width, height);
}

/// Geometry of the game screen (port of `GameLayout`).
class GameLayout extends DominoLayout {
  GameLayout(super.width, super.height) {
    if (portrait) {
      _buildPortrait();
    } else {
      _buildLandscape();
    }

    if (portrait) {
      // The board may use the full width of a phone: start the search from a
      // size proportional to the play area (it shrinks on demand).
      tileMax = clampD(
        pyInt(math.min(playArea.width, playArea.height) * 0.30),
        44,
        150,
      );
      tileMin = clampD(pyInt(tileMax * 0.10), 12, 24);
    } else {
      final k = clampD(math.min(sx, sy), 0.2, 2.2);
      tileMax = clampD(pyRound(110 * k), 44, 170);
      tileMin = clampD(pyRound(44 * k), 12, 80);
    }
    tileStep = math.max(2, pyRound(tileMax * 0.036));
    handGap = math.max(4, pyRound(10 * ui));
  }

  late double friezeH;
  late double margin;
  late Rect table;
  late Rect playArea;
  late Rect boneyard;
  late double shelfY;
  late double handY;
  late double handShort;
  late double handMaxWidth;
  late Offset handLabel;
  late double oppShort;
  late double oppRowY;
  late Offset oppText;
  late Offset oppLevel;
  late Offset turnPos;
  late Rect menuButton;
  late Rect againButton;
  late Rect menuButtonBig;
  late Rect readyButton;
  late Rect winnerPanel;
  late List<Rect> handoverFriezes;
  late Offset handoverText;
  late Offset scoresPos;
  late Offset score2Pos;
  late Offset targetPos;
  double headerH = 0;
  late double tileMax;
  late double tileMin;
  late double tileStep;
  late double handGap;

  void _buildLandscape() {
    friezeH = math.max(26, pyRound(44 * sy));
    margin = pyRound(40 * sx);
    table = scaled(40, 150, 1060, 388);
    playArea = scaled(70, 160, 1000, 368);
    boneyard = scaled(1112, 150, 138, 388);
    shelfY = pyRound(545 * sy);
    handY = pyRound(570 * sy);
    handShort = clampD(pyRound(52 * ui), 26, 84);
    handMaxWidth = w - pyRound(120 * sx);
    handLabel = scaledPoint(50, 556);
    oppShort = clampD(pyRound(26 * ui), 12, 44);
    oppRowY = pyRound(52 * sy);
    oppText = scaledPoint(50, 62);
    oppLevel = scaledPoint(50, 90);
    turnPos = Offset((w / 2).floorToDouble(), pyRound(134 * sy));
    menuButton = Rect.fromLTWH(
      w - pyRound(126 * sx),
      pyRound(5 * sy),
      math.max(72, pyRound(112 * sx)),
      math.max(44, pyRound(34 * sy)),
    );
    // The score block never hides behind the menu button on tiny windows.
    final scoresY = math.max(pyRound(86 * sy), menuButton.bottom + 6);
    scoresPos = Offset(w - pyRound(30 * sx), scoresY);
    score2Pos = Offset(w - pyRound(30 * sx), scoresY + pyRound(24 * sy));
    targetPos = Offset(w - pyRound(30 * sx), scoresY + pyRound(48 * sy));
    _finishButtons(scaled(240, 170, 800, 400));
    readyButton = scaled(510, 430, 260, 64);
    handoverFriezes = [
      Rect.fromLTWH(0, pyRound(240 * sy), w, math.max(20, pyRound(50 * sy))),
      Rect.fromLTWH(0, pyRound(560 * sy), w, math.max(20, pyRound(50 * sy))),
    ];
    handoverText = Offset((w / 2).floorToDouble(), pyRound(360 * sy));
  }

  void _buildPortrait() {
    friezeH = clampD(pyRound(44 * ui), 44, 64);
    margin = clampD(pyRound(w * 0.035), 8, 40);
    // Opponent tiles are shown as a text count in portrait (no room for the
    // backs row); the information is identical.
    oppShort = clampD(pyRound(18 * ui), 10, 28);
    final textLine = font(24);
    final turnLine = font(30);
    headerH = friezeH + 2 * textLine + turnLine + font(8);
    final btnH = clampD(friezeH - 4, 40, 60);
    final btnW = clampD(pyInt(w * 0.22), 64, 160);
    menuButton = Rect.fromLTWH(
      w - margin - btnW,
      pyInt((friezeH - btnH) / 2),
      btnW,
      btnH,
    );
    oppRowY = friezeH;
    oppText = Offset(margin, friezeH + pyInt(textLine / 2));
    oppLevel = Offset(margin, friezeH + textLine + pyInt(textLine / 2));
    scoresPos = Offset(w - margin, friezeH + pyInt(textLine / 2));
    targetPos = Offset(w - margin, friezeH + textLine + pyInt(textLine / 2));
    turnPos = Offset(
      (w / 2).floorToDouble(),
      headerH - pyInt(turnLine / 2) - 2,
    );

    // The hand sits at the bottom of the screen (thumb reach); the board
    // takes all the space left above boneyard and hand.
    handShort = clampD(pyRound(w / 9.5), 26, 64);
    final bottomMargin = clampD(pyRound(h * 0.03), 8, 36);
    handY = h - bottomMargin - handShort * 2;
    handMaxWidth = w - 2 * margin;
    handLabel = Offset(margin, handY - font(16));
    shelfY = handLabel.dy - font(8);

    final boneyardH = clampD(pyRound(h * 0.09), 52, 120);
    final gap = clampD(pyRound(h * 0.012), 4, 18);
    boneyard = Rect.fromLTWH(
      margin,
      shelfY - gap - boneyardH,
      w - 2 * margin,
      boneyardH,
    );
    final tableTop = headerH;
    final tableBottom = boneyard.top - gap;
    table = Rect.fromLTWH(
      margin,
      tableTop,
      w - 2 * margin,
      math.max(80, tableBottom - tableTop),
    );
    final padX = math.max(6.0, pyInt(table.width * 0.03));
    final padY = math.max(6.0, pyInt(table.height * 0.03));
    playArea = Rect.fromLTWH(
      table.left + padX,
      table.top + padY,
      table.width - 2 * padX,
      table.height - 2 * padY,
    );

    final panel = Rect.fromLTWH(
      margin,
      pyInt(h * 0.18),
      w - 2 * margin,
      pyInt(h * 0.58),
    );
    _finishButtons(panel);
    readyButton = Rect.fromLTWH(
      margin * 3,
      pyInt(h * 0.55),
      w - 6 * margin,
      math.max(48, font(64)),
    );
    handoverFriezes = [
      Rect.fromLTWH(0, pyInt(h * 0.30), w, clampD(36 * ui, 20, 50)),
      Rect.fromLTWH(0, pyInt(h * 0.68), w, clampD(36 * ui, 20, 50)),
    ];
    handoverText = Offset((w / 2).floorToDouble(), pyInt(h * 0.46));
  }

  /// Buttons of the round-over / match-over dialog inside [panel].
  void _finishButtons(Rect panel) {
    winnerPanel = panel;
    final btnW = math.max(110.0, pyInt(panel.width * 0.2875));
    final btnH = math.max(44.0, pyRound(58 * ui));
    final gap = math.max(12.0, pyInt(panel.width * 0.05));
    final total = 2 * btnW + gap;
    final centerX = panel.left + pyInt(panel.width / 2);
    final x = centerX - pyInt(total / 2);
    final y = panel.bottom - math.max(btnH + 14, pyInt(panel.height * 0.25));
    againButton = Rect.fromLTWH(x, y, btnW, btnH);
    menuButtonBig = Rect.fromLTWH(x + btnW + gap, y, btnW, btnH);
  }

  /// Vertical position of a line of text inside the winner panel.
  double winnerTextPos(double fraction) =>
      winnerPanel.top + pyInt(winnerPanel.height * fraction);
}

/// Geometry of the menu screens (port of `MenuLayout`).
class MenuLayout extends DominoLayout {
  MenuLayout(super.width, super.height) {
    margin = clampD(pyRound(math.min(w, h) * 0.06), 14, 70);
    friezeH = clampD(pyRound(52 * sy), 26, 70);
    buttonW = clampD(pyInt(w * (portrait ? 0.82 : 0.30)), 240, 420);
    buttonH = clampD(pyRound(62 * ui), 48, 84);
    gap = clampD(pyRound(18 * ui), 10, 26);
    titleSize = clampD(pyRound(96 * ui), 34, 110);
    headingSize = clampD(pyRound(52 * ui), 22, 58);
  }

  late double margin;
  late double friezeH;
  late double buttonW;
  late double buttonH;
  late double gap;
  late double titleSize;
  late double headingSize;

  /// (eye_center_y, title_y, subtitle_y) of the splash/main screens.
  (double eyeY, double titleY, double subtitleY) titlePositions() {
    if (portrait) {
      return (pyInt(h * 0.09), pyInt(h * 0.145), pyInt(h * 0.195));
    }
    return (pyInt(h * 0.164), pyInt(h * 0.292), pyInt(h * 0.364));
  }

  double eyeWidth() => clampD(pyRound(150 * ui), 70, 220);

  double get headingY => pyInt(h * (portrait ? 0.12 : 0.21));

  List<Rect> splashButtons() {
    final height = clampD(pyRound(76 * ui), 54, 92);
    return [centered(pyInt(h * 0.65), buttonW, height)];
  }

  List<Rect> mainButtons() {
    final total = 4 * buttonH + 3 * gap;
    var y0 = pyInt(h * (portrait ? 0.34 : 0.40));
    y0 = math.min(y0, h - margin - friezeH - total);
    return [
      for (var i = 0; i < 4; i++)
        centered(pyInt(y0 + i * (buttonH + gap)), buttonW, buttonH),
    ];
  }

  List<Rect> difficultyButtons() {
    final width = clampD(pyInt(w * (portrait ? 0.82 : 0.33)), 240, 420);
    final y0 = pyInt(h * (portrait ? 0.30 : 0.33));
    return [
      for (var i = 0; i < 2; i++)
        centered(pyInt(y0 + i * (buttonH + gap)), width, buttonH),
    ];
  }

  Rect backButton() {
    final width = clampD(pyInt(w * 0.18), 170, 240);
    final height = math.max(48.0, pyRound(54 * ui));
    return centered(pyInt(h - margin - height), width, height);
  }

  /// Rects of the five target-score buttons (same order as `targetScores`).
  List<Rect> targetGrid() {
    const count = 5;
    final int cols;
    if (w >= 1000) {
      cols = 5;
    } else if (w >= 520) {
      cols = 3;
    } else {
      cols = 2;
    }
    final rows = (count + cols - 1) ~/ cols;
    final gridGap = clampD(pyInt(gap * 1.1), 10, 30);
    final desc = font(18); // room for the description under every row
    final width = math.min(
      190.0,
      ((w - 2 * margin - (cols - 1) * gridGap) / cols).floorToDouble(),
    );
    final height = clampD(pyRound(84 * ui), 54, 100);
    final rowStep = height + gridGap + desc;
    final totalH = rows * height + (rows - 1) * (gridGap + desc);
    var y0 = pyInt(h * (portrait ? 0.30 : 0.40));
    y0 = math.min(y0, h - margin - friezeH - totalH - 60);
    final rects = <Rect>[];
    for (var i = 0; i < count; i++) {
      final row = i ~/ cols;
      final col = i % cols;
      final inRow = math.min(cols, count - row * cols);
      final rowW = inRow * width + (inRow - 1) * gridGap;
      final x0 = ((w - rowW) / 2).floorToDouble();
      rects.add(
        Rect.fromLTWH(
          x0 + col * (width + gridGap),
          y0 + row * rowStep,
          width,
          height,
        ),
      );
    }
    return rects;
  }

  Offset targetHelpPos() =>
      Offset((w / 2).floorToDouble(), headingY + headingSize + font(14));

  List<Offset> targetDescPositions() => [
    for (final r in targetGrid())
      Offset(r.left + pyInt(r.width / 2), r.bottom + font(10)),
  ];

  Rect rulesPanel() {
    if (portrait) {
      return Rect.fromLTWH(
        margin,
        pyInt(h * 0.16),
        w - 2 * margin,
        pyInt(h * 0.64),
      );
    }
    return Rect.fromLTWH(
      pyInt(w * 0.156),
      pyInt(h * 0.26),
      pyInt(w * 0.688),
      pyInt(h * 0.53),
    );
  }
}
