import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/layout.dart';
import '../core/theme.dart';
import '../game/board_layout.dart';
import '../game/domino_tile.dart';
import '../services/game_controller.dart';
import 'game_geometry.dart';

// ----------------------------------------------------------------- helpers
void paintVerticalGradient(Canvas canvas, Rect rect, Color top, Color bottom) {
  if (rect.isEmpty) return;
  final paint = Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [top, bottom],
    ).createShader(rect);
  canvas.drawRect(rect, paint);
}

Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Paint _fill(Color color) => Paint()
  ..color = color
  ..style = PaintingStyle.fill;

void _polyline(Canvas canvas, List<Offset> points, Paint paint) {
  if (points.isEmpty) return;
  final path = Path()..moveTo(points.first.dx, points.first.dy);
  for (final point in points.skip(1)) {
    path.lineTo(point.dx, point.dy);
  }
  canvas.drawPath(path, paint);
}

/// The Egyptian ankh (symbol of life), port of `draw_ankh`.
void paintAnkh(
  Canvas canvas,
  double cx,
  double cy,
  double size, {
  Color color = AppColors.gold,
  double? width,
}) {
  final w = width ?? math.max(2.0, size / 6);
  final paint = _stroke(color, w);
  final r = size * 0.28;
  final ringCenter = Offset(cx, cy - size * 0.28);
  canvas.drawCircle(ringCenter, r, paint);
  canvas.drawLine(
    Offset(cx, cy - size * 0.28 + r),
    Offset(cx, cy + size * 0.5),
    paint,
  );
  canvas.drawLine(
    Offset(cx - size * 0.3, cy + size * 0.02),
    Offset(cx + size * 0.3, cy + size * 0.02),
    paint,
  );
}

/// A simplified Eye of Horus, port of `draw_eye_of_horus`.
void paintEyeOfHorus(
  Canvas canvas,
  double cx,
  double cy,
  double w, {
  Color color = AppColors.gold,
}) {
  final h = w * 0.42;
  final lw = math.max(2.0, (w * 0.035).floorToDouble());

  final top = <Offset>[];
  final bottom = <Offset>[];
  for (var t = 0; t <= 20; t++) {
    final x = cx - w / 2 + w * t / 20;
    top.add(Offset(x, cy - math.sin(math.pi * t / 20) * h * 0.55));
    bottom.add(Offset(x, cy + math.sin(math.pi * t / 20) * h * 0.3));
  }
  _polyline(canvas, top, _stroke(color, lw + 1));
  _polyline(canvas, bottom, _stroke(color, lw));

  canvas.drawCircle(Offset(cx, cy), h * 0.3, _fill(color));
  canvas.drawCircle(Offset(cx, cy), h * 0.15, _fill(AppColors.lapisDark));

  final brow = <Offset>[];
  for (var t = 0; t <= 20; t++) {
    final x = cx - w / 2 + w * t / 20;
    brow.add(Offset(x, cy - h * 0.85 - math.sin(math.pi * t / 20) * h * 0.2));
  }
  _polyline(canvas, brow, _stroke(color, lw));

  canvas.drawLine(
    Offset(cx - w * 0.1, cy + h * 0.3),
    Offset(cx - w * 0.15, cy + h * 0.9),
    _stroke(color, lw + 1),
  );
  canvas.drawLine(
    Offset(cx - w * 0.15, cy + h * 0.9),
    Offset(cx - w * 0.3, cy + h * 0.9),
    _stroke(color, lw + 1),
  );
  canvas.drawCircle(
    Offset(cx - w * 0.38, cy + h * 0.9),
    h * 0.16,
    _stroke(color, lw),
  );
  canvas.drawLine(
    Offset(cx + w / 2, cy),
    Offset(cx + w * 0.62, cy + h * 0.5),
    _stroke(color, lw + 1),
  );
}

