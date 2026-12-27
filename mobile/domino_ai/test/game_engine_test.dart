import 'dart:math';

import 'package:domino_ai/game/domino_board.dart';
import 'package:domino_ai/game/domino_tile.dart';
import 'package:domino_ai/game/game_engine.dart';
import 'package:domino_ai/game/game_manager.dart';
import 'package:domino_ai/game/player.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DominoTile', () {
    test('mirrored tiles are equal (Python semantics)', () {
      expect(const DominoTile(2, 5), const DominoTile(5, 2));
      expect(const DominoTile(2, 5).hashCode, const DominoTile(5, 2).hashCode);
      expect(const DominoTile(2, 5), isNot(const DominoTile(2, 6)));
    });

    test('points, doubles, otherSide, flip', () {
      const tile = DominoTile(3, 5);
      expect(tile.points, 8);
      expect(tile.isDouble, isFalse);
      expect(const DominoTile(4, 4).isDouble, isTrue);
      expect(tile.otherSide(3), 5);
      expect(tile.otherSide(5), 3);
      expect(tile.otherSide(2), isNull);
      expect(tile.flip(), const DominoTile(5, 3));
      expect(tile.matches(3), isTrue);
      expect(tile.matches(2), isFalse);
    });
  });

  group('DominoDeck', () {
    test('double-six set has 28 unique tiles', () {
      final deck = DominoDeck(random: Random(1))..generate();
      expect(deck.tiles.length, 28);
      final canonical = deck.tiles.map((t) => '${t.left}-${t.right}').toSet();
      expect(canonical.length, 28);
      for (var left = 0; left < 7; left++) {
        for (var right = left; right < 7; right++) {
          expect(canonical, contains('$left-$right'));
        }
      }
    });

    test('draw pops the last tile (Python stack semantics)', () {
      final deck = DominoDeck(random: Random(1));
      deck.setTiles(const [
        DominoTile(0, 0),
        DominoTile(1, 2),
        DominoTile(6, 6),
      ]);
      expect(deck.draw(), const DominoTile(6, 6));
      expect(deck.draw(), const DominoTile(1, 2));
      expect(deck.remainingCount, 1);
    });
  });

  group('GameEngine deal & opening', () {
    GameEngine seededEngine(Random rng) {
      final engine = GameEngine(
        [Player('Player 1', 'human'), Player('Player 2', 'human')],
        1,
        random: rng,
      );
      engine.startGame();
      return engine;
    }

    test('deal is 7/7/14 and the opener plays one tile', () {
      final engine = seededEngine(Random(42));
      final total =
          engine.player1.handSize +
          engine.player2.handSize +
          engine.board.boardSize +
          engine.deck.remainingCount;
      expect(total, 28);
      expect(engine.deck.remainingCount, 14);
      expect(engine.board.boardSize, 1);
      expect(<int>{engine.player1.handSize, engine.player2.handSize}, {6, 7});
      expect(engine.opener, isNotNull);
      expect(engine.getCurrentPlayer(), engine.otherPlayer(engine.opener!));
    });

    test('first round is opened by the highest double (else heaviest)', () {
      for (final seed in [1, 7, 42, 99, 1234]) {
        final engine = seededEngine(Random(seed));
        final opening = engine.board.boardTiles.single;
        final openerHand = [...engine.opener!.hand, opening];
        final otherHand = engine.otherPlayer(engine.opener!).hand;

        DominoTile? highestDouble(List<DominoTile> hand) {
          DominoTile? best;
          for (final t in hand) {
            if (t.isDouble && (best == null || t.points > best.points)) {
              best = t;
            }
          }
          return best;
        }

        final openerDouble = highestDouble(openerHand);
        final otherDouble = highestDouble(otherHand);
        if (openerDouble != null || otherDouble != null) {
          // Owner of the strictly highest double opened with it; on a tie
          // of points the Python rule hands the opening to player 2.
          final expectedTile =
              (openerDouble != null &&
                  (otherDouble == null ||
                      openerDouble.points > otherDouble.points))
              ? openerDouble
              : otherDouble;
          expect(opening, expectedTile, reason: 'seed $seed');
          expect(opening.isDouble, isTrue, reason: 'seed $seed');
        } else {
          int heaviest(List<DominoTile> hand) =>
              hand.map((t) => t.points).reduce(max);
          expect(opening.points, heaviest(openerHand), reason: 'seed $seed');
          expect(
            opening.points >= heaviest(otherHand),
            isTrue,
            reason: 'seed $seed: opener heaviest, tie goes to player 1',
          );
        }
      }
    });

    test(
      'combined dealt hands are rejected when a number appears >5 times',
      () {
        final p1 = Player('Player 1', 'human')
          ..hand = [
            DominoTile(6, 1),
            DominoTile(6, 2),
            DominoTile(6, 3),
            DominoTile(6, 4),
            DominoTile(6, 5),
            DominoTile(6, 0),
            DominoTile(0, 1),
          ];
        final p2 = Player('Player 2', 'human');
        final engine = GameEngine([p1, p2], 1, random: Random(1));
        expect(engine.checkInitialDistribution(), isFalse);
      },
    );
  });

  group('moves, board and turns', () {
    late GameEngine engine;
    late Player p1;
    late Player p2;

    setUp(() {
      p1 = Player('Player 1', 'human');
      p2 = Player('Player 2', 'human');
      engine = GameEngine([p1, p2], 1, random: Random(3));
      engine.deck.tiles = [];
      engine.board.addFirstTile(const DominoTile(3, 5));
      p1.hand = [DominoTile(5, 2), DominoTile(3, 1), DominoTile(0, 0)];
      p2.hand = [DominoTile(6, 6)];
      engine.currentPlayer = p1;
    });

    test('legal moves enumerate both ends with Left/Right names', () {
      final moves = engine.getLegalMoves(p1);
      expect(moves, hasLength(2));
      expect(moves[0].tile, const DominoTile(5, 2));
      expect(moves[0].side, 'Right');
      expect(moves[1].tile, const DominoTile(3, 1));
      expect(moves[1].side, 'Left');
    });

    test('valid sides are lower-case', () {
      expect(engine.getValidSides(const DominoTile(5, 2)), ['right']);
      expect(engine.getValidSides(const DominoTile(6, 6)), isEmpty);
      expect(engine.getValidSides(const DominoTile(3, 5)), ['left', 'right']);
    });

    test('invalid move is rejected without touching state', () {
      final before = engine.board.boardTiles.length;
      expect(engine.makeMove(p1, const DominoTile(0, 0), 'Left'), isFalse);
      expect(engine.makeMove(p1, const DominoTile(5, 2), 'Left'), isFalse);
      expect(engine.makeMove(p2, const DominoTile(5, 2), 'Right'), isFalse);
      expect(engine.board.boardTiles.length, before);
      expect(p1.handSize, 3);
      expect(engine.getCurrentPlayer(), p1);
    });

    test('placing left flips as needed, updates end and startIndex', () {
      expect(engine.makeMove(p1, const DominoTile(3, 1), 'Left'), isTrue);
      expect(engine.board.leftEnd, 1);
      expect(engine.board.startIndex, 1);
      expect(engine.board.boardTiles.first, const DominoTile(1, 3));
      expect(engine.getCurrentPlayer(), p2);
    });

    test('placing right flips as needed and updates end', () {
      expect(engine.makeMove(p1, const DominoTile(5, 2), 'Right'), isTrue);
      expect(engine.board.rightEnd, 2);
      expect(engine.board.boardTiles.last, const DominoTile(5, 2));
    });

    test('drawing does not pass the turn', () {
      engine.deck.setTiles(const [DominoTile(2, 2)]);
      p1.hand = [DominoTile(0, 0)];
      final drawn = engine.drawTile(p1);
      expect(drawn, const DominoTile(2, 2));
      expect(engine.getCurrentPlayer(), p1);
      expect(engine.canDraw(p1), isFalse);
    });

    test('pass requires no legal move and an empty boneyard', () {
      engine.deck.setTiles(const [DominoTile(2, 2)]);
      p1.hand = [DominoTile(0, 0)];
      expect(engine.passTurn(p1), isFalse); // boneyard not empty
      engine.deck.tiles = [];
      expect(engine.passTurn(p1), isTrue);
      expect(engine.getCurrentPlayer(), p2);
    });

    test('empty boneyard draw returns null', () {
      expect(engine.drawTile(p1), isNull);
    });
  });

  group('blocked game & pip counting', () {
    test('blocked winner is the player with fewer remaining pips', () {
      final p1 = Player('Player 1', 'human')..hand = [DominoTile(0, 1)];
      final p2 = Player('Player 2', 'human')..hand = [DominoTile(6, 6)];
      final engine = GameEngine([p1, p2], 1, random: Random(5));
      engine.deck.tiles = [];
      engine.board.addFirstTile(const DominoTile(3, 5));
      expect(engine.checkBlockedGame(), isTrue);
      expect(engine.getWinner(), p1);
      expect(p1.totalPoints, 1);
      expect(p2.totalPoints, 12);
    });

    test('empty hand wins immediately', () {
      final p1 = Player('Player 1', 'human')..hand = [DominoTile(5, 2)];
      final p2 = Player('Player 2', 'human')..hand = [DominoTile(6, 6)];
      final engine = GameEngine([p1, p2], 1, random: Random(5));
      engine.deck.tiles = [];
      engine.board.addFirstTile(const DominoTile(3, 5));
      engine.currentPlayer = p1;
      expect(engine.makeMove(p1, const DominoTile(5, 2), 'Right'), isTrue);
      expect(engine.roundOver, isTrue);
      expect(engine.getWinner(), p1);
    });
  });

  group('GameManager', () {
    test('falsy target defaults to classic 151', () {
      expect(GameManager().targetScore, 151);
      expect(GameManager(targetScore: 0).targetScore, 151);
      expect(GameManager(targetScore: 80).targetScore, 80);
    });

    test(
      'invalid play / illegal draw / illegal pass throw Python messages',
      () {
        final gm = GameManager(gameMode: 'pvp', random: Random(11))..start();
        final engine = gm.engine;
        final current = gm.getCurrentPlayer();
        // Force a deterministic mid-round state.
        engine.board.clear();
        engine.board.addFirstTile(const DominoTile(3, 5));
        current.hand = [DominoTile(5, 2), DominoTile(0, 0)];
        engine.otherPlayer(current).hand = [DominoTile(6, 6)];
        engine.deck.setTiles(const [DominoTile(1, 1)]);
        engine.currentPlayer = current;

        expect(
          () => gm.applyAction(const PlayAction(DominoTile(0, 0), 'Left')),
          throwsA(
            isA<GameRuleException>().having(
              (e) => e.message,
              'message',
              'Invalid move rejected: (0 | 0) on Left',
            ),
          ),
        );
        expect(
          () => gm.applyAction(const DrawAction()),
          throwsA(
            isA<GameRuleException>().having(
              (e) => e.message,
              'message',
              'Drawing is only allowed with no legal move',
            ),
          ),
        );
        expect(
          () => gm.applyAction(const PassAction()),
          throwsA(isA<GameRuleException>()),
        );
      },
    );

    test('domino round scores the loser remaining pips', () {
      final gm = GameManager(gameMode: 'pvp', random: Random(11))..start();
      final engine = gm.engine;
      final current = gm.getCurrentPlayer();
      engine.board.clear();
      engine.board.addFirstTile(const DominoTile(3, 5));
      current.hand = [DominoTile(5, 2)];
      final loser = engine.otherPlayer(current);
      loser.hand = [DominoTile(6, 1), DominoTile(2, 2)];
      engine.deck.tiles = [];
      engine.currentPlayer = current;

      gm.applyAction(PlayAction(current.hand.single, 'Right'));

      expect(gm.isGameOver(), isTrue);
      expect(gm.roundResult!.reason, 'domino');
      expect(gm.roundResult!.winner, current);
      expect(gm.roundResult!.points, 11);
      expect(gm.scores[current.name], 11);
    });

    test('blocked equal-pips round is a draw with zero points', () {
      final gm = GameManager(gameMode: 'pvp', random: Random(11))..start();
      final engine = gm.engine;
      engine.board.clear();
      engine.board.addFirstTile(const DominoTile(3, 5));
      gm.players[0].hand = [DominoTile(0, 1)];
      gm.players[1].hand = [DominoTile(0, 1)];
      // Mirrored duplicates can coexist in a forced fixture state (the
      // Python blocked-draw rule only depends on pips).
      engine.deck.tiles = [];
      engine.currentPlayer = gm.players[0];

      gm.checkRoundEnd();

      expect(gm.roundResult, isNotNull);
      expect(gm.roundResult!.reason, 'draw');
      expect(gm.roundResult!.points, 0);
      expect(gm.scores.values.every((s) => s == 0), isTrue);
    });

    test('newMatch resets scores and deals fresh hands', () {
      final gm = GameManager(gameMode: 'pvp', random: Random(21))..start();
      gm.scores[gm.players[0].name] = 77;
      gm.newMatch();
      expect(gm.scores.values.every((s) => s == 0), isTrue);
      expect(gm.roundResult, isNull);
      expect(gm.engine.board.boardSize, 1);
    });

    test('board startIndex research: left plays shift the opening tile', () {
      final board = DominoBoard();
      board.addFirstTile(const DominoTile(3, 5));
      expect(board.startIndex, 0);
      board.placeLeft(const DominoTile(3, 1));
      board.placeLeft(const DominoTile(1, 2));
      expect(board.startIndex, 2);
      expect(board.boardTiles, [
        const DominoTile(2, 1),
        const DominoTile(1, 3),
        const DominoTile(3, 5),
      ]);
    });
  });
}
