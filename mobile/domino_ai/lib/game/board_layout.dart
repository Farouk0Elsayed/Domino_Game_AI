import 'dart:math' as math;
import 'dart:ui';

import '../core/layout.dart';
import 'domino_tile.dart';

const int turnTiles = 2;
const bool vAOnTop = true;

class PlacedBoardTile {
  const PlacedBoardTile({
    required this.rect,
    required this.swapped,
    required this.horizontal,
  });

  final Rect rect;
  final bool swapped;
  final bool horizontal;

  PlacedBoardTile shifted(double dy) => PlacedBoardTile(
    rect: rect.shift(Offset(0, dy)),
    swapped: swapped,
    horizontal: horizontal,
  );
}

class BoardLayoutResult {
  const BoardLayoutResult({required this.placed, required this.slots});

  final List<PlacedBoardTile> placed;

  /// Last cell of each arm: where the next tile would be placed.
  final Map<String, Rect> slots;

  BoardLayoutResult shifted(double dy) => BoardLayoutResult(
    placed: [for (final p in placed) p.shifted(dy)],
    slots: {
      for (final entry in slots.entries)
        entry.key: entry.value.shift(Offset(0, dy)),
    },
  );
}

class _ArmEntry {
  const _ArmEntry(this.rect, this.swapped, this.horizontal);

  final Rect rect;
  final bool swapped;
  final bool horizontal;
}

class _TryResult {
  const _TryResult(this.placed, this.slots);

  final List<PlacedBoardTile> placed;
  final Map<String, Rect> slots;

  _TryResult shifted(double dy) => _TryResult(
    [for (final p in placed) p.shifted(dy)],
    {
      for (final entry in slots.entries)
        entry.key: entry.value.shift(Offset(0, dy)),
    },
  );
}

/// Responsive snake layout for the domino chain (port of `_layout_arm`,
/// `_try_layout` and `_layout_board` from `gui/game_screen.py`).
class BoardLayoutSolver {
  String? _cacheKey;
  BoardLayoutResult? _cached;

  /// Python/Pygame integer half (`value // 2`) for non-negative values.
  static double _half(double value) => (value / 2).floorToDouble();

  static bool _containsRect(Rect outer, Rect inner) =>
      inner.left >= outer.left &&
      inner.top >= outer.top &&
      inner.right <= outer.right &&
      inner.bottom <= outer.bottom;

  static bool _overlaps(Rect a, Rect b) =>
      a.left < b.right &&
      a.right > b.left &&
      a.top < b.bottom &&
      a.bottom > b.top;

  static bool _nextRowHasDouble(
    List<DominoTile> tiles,
    int start,
    int direction,
    double edge,
    double xMin,
    double xMax,
    double longSide,
    double shortSide,
  ) {
    var currentEdge = edge;
    for (var i = start; i < tiles.length; i++) {
      final tile = tiles[i];
      final width = tile.isDouble ? shortSide : longSide;
      final newEdge = currentEdge + direction * width;
      if (direction == 1) {
        if (newEdge + shortSide > xMax) return false;
      } else {
        if (newEdge - shortSide < xMin) return false;
      }
      if (tile.isDouble) return true;
      currentEdge = newEdge;
    }
    return false;
  }

  static List<_ArmEntry> _layoutArm({
    required List<DominoTile> tiles,
    required Rect startRect,
    required String arm,
    required double longSide,
    required double shortSide,
    required double xMin,
    required double xMax,
    required double playAreaBottom,
    bool firstRowDouble = false,
  }) {
    final L = longSide;
    final S = shortSide;
    var direction = arm == 'right' ? 1 : -1;
    var edge = direction == 1 ? startRect.right : startRect.left;
    // Pygame Rect.centery is `top + height // 2` (integer floor division),
    // not the floating-point center used by Flutter's Rect.center.
    var centerY = startRect.top + _half(startRect.height);
    var turnLeft = 0;
    var verticalX = 0.0;
    var verticalTop = 0.0;
    var rowHasDouble = firstRowDouble;
    final out = <_ArmEntry>[];

    for (var i = 0; i < tiles.length; i++) {
      final tile = tiles[i];

      if (turnLeft == 0) {
        final horizontal = !tile.isDouble;
        final w = horizontal ? L : S;
        final h = horizontal ? S : L;
        final newEdge = edge + direction * w;
        final fits = direction == 1 ? newEdge + S <= xMax : newEdge - S >= xMin;

        if (fits) {
          final left = direction == 1 ? edge : edge - w;
          final r = Rect.fromLTWH(left, centerY - _half(h), w, h);
          edge = newEdge;
          if (!horizontal) rowHasDouble = true;
          out.add(
            _ArmEntry(r, (direction == 1) != (arm == 'right'), horizontal),
          );
          continue;
        }

        // A corner must have room for all vertical turn tiles and enough
        // clearance for the following row.
        final cornerTop = centerY - _half(S);
        final requiredHeight = turnTiles * L + S;
        if (cornerTop + requiredHeight > playAreaBottom) {
          // Keep a candidate outside the area; the layout search will retry
          // with smaller tiles.
          final left = direction == 1 ? edge : edge - w;
          final r = Rect.fromLTWH(left, centerY - _half(h), w, h);
          edge = newEdge;
          out.add(
            _ArmEntry(r, (direction == 1) != (arm == 'right'), horizontal),
          );
          continue;
        }

        verticalX = direction == 1 ? edge : edge - S;
        verticalTop = cornerTop;
        turnLeft = turnTiles;
      }

      // Vertical tiles form the corner column.
      final r = Rect.fromLTWH(verticalX, verticalTop, S, L);
      verticalTop = r.bottom;
      turnLeft -= 1;
      out.add(_ArmEntry(r, (arm == 'right') != vAOnTop, false));

      if (turnLeft == 0) {
        centerY = r.bottom - _half(S);
        if (rowHasDouble) centerY += _half(S);
        direction = -direction;
        edge = direction == 1 ? r.right : r.left;

        if (_nextRowHasDouble(
          tiles,
          i + 1,
          direction,
          edge,
          xMin,
          xMax,
          L,
          S,
        )) {
          centerY += _half(S);
        }
        rowHasDouble = false;
      }
    }
    return out;
  }