/// Lotus flower, port of `draw_lotus`.
void paintLotus(
  Canvas canvas,
  double cx,
  double cy,
  double size, {
  Color color = AppColors.turquoise,
}) {
  final outline = _stroke(AppColors.goldDark, 1);
  for (final ang in const [-50.0, -25.0, 0.0, 25.0, 50.0]) {
    final a = (ang - 90) * math.pi / 180;
    final tip = Offset(cx + math.cos(a) * size, cy + math.sin(a) * size);
    final left = Offset(
      cx + math.cos(a - 0.35) * size * 0.45,
      cy + math.sin(a - 0.35) * size * 0.45,
    );
    final right = Offset(
      cx + math.cos(a + 0.35) * size * 0.45,
      cy + math.sin(a + 0.35) * size * 0.45,
    );
    final path = Path()
      ..moveTo(cx, cy)
      ..lineTo(left.dx, left.dy)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo(right.dx, right.dy)
      ..close();
    canvas.drawPath(path, _fill(color));
    canvas.drawPath(path, outline);
  }
}

/// Decorative band: gold lines, ankhs, lotus flowers and zig-zag water.
void paintFrieze(
  Canvas canvas,
  Rect rect, {
  Color base = AppColors.lapisDark,
  Color line = AppColors.gold,
}) {
  canvas.drawRect(rect, _fill(base));
  canvas.drawLine(
    Offset(rect.left, rect.top + 3),
    Offset(rect.right, rect.top + 3),
    _stroke(line, 2),
  );
  canvas.drawLine(
    Offset(rect.left, rect.bottom - 4),
    Offset(rect.right, rect.bottom - 4),
    _stroke(line, 2),
  );
  final step = math.max(rect.height + 14, 40.0);
  final mid = rect.center.dy;
  var i = 0;
  for (var x = rect.left + step / 2; x < rect.right; x += step) {
    if (i % 3 == 0) {
      paintAnkh(canvas, x, mid, rect.height * 0.55, color: line, width: 2);
    } else if (i % 3 == 1) {
      paintLotus(canvas, x, mid + rect.height * 0.25, rect.height * 0.4);
    } else {
      final points = <Offset>[
        for (var k = 0; k < 5; k++)
          Offset(x - 14 + k * 7, mid + (k.isEven ? -5 : 5)),
      ];
      _polyline(canvas, points, _stroke(AppColors.turquoise, 2));
    }
    i += 1;
  }
}

