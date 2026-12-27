import 'dart:math' as math;

import 'dart:ui';

import '../core/layout.dart';
import '../core/theme.dart';
import '../game/domino_tile.dart';

/// A hand tile with its visual rectangle and style for one frame.
class HandTileView {
  const HandTileView({
    required this.tile,
    required this.rect,
    required this.playable,
    required this.dim,
    required this.glow,
  });

  final DominoTile tile;
  final Rect rect;
  final bool playable;
  final bool dim;
  final Color? glow;
}

/// Compute the hand tile rectangles (port of `draw_player_hand` geometry).
List<HandTileView> computeHandTiles({
  required GameLayout layout,
  required List<DominoTile> tiles,
  required DominoTile? selectedTile,
  required bool visible,
  required bool myTurn,
  required List<String> Function(DominoTile tile) validSides,
}) {
  final n = tiles.length;
  if (n == 0 || !visible) return const [];

  final gap = layout.handGap;
  var step = layout.handShort + gap;
  if (n * step - gap > layout.handMaxWidth) {
    step = (layout.handMaxWidth - layout.handShort) / math.max(1, n - 1);
  }
  // Python: total = int(step * (n - 1) + hand_short); x0 = (w - total) // 2;
  // tile x = int(x0 + i * step); selected_lift = max(8, hand_short // 2).
  final total = (step * (n - 1) + layout.handShort).truncateToDouble();
  final x0 = ((layout.w - total) / 2).floorToDouble();
  final selectedLift = math.max(8.0, (layout.handShort / 2).floorToDouble());

  final views = <HandTileView>[];
  for (var i = 0; i < n; i++) {
    final tile = tiles[i];
    var rect = Rect.fromLTWH(
      (x0 + i * step).truncateToDouble(),
      layout.handY,
      layout.handShort,
      layout.handShort * 2,
    );
    final playable = myTurn && validSides(tile).isNotEmpty;
    final isSelected = selectedTile == tile;
    if (isSelected) {
      rect = rect.shift(Offset(0, -selectedLift));
    }
    final Color? glow;
    if (playable && isSelected) {
      glow = AppColors.goldLight;
    } else if (playable) {
      glow = AppColors.gold;
    } else {
      glow = null;
    }
    views.add(
      HandTileView(
        tile: tile,
        rect: rect,
        playable: playable,
        dim: myTurn && !playable,
        glow: glow,
      ),
    );
  }
  return views;
}
