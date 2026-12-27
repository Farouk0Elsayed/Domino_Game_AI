import 'dart:math';

/// One tile of a double-six set. Values are 0..6.
///
/// Mirrored tiles are the same tile: `(2|5) == (5|2)` (like the Python
/// reference implementation). Tiles are immutable; [flip] returns the
/// mirrored tile for board placement.
class DominoTile {
  const DominoTile(this.left, this.right);

  final int left;
  final int right;

  int get points => left + right;

  bool get isDouble => left == right;

  (int, int) get value => (left, right);

  bool matches(int number) => left == number || right == number;

  int? otherSide(int number) {
    if (right == number) return left;
    if (left == number) return right;
    return null;
  }

  DominoTile flip() => DominoTile(right, left);

  @override
  bool operator ==(Object other) {
    if (other is! DominoTile) return false;
    return (left == other.left && right == other.right) ||
        (left == other.right && right == other.left);
  }

  @override
  int get hashCode {
    final low = left <= right ? left : right;
    final high = left <= right ? right : left;
    return low * 7 + high;
  }

  @override
  String toString() => '($left | $right)';
}

/// The full double-six set (28 tiles). After the deal, the tiles left in the
/// deck are the boneyard. Drawing takes from the end of [tiles], matching the
/// Python stack semantics (`Domino_Deck.draw` pops the last tile).
class DominoDeck {
  DominoDeck({Random? random}) : _random = random ?? Random() {
    generate();
  }

  final Random _random;
  List<DominoTile> tiles = <DominoTile>[];

  /// Create all 28 unique tiles (fresh objects).
  void generate() {
    tiles = <DominoTile>[
      for (var left = 0; left < 7; left++)
        for (var right = left; right < 7; right++) DominoTile(left, right),
    ];
  }

  /// Adopt an explicit tile order (used by tests and deterministic replays).
  void setTiles(List<DominoTile> newTiles) {
    tiles = List<DominoTile>.of(newTiles);
  }

  /// Shuffle the given list, or the deck itself when omitted.
  ///
  /// The Python reference shuffles twice; the same two passes are kept here.
  void shuffle([List<DominoTile>? target]) {
    final list = target ?? tiles;
    list.shuffle(_random);
    list.shuffle(_random);
  }

  bool get isEmpty => tiles.isEmpty;

  /// Pop the last tile, or null when empty.
  DominoTile? draw() {
    if (isEmpty) return null;
    return tiles.removeLast();
  }

  int get remainingCount => tiles.length;
}