/// Menu background: desert sunset, sun disc, pyramids and the Nile.
void paintPyramidsScene(Canvas canvas, Size size) {
  final w = size.width;
  final h = size.height;
  final k = math.max(0.35, math.min(w / 1280, h / 720));

  paintVerticalGradient(
    canvas,
    Offset.zero & size,
    const Color.fromARGB(255, 20, 30, 80),
    const Color.fromARGB(255, 236, 160, 80),
  );

  final sun = Offset(w * 0.72, h * 0.58);
  for (final entry in const [(190.0, 30), (150.0, 50), (110.0, 90)]) {
    final r = math.max(6.0, (entry.$1 * k).roundToDouble());
    canvas.drawCircle(sun, r, _fill(Color.fromARGB(entry.$2, 255, 210, 120)));
  }
  canvas.drawCircle(
    sun,
    math.max(8, (80 * k).roundToDouble()),
    _fill(const Color.fromARGB(255, 255, 226, 140)),
  );

  canvas.drawRect(
    Rect.fromLTWH(0, h * 0.66, w, h * 0.34),
    _fill(AppColors.sandDark),
  );

  const pyramids = [
    (0.18, 360.0, 250.0, Color.fromARGB(255, 170, 130, 75)),
    (0.34, 250.0, 170.0, Color.fromARGB(255, 150, 112, 62)),
    (0.05, 190.0, 120.0, Color.fromARGB(255, 130, 96, 52)),
  ];
  for (final p in pyramids) {
    final x = w * p.$1;
    final bw = math.max(6.0, (p.$2 * k).roundToDouble());
    final bh = math.max(4.0, (p.$3 * k).roundToDouble());
    final baseY = h * 0.68;
    final apex = Offset(x + bw / 2, baseY - bh);
    final left = Offset(x, baseY);
    final right = Offset(x + bw, baseY);
    final path = Path()
      ..moveTo(left.dx, left.dy)
      ..lineTo(apex.dx, apex.dy)
      ..lineTo(right.dx, right.dy)
      ..close();
    canvas.drawPath(path, _fill(p.$4));

    final shaded = Color.fromARGB(
      255,
      (p.$4.r * 255 * 0.72).round(),
      (p.$4.g * 255 * 0.72).round(),
      (p.$4.b * 255 * 0.72).round(),
    );
    final shadePath = Path()
      ..moveTo(apex.dx, apex.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(x + bw / 2 + 6, baseY)
      ..close();
    canvas.drawPath(shadePath, _fill(shaded));
  }

  final nile = Rect.fromLTWH(0, h * 0.84, w, h * 0.16);
  paintVerticalGradient(
    canvas,
    nile,
    const Color.fromARGB(255, 40, 120, 150),
    const Color.fromARGB(255, 14, 60, 100),
  );
  for (var row = 0; row < 3; row++) {
    final points = <Offset>[];
    final y = nile.top + 14 + row * 18;
    for (var x = 0.0; x < w; x += 8) {
      points.add(Offset(x, y + math.sin((x + row * 30) / 22) * 3));
    }
    _polyline(
      canvas,
      points,
      _stroke(const Color.fromARGB(255, 150, 210, 220), 1),
    );
  }
}

/// Reusable translucent rounded panel with gold border.
void paintPanel(
  Canvas canvas,
  Rect rect, {
  Color color = const Color.fromARGB(190, 10, 20, 55),
  Color border = AppColors.gold,
  double radius = 14,
  double borderWidth = 2,
}) {
  final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
  canvas.drawRRect(rrect, _fill(color));
  canvas.drawRRect(rrect, _stroke(border, borderWidth));
}

/// Draw the pips of one half of a tile inside [rect].
void _paintHalf(Canvas canvas, Rect rect, int number) {
  final pips = pipGrid[number];
  final color = pipColors[number];
  if (pips == null || color == null) return;
  final cell = math.min(rect.width, rect.height) / 3.3;
  final radius = math.max(2.0, (cell * 0.2).floorToDouble());
  final ox = rect.center.dx - cell;
  final oy = rect.center.dy - cell;
  for (final pip in pips) {
    final center = Offset(ox + pip.$1 * cell, oy + pip.$2 * cell);
    canvas.drawCircle(center, radius, _fill(color));
    canvas.drawCircle(
      center + const Offset(-1, -1),
      math.max(1.0, radius / 3),
      _fill(AppColors.white),
    );
  }
}

/// Draw an ivory tile with a gold frame and optional glow (port of `draw_tile`).
void paintTile(
  Canvas canvas,
  Rect rect,
  int first,
  int second,
  bool horizontal, {
  bool dim = false,
  Color? glow,
}) {
  final short = math.min(rect.width, rect.height);
  final border = math.max(1.0, math.min(3.0, (short / 14).floorToDouble()));
  final radius = math.max(3.0, math.min(8.0, (short / 5).floorToDouble()));
  final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

  if (glow != null) {
    final inflateBy = math.max(
      4.0,
      math.min(14.0, (short / 4).floorToDouble()),
    );
    final halo = RRect.fromRectAndRadius(
      rect.inflate(inflateBy),
      Radius.circular(radius + 2),
    );
    canvas.drawRRect(halo, _stroke(glow, math.max(1.0, border)));
  }

  final shadowOffset = math.max(1.0, (short / 14).floorToDouble());
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      rect.shift(Offset(shadowOffset, shadowOffset)),
      Radius.circular(radius),
    ),
    _fill(const Color(0xFF000000)),
  );
  canvas.drawRRect(rrect, _fill(AppColors.ivory));
  canvas.drawRRect(rrect, _stroke(AppColors.gold, border));

  final inset = math.max(2.0, border + 2);
  late final Rect halfA;
  late final Rect halfB;
  if (horizontal) {
    halfA = Rect.fromLTWH(rect.left, rect.top, rect.width / 2, rect.height);
    halfB = Rect.fromLTWH(
      rect.center.dx,
      rect.top,
      rect.width / 2,
      rect.height,
    );
    canvas.drawLine(
      Offset(rect.center.dx, rect.top + inset),
      Offset(rect.center.dx, rect.bottom - inset),
      _stroke(AppColors.goldDark, math.max(1.0, border - 1)),
    );
    canvas.drawCircle(
      rect.center,
      math.max(1.0, border),
      _fill(AppColors.gold),
    );
  } else {
    halfA = Rect.fromLTWH(rect.left, rect.top, rect.width, rect.height / 2);
    halfB = Rect.fromLTWH(
      rect.left,
      rect.center.dy,
      rect.width,
      rect.height / 2,
    );
    canvas.drawLine(
      Offset(rect.left + inset, rect.center.dy),
      Offset(rect.right - inset, rect.center.dy),
      _stroke(AppColors.goldDark, math.max(1.0, border - 1)),
    );
    canvas.drawCircle(
      rect.center,
      math.max(1.0, border),
      _fill(AppColors.gold),
    );
  }

  _paintHalf(canvas, halfA, first);
  _paintHalf(canvas, halfB, second);

  if (dim) {
    canvas.drawRRect(rrect, _fill(const Color.fromARGB(140, 20, 20, 40)));
  }
}

