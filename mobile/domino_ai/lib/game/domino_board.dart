import 'domino_tile.dart';

/// The domino chain on the table.
///
/// [startIndex] records where the opening tile sits inside [boardTiles]; it
/// grows by one every time a tile is inserted on the left, so the UI can
/// rebuild the two arms of the snake layout around the opening tile.
class DominoBoard {
  final List<DominoTile> boardTiles = <DominoTile>[];
  int? leftEnd;
  int? rightEnd;
  int startIndex = 0;

  void addFirstTile(DominoTile tile) {
    boardTiles.add(tile);
    leftEnd = tile.left;
    rightEnd = tile.right;
    startIndex = boardTiles.length - 1;
  }

  void placeLeft(DominoTile tile) {
    if (tile.right == leftEnd) {
      boardTiles.insert(0, tile);
    } else {
      boardTiles.insert(0, tile.flip());
    }
    leftEnd = boardTiles.first.left;
    startIndex += 1;
  }

  void placeRight(DominoTile tile) {
    if (tile.left == rightEnd) {
      boardTiles.add(tile);
    } else {
      boardTiles.add(tile.flip());
    }
    rightEnd = boardTiles.last.right;
  }

  int? getLeftEnd() => leftEnd;

  int? getRightEnd() => rightEnd;

  List<DominoTile> getTiles() => List<DominoTile>.of(boardTiles);

  bool get isEmpty => boardTiles.isEmpty;

  int get boardSize => boardTiles.length;

  void clear() {
    boardTiles.clear();
    leftEnd = null;
    rightEnd = null;
    startIndex = 0;
  }
}