  static _TryResult? _tryLayout({
    required List<DominoTile> tiles,
    required DominoTile fake,
    required double longSide,
    required int startIndex,
    required Rect playArea,
    required bool half,
    required bool force,
  }) {
    final L = longSide;
    final S = _half(L);
    final gap = math.max(6.0, (S / 6).floorToDouble());
    final mid = playArea.left + _half(playArea.width);

    final rightXMin = half ? mid + gap : playArea.left;
    final rightXMax = playArea.right;
    final leftXMin = playArea.left;
    final leftXMax = half ? mid - gap : playArea.right;

    final first = tiles[startIndex];
    final firstHorizontal = !first.isDouble;
    final w = firstHorizontal ? L : S;
    final h = firstHorizontal ? S : L;

    // Pygame: start.centerx = mid; start.centery = top + S + 6, which sets
    // the top-left corner using integer floor division.
    final start = Rect.fromLTWH(
      mid - _half(w),
      (playArea.top + S + 6) - _half(h),
      w,
      h,
    );

    final rightTiles = <DominoTile>[...tiles.sublist(startIndex + 1), fake];
    final leftTiles = <DominoTile>[
      ...tiles.sublist(0, startIndex).reversed,
      fake,
    ];

    final right = _layoutArm(
      tiles: rightTiles,
      startRect: start,
      arm: 'right',
      longSide: L,
      shortSide: S,
      xMin: rightXMin,
      xMax: rightXMax,
      playAreaBottom: playArea.bottom,
      firstRowDouble: first.isDouble,
    );
    final left = _layoutArm(
      tiles: leftTiles,
      startRect: start,
      arm: 'left',
      longSide: L,
      shortSide: S,
      xMin: leftXMin,
      xMax: leftXMax,
      playAreaBottom: playArea.bottom,
      firstRowDouble: first.isDouble,
    );

    if (!force) {
      final allRects = <Rect>[
        start,
        ...right.map((e) => e.rect),
        ...left.map((e) => e.rect),
      ];
      for (final r in allRects) {
        if (!_containsRect(playArea, r)) return null;
      }
      for (var i = 0; i < allRects.length; i++) {
        for (var j = i + 1; j < allRects.length; j++) {
          if (_overlaps(allRects[i], allRects[j])) return null;
        }
      }
    }

    final placed = <PlacedBoardTile>[
      for (final entry in left.sublist(0, left.length - 1).reversed)
        PlacedBoardTile(
          rect: entry.rect,
          swapped: entry.swapped,
          horizontal: entry.horizontal,
        ),
      PlacedBoardTile(rect: start, swapped: false, horizontal: firstHorizontal),
      for (final entry in right.sublist(0, right.length - 1))
        PlacedBoardTile(
          rect: entry.rect,
          swapped: entry.swapped,
          horizontal: entry.horizontal,
        ),
    ];

    return _TryResult(placed, {
      'right': right.last.rect,
      'left': left.last.rect,
    });
  }

  /// Layout the chain for [tiles] with [startIndex] inside [layout].
  /// Results are cached because the chain only changes after a move.
  BoardLayoutResult solve({
    required List<DominoTile> tiles,
    required int startIndex,
    required GameLayout layout,
  }) {
    if (tiles.isEmpty) return const BoardLayoutResult(placed: [], slots: {});

    final playArea = layout.playArea;
    final key =
        '${tiles.map((t) => '${t.left}-${t.right}').join(',')}|$startIndex|'
        '${playArea.left},${playArea.top},${playArea.width},${playArea.height}|'
        '${layout.tileMax},${layout.tileMin},${layout.tileStep}';
    if (_cacheKey == key && _cached != null) return _cached!;

    const fake = DominoTile(0, 1);
    _TryResult? result;

    // Compact layout is the first choice at every chain length.
    // Full-width layout remains a fallback if compact cannot fit.
    for (
      var L = layout.tileMax;
      L >= layout.tileMin - 1e-6;
      L -= layout.tileStep
    ) {
      result = _tryLayout(
        tiles: tiles,
        fake: fake,
        longSide: L,
        startIndex: startIndex,
        playArea: playArea,
        half: true,
        force: false,
      );
      result ??= _tryLayout(
        tiles: tiles,
        fake: fake,
        longSide: L,
        startIndex: startIndex,
        playArea: playArea,
        half: false,
        force: false,
      );
      if (result != null) break;
    }

    final chosen =
        result ??
        _tryLayout(
          tiles: tiles,
          fake: fake,
          longSide: layout.tileMin,
          startIndex: startIndex,
          playArea: playArea,
          half: true,
          force: true,
        )!;

    // Center the complete chain vertically inside the play area.
    final rects = <Rect>[
      ...chosen.placed.map((p) => p.rect),
      ...chosen.slots.values,
    ];
    final top = rects.map((r) => r.top).reduce(math.min);
    final bottom = rects.map((r) => r.bottom).reduce(math.max);
    final shift = ((playArea.top + playArea.bottom - top - bottom) / 2)
        .floorToDouble();
    final moved = chosen.shifted(shift);
    final centered = BoardLayoutResult(
      placed: moved.placed,
      slots: moved.slots,
    );

    _cacheKey = key;
    _cached = centered;
    return centered;
  }
}