/// Face-down tile: lapis lazuli with a gold ankh (port of `draw_tile_back`).
void paintTileBack(Canvas canvas, Rect rect) {
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      rect.shift(const Offset(3, 4)),
      const Radius.circular(8),
    ),
    _fill(const Color(0xFF000000)),
  );
  final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(8));
  canvas.drawRRect(rrect, _fill(AppColors.lapis));
  canvas.drawRRect(rrect, _stroke(AppColors.gold, 2));
  final inner = rect.deflate(5);
  if (inner.width > 2 && inner.height > 2) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(inner, Radius.circular(6)),
      _stroke(AppColors.lapisLight, 1),
    );
    paintAnkh(
      canvas,
      rect.center.dx,
      rect.center.dy,
      math.min(rect.width, rect.height) * 0.6,
      color: AppColors.gold,
      width: 2,
    );
  } else {
    // Very small deco tiles still get an ankh.
    paintAnkh(
      canvas,
      rect.center.dx,
      rect.center.dy,
      math.min(rect.width, rect.height) * 0.6,
      color: AppColors.gold,
      width: 1.5,
    );
  }
}

/// Paints a decorative frieze band filling its size (winner/handover overlays).
class FriezePainter extends CustomPainter {
  const FriezePainter({
    this.base = AppColors.lapisDark,
    this.line = AppColors.gold,
  });

  final Color base;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    paintFrieze(canvas, Offset.zero & size, base: base, line: line);
  }

  @override
  bool shouldRepaint(covariant FriezePainter oldDelegate) =>
      oldDelegate.base != base || oldDelegate.line != line;
}

// ------------------------------------------------------------------ menu
class MenuScenePainter extends CustomPainter {
  MenuScenePainter({required this.layout, required this.showEye});

  final MenuLayout layout;
  final bool showEye;

  @override
  void paint(Canvas canvas, Size size) {
    paintPyramidsScene(canvas, size);
    paintFrieze(canvas, Rect.fromLTWH(0, 0, layout.w, layout.friezeH));
    paintFrieze(
      canvas,
      Rect.fromLTWH(0, layout.h - layout.friezeH, layout.w, layout.friezeH),
    );
    if (showEye) {
      final (eyeY, _, _) = layout.titlePositions();
      paintEyeOfHorus(canvas, layout.w / 2, eyeY, layout.eyeWidth());
    }
  }

  @override
  bool shouldRepaint(covariant MenuScenePainter oldDelegate) =>
      oldDelegate.layout.w != layout.w ||
      oldDelegate.layout.h != layout.h ||
      oldDelegate.showEye != showEye;
}

// ------------------------------------------------------------------ game
class GameScenePainter extends CustomPainter {
  GameScenePainter({
    required this.layout,
    required this.tiles,
    required this.boardLayout,
    required this.anim,
    required this.glowingSides,
    required this.boneyardCount,
    required this.showDrawOffer,
    required this.handTiles,
    required this.opponentBackCount,
    required this.animProgressGetter,
    required this.nowMsGetter,
    super.repaint,
  });

