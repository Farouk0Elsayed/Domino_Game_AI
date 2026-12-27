import 'domino_tile.dart';

/// A human or AI participant. [hand] holds [DominoTile] objects.
class Player {
  Player(this.name, this.playerType);

  final String name;

  /// "human" or "ai".
  final String playerType;
  List<DominoTile> hand = <DominoTile>[];

  void addTile(DominoTile tile) {
    hand.add(tile);
  }

  void removeTile(DominoTile tile) {
    final index = hand.indexOf(tile);
    if (index >= 0) hand.removeAt(index);
  }

  bool hasTile(DominoTile tile) => hand.contains(tile);

  List<DominoTile> getHand() => List<DominoTile>.of(hand);

  int get handSize => hand.length;

  int get totalPoints {
    var total = 0;
    for (final tile in hand) {
      total += tile.points;
    }
    return total;
  }

  bool get hasEmptyHand => hand.isEmpty;

  List<DominoTile> getMatchingTiles(int number) =>
      hand.where((tile) => tile.matches(number)).toList();

  bool get isAiPlayer => playerType.toLowerCase() == 'ai';

  /// Python-compatible alias used by UI / AI code.
  bool isAi() => isAiPlayer;

  @override
  String toString() => 'Player($name, $playerType)';
}