  final GameLayout layout;
  final List<DominoTile> tiles;
  final BoardLayoutResult boardLayout;
  final TileAnimation? anim;
  final List<String> glowingSides;
  final int boneyardCount;
  final bool showDrawOffer;
  final List<HandTileView> handTiles;

  /// Number of face-down opponent tiles shown in the landscape info row.
  final int opponentBackCount;
  final double Function() animProgressGetter;
  final int Function() nowMsGetter;

  double get _slotPulse => 0.5 + 0.5 * math.sin(nowMsGetter() / 160);
  double get _drawPulse => 0.5 + 0.5 * math.sin(nowMsGetter() / 150);

  @override
  void paint(Canvas canvas, Size size) {
    final w = layout.w;
    final h = layout.h;

    // Background, shelf and top frieze.
    paintVerticalGradient(
      canvas,
      Rect.fromLTWH(0, 0, w, h),
      const Color.fromARGB(255, 58, 44, 30),
      const Color.fromARGB(255, 24, 18, 14),
    );
    final shelf = Rect.fromLTWH(0, layout.shelfY, w, h - layout.shelfY);
    paintVerticalGradient(
      canvas,
      shelf,
      AppColors.sand,
      const Color.fromARGB(255, 150, 120, 75),
    );
    canvas.drawLine(
      Offset(0, layout.shelfY),
      Offset(w, layout.shelfY),
      _stroke(AppColors.gold, math.max(2, (w / 320).floorToDouble())),
    );
    paintFrieze(canvas, Rect.fromLTWH(0, 0, w, layout.friezeH));

    _paintTable(canvas);
    _paintOpponentBacks(canvas);
    _paintBoard(canvas);
    _paintBoneyard(canvas);
    _paintHand(canvas);
  }

  void _paintOpponentBacks(Canvas canvas) {
    if (layout.portrait || opponentBackCount <= 0) return;
    final short = layout.oppShort;
    final step = short + math.max(3.0, (short / 5).floorToDouble());
    final total = opponentBackCount * step - (step - short);
    final x0 = (layout.w / 2).floorToDouble() - (total / 2).floorToDouble();
    for (var i = 0; i < opponentBackCount; i++) {
      paintTileBack(
        canvas,
        Rect.fromLTWH(x0 + i * step, layout.oppRowY, short, short * 2),
      );
    }
  }

  void _paintTable(Canvas canvas) {
    final table = layout.table;
    final radius = math.max(
      8.0,
      math.min(22.0, (table.height / 14).floorToDouble()),
    );
    final rrect = RRect.fromRectAndRadius(table, Radius.circular(radius));

    canvas.save();
    canvas.clipRRect(rrect);
    paintVerticalGradient(
      canvas,
      table,
      const Color.fromARGB(255, 24, 98, 122),
      const Color.fromARGB(255, 10, 50, 78),
    );

    final latticePaint = _stroke(const Color.fromARGB(14, 255, 255, 255), 1);
    final cell = math.max(22.0, (table.width / 24).floorToDouble());
    for (var k = -table.height; k < table.width; k += cell) {
      canvas.drawLine(
        Offset(table.left + k, table.top),
        Offset(table.left + k + table.height, table.bottom),
        latticePaint,
      );
      canvas.drawLine(
        Offset(table.left + k + table.height, table.top),
        Offset(table.left + k, table.bottom),
        latticePaint,
      );
    }
    canvas.restore();

    canvas.drawRRect(
      rrect,
      _stroke(
        AppColors.gold,
        math.max(2.0, math.min(5.0, (table.height / 80).floorToDouble())),
      ),
    );
    final inner = table.deflate(8);
    if (inner.width > 0 && inner.height > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          inner,
          Radius.circular(math.max(4.0, radius - 4)),
        ),
        _stroke(AppColors.goldDark, 2),
      );
    }

    final cornerR = math.max(
      10.0,
      math.min(22.0, (table.height / 16).floorToDouble()),
    );
    for (final corner in [
      table.topLeft,
      table.topRight,
      table.bottomLeft,
      table.bottomRight,
    ]) {
      canvas.drawCircle(corner, cornerR, _fill(AppColors.lapisDark));
      canvas.drawCircle(corner, cornerR, _stroke(AppColors.gold, 3));
      paintAnkh(
        canvas,
        corner.dx,
        corner.dy,
        cornerR,
        color: AppColors.gold,
        width: 2,
      );
    }
  }

  void _paintBoard(Canvas canvas) {
    if (tiles.isEmpty) return;
    final placed = boardLayout.placed;
    int? animIndex;
    if (anim != null) {
      animIndex = anim!.side == 'right' ? tiles.length - 1 : 0;
    }
    final count = math.min(tiles.length, placed.length);
    for (var i = 0; i < count; i++) {
      final tile = tiles[i];
      final p = placed[i];
      var rect = p.rect;
      if (i == animIndex) {
        final t = animProgressGetter().clamp(0.0, 1.0);
        final eased = 1 - math.pow(1 - t, 3);
        final from = (anim!.fromTopCenter || anim!.from == null)
            ? Offset(layout.w / 2, layout.friezeH + 10)
            : anim!.from!;
        rect = Rect.fromLTWH(
          from.dx + (rect.left - from.dx) * eased,
          from.dy + (rect.top - from.dy) * eased,
          rect.width,
          rect.height,
        );
      }

      var a = tile.left;
      var b = tile.right;
      if (p.swapped) {
        final tmp = a;
        a = b;
        b = tmp;
      }
      paintTile(canvas, rect, a, b, p.horizontal);
    }

    if (glowingSides.isNotEmpty) {
      final pulse = _slotPulse;
      for (final side in glowingSides) {
        final r = boardLayout.slots[side];
        if (r == null) continue;
        final rrect = RRect.fromRectAndRadius(r, const Radius.circular(8));
        final alpha = ((60 + 80 * pulse).round()).clamp(0, 255);
        canvas.drawRRect(rrect, _fill(Color.fromARGB(alpha, 245, 215, 110)));
        canvas.drawRRect(rrect, _stroke(AppColors.goldLight, 3));
      }
    }
  }

  void _paintBoneyard(Canvas canvas) {
    final rect = layout.boneyard;
    final margin = math.max(8.0, layout.font(12));
    paintPanel(canvas, rect, color: const Color.fromARGB(200, 8, 22, 60));

    final count = boneyardCount;
    if (layout.portrait) {
      final short = math.max(
        12.0,
        ((rect.height - 2 * margin) / 2).floorToDouble(),
      );
      final offset = math.max(2.0, (short / 6).floorToDouble());
      final centerY = rect.top + (rect.height / 2).floorToDouble();
      for (var k = 0; k < math.min(count, 4); k++) {
        paintTileBack(
          canvas,
          Rect.fromLTWH(
            rect.left + margin + k * offset,
            centerY - short,
            short,
            short * 2,
          ),
        );
      }
    } else {
      final cx = rect.left + (rect.width / 2).floorToDouble();
      final tileW = (rect.width * 0.49).floorToDouble();
      final tileH = (tileW * 1.53).floorToDouble();
      final cy = rect.top + (rect.height * 0.335).floorToDouble();
      for (var k = 0; k < math.min(count, 4); k++) {
        paintTileBack(
          canvas,
          Rect.fromLTWH(
            cx - (tileW / 2).floorToDouble() + k * 5,
            cy - (tileH / 2).floorToDouble() - k * 5,
            tileW,
            tileH,
          ),
        );
      }
    }

    if (showDrawOffer) {
      final pulse = _drawPulse;
      final r = rect.inflate(3);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(16)),
        _stroke(AppColors.goldLight, (3 + 3 * pulse).roundToDouble()),
      );
    }
  }

  void _paintHand(Canvas canvas) {
    for (final view in handTiles) {
      paintTile(
        canvas,
        view.rect,
        view.tile.left,
        view.tile.right,
        false,
        dim: view.dim,
        glow: view.glow,
      );
    }
  }

  @override
  bool shouldRepaint(covariant GameScenePainter oldDelegate) => true;
}
