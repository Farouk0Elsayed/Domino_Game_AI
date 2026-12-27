import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:domino_ai/ai/agent.dart';
import 'package:domino_ai/ai/heuristic.dart';
import 'package:domino_ai/core/layout.dart';
import 'package:domino_ai/game/domino_tile.dart';
import 'package:domino_ai/game/game_engine.dart';
import 'package:domino_ai/game/game_manager.dart';
import 'package:domino_ai/game/player.dart';
import 'package:flutter_test/flutter_test.dart';

/// Parity fixtures generated from the Python reference by
/// `tool/generate_parity_fixtures.py` (run from the repository root).
Map<String, dynamic> loadFixture() {
  final file = File('test/fixtures/parity.json');
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

DominoTile tileFromJson(List<dynamic> json) =>
    DominoTile(json[0] as int, json[1] as int);

void main() {
  final fixture = loadFixture();
  final heuristicJson = fixture['heuristic'] as Map<String, dynamic>;
  final aiHand = <DominoTile>[
    for (final t in heuristicJson['ai_hand'] as List)
      tileFromJson(t as List<dynamic>),
  ];
  final leftEnd = heuristicJson['left_end'] as int;
  final rightEnd = heuristicJson['right_end'] as int;

  AiGameState stateFor(List<DominoTile> hand) => AiGameState(
    board: const [DominoTile(3, 5)],
    leftEnd: leftEnd,
    rightEnd: rightEnd,
    aiHand: hand,
    opponentHandSize: 5,
    boneyardSize: 9,
    legalMoves: const [],
  );

  group('Python heuristic parity', () {
    final heuristic = DominoHeuristic();

    test('move availability matches Python', () {
      final availability = heuristic.calculateMoveAvailability(
        aiHand,
        leftEnd,
        rightEnd,
      );
      final expected = heuristicJson['availability'] as List<dynamic>;
      expect(availability.$1, expected[0]);
      expect(availability.$2, expected[1]);
    });

    test('per-move scores and open ends match Python', () {
      final state = stateFor(aiHand);
      for (final entry in heuristicJson['scored_moves'] as List) {
        final move = entry as Map<String, dynamic>;
        final tile = tileFromJson(move['tile'] as List<dynamic>);
        final side = move['side'] as String;
        final legal = LegalMove(tile, side);
        expect(
          heuristic.evaluateMove(state, legal),
          move['score'],
          reason: '$tile $side',
        );
        final ends = heuristic.evaluateOpenEnds(state, legal);
        final expectedEnds = move['open_ends'] as List<dynamic>;
        expect(ends.$1, expectedEnds[0], reason: '$tile $side left end');
        expect(ends.$2, expectedEnds[1], reason: '$tile $side right end');
      }
    });

    test('greedy best-first picks the Python best tile', () {
      final legal = <LegalMove>[
        for (final entry in heuristicJson['scored_moves'] as List)
          LegalMove(
            tileFromJson(
              (entry as Map<String, dynamic>)['tile'] as List<dynamic>,
            ),
            entry['side'] as String,
          ),
      ];
      final choice = heuristic.greedyBestFirstSearch(stateFor(aiHand), legal);
      final expected = heuristicJson['best'] as Map<String, dynamic>;
      expect(choice.tile, tileFromJson(expected['tile'] as List<dynamic>));
      expect(choice.side, expected['side']);
      expect(choice.score, expected['score']);
    });

    test('getBestTile sentinel on empty input', () {
      final choice = heuristic.getBestTile(const []);
      expect(choice.tile, const DominoTile(-1, -1));
      expect(choice.side, '');
      expect(choice.score, -1);
    });
  });

  group('/layout parity', () {
    test('GameLayout/MenuLayout match Python snapshots', () {
      final layouts = fixture['layouts'] as Map<String, dynamic>;
      double closeToJson(num actual, num expected) =>
          (actual - expected).abs().toDouble();

      layouts.forEach((name, raw) {
        final entry = raw as Map<String, dynamic>;
        final size = entry['size'] as List<dynamic>;
        final w = (size[0] as num).toDouble();
        final h = (size[1] as num).toDouble();
        final game = GameLayout(w, h);
        final menu = MenuLayout(w, h);
        final expectedGame = entry['game'] as Map<String, dynamic>;
        final expectedMenu = entry['menu'] as Map<String, dynamic>;

        expect(
          closeToJson(game.friezeH, expectedGame['frieze_h'] as num),
          lessThanOrEqualTo(1.5),
          reason: '$name friezeH',
        );
        expect(
          closeToJson(game.margin, expectedGame['margin'] as num),
          lessThanOrEqualTo(1.5),
          reason: '$name margin',
        );
        expect(
          closeToJson(game.handY, expectedGame['hand_y'] as num),
          lessThanOrEqualTo(1.5),
          reason: '$name handY',
        );
        expect(
          closeToJson(game.handShort, expectedGame['hand_short'] as num),
          lessThanOrEqualTo(1.5),
          reason: '$name handShort',
        );
        expect(
          closeToJson(game.tileMax, expectedGame['tile_max'] as num),
          lessThanOrEqualTo(1.5),
          reason: '$name tileMax',
        );
        expect(
          closeToJson(game.tileMin, expectedGame['tile_min'] as num),
          lessThanOrEqualTo(1.5),
          reason: '$name tileMin',
        );

        void checkRect(dynamic actual, dynamic expected, String what) {
          final e = expected as List<dynamic>;
          if (actual is List<double>) {
            expect(
              closeToJson(actual[0], e[0] as num),
              lessThanOrEqualTo(1.5),
              reason: '$name $what x',
            );
            expect(
              closeToJson(actual[1], e[1] as num),
              lessThanOrEqualTo(1.5),
              reason: '$name $what y',
            );
            expect(
              closeToJson(actual[2], e[2] as num),
              lessThanOrEqualTo(1.5),
              reason: '$name $what w',
            );
            expect(
              closeToJson(actual[3], e[3] as num),
              lessThanOrEqualTo(1.5),
              reason: '$name $what h',
            );
          }
        }

        checkRect(
          [
            game.table.left,
            game.table.top,
            game.table.width,
            game.table.height,
          ],
          expectedGame['table'],
          'table',
        );
        checkRect(
          [
            game.boneyard.left,
            game.boneyard.top,
            game.boneyard.width,
            game.boneyard.height,
          ],
          expectedGame['boneyard'],
          'boneyard',
        );

        expect(
          closeToJson(menu.buttonW, expectedMenu['button_w'] as num),
          lessThanOrEqualTo(1.5),
          reason: '$name buttonW',
        );
        expect(
          closeToJson(menu.buttonH, expectedMenu['button_h'] as num),
          lessThanOrEqualTo(1.5),
          reason: '$name buttonH',
        );
        expect(
          closeToJson(menu.titleSize, expectedMenu['title_size'] as num),
          lessThanOrEqualTo(1.5),
          reason: '$name titleSize',
        );

        final grid = menu.targetGrid();
        final expectedGrid = expectedMenu['target_grid'] as List<dynamic>;
        expect(
          grid.length,
          expectedGrid.length,
          reason: '$name target grid count',
        );
        for (var i = 0; i < grid.length; i++) {
          checkRect(
            [grid[i].left, grid[i].top, grid[i].width, grid[i].height],
            expectedGrid[i],
            'targetGrid[$i]',
          );
        }
      });
    });
  });

  group('AI difficulty behaviour', () {
    AiGameState parityState() => AiGameState(
      board: const [DominoTile(3, 5)],
      leftEnd: leftEnd,
      rightEnd: rightEnd,
      aiHand: aiHand,
      opponentHandSize: 5,
      boneyardSize: 9,
      legalMoves: const [],
    );

    List<LegalMove> parityLegal() => [
      for (final entry in heuristicJson['scored_moves'] as List)
        LegalMove(
          tileFromJson(
            (entry as Map<String, dynamic>)['tile'] as List<dynamic>,
          ),
          entry['side'] as String,
        ),
    ];

    test('difficulty configs match ai/agent.py', () {
      expect(difficultyLevels['medium']!.algo, 'greedy');
      expect(difficultyLevels['hard']!.algo, 'MinMax');
      expect(difficultyLevels['hard']!.depth, 3);
      expect(difficultyLevels['hard']!.samples, 3);
      expect(difficultyLevels.containsKey('easy'), isFalse);
      expect(difficultyLevels.containsKey('expert'), isFalse);
    });

    test('medium (greedy) returns the Python best move + report', () {
      final agent = DominoAI(DominoHeuristic(), 'medium');
      final move = agent.chooseMove(parityState(), parityLegal());
      expect(move!.tile, const DominoTile(6, 6));
      expect(move.side, 'Left');
      expect(agent.lastReport, 'Greedy best-first (score 4)');
    });

    test('single legal move shortcut', () {
      final agent = DominoAI(DominoHeuristic(), 'hard');
      final only = parityLegal().first;
      final move = agent.chooseMove(parityState(), [only]);
      expect(move, same(only));
      expect(agent.lastReport, 'Only one legal move');
    });

    test(
      'hard minimax returns a legal move and never samples own/board tiles',
      () {
        final agent = DominoAI(DominoHeuristic(), 'hard', random: Random(7));
        final legal = parityLegal();
        final seenUnseen = <List<DominoTile>>[];
        List<DominoTile> sampler(List<DominoTile> unseen, int count) {
          seenUnseen.add(List<DominoTile>.of(unseen));
          final rng = Random(99);
          final pool = List<DominoTile>.of(unseen)..shuffle(rng);
          return pool.take(count).toList();
        }

        final move = agent.chooseMove(parityState(), legal, sampler: sampler);
        expect(move, isNotNull);
        expect(legal, contains(move));
        expect(agent.lastReport, startsWith('Minimax d=3'));

        // Hidden-information restriction: sampled unseen tiles must exclude
        // the AI's own hand and the public board tiles.
        for (final unseen in seenUnseen) {
          for (final tile in aiHand) {
            expect(unseen, isNot(contains(tile)), reason: 'own hand leaked');
          }
          for (final tile in parityState().board) {
            expect(unseen, isNot(contains(tile)), reason: 'board tile leaked');
          }
        }
      },
    );

    test('makeDecision returns null with no legal moves', () {
      final p1 = Player('Player 1', 'human')..hand = [DominoTile(0, 0)];
      final ai = Player('AI', 'ai')..hand = [DominoTile(0, 1)];
      final engine = GameEngine([p1, ai], 2, random: Random(4));
      engine.deck.tiles = [];
      engine.board.addFirstTile(const DominoTile(3, 5));
      final agent = DominoAI(DominoHeuristic(), 'medium');
      expect(agent.makeDecision(engine, ai), isNull);
    });

    test('getAiGameState exposes no opponent tiles', () {
      final p1 = Player('Player 1', 'human')
        ..hand = [DominoTile(0, 0), DominoTile(0, 1)];
      final ai = Player('AI', 'ai')..hand = [DominoTile(6, 6)];
      final engine = GameEngine([p1, ai], 2, random: Random(4));
      engine.deck.tiles = [DominoTile(2, 2)];
      engine.board.addFirstTile(const DominoTile(3, 5));

      final state = engine.getAiGameState();
      expect(state.keys, {
        'board',
        'left_end',
        'right_end',
        'ai_hand',
        'opponent_hand_size',
        'boneyard_size',
        'legal_moves',
        'current_player',
        'game_over',
        'winner',
      });
      expect(state.aiHand, [const DominoTile(6, 6)]);
      expect(state.opponentHandSize, 2);
      expect(state.boneyardSize, 1);
      expect(state.currentPlayer, 'AI');
    });

    test('AI never mutates the real game state while thinking (minimax)', () {
      final gm = GameManager(
        gameMode: 'pve',
        difficulty: 'hard',
        random: Random(13),
      )..start();
      // Force an AI turn position.
      final ai = gm.players[1];
      gm.engine.board.clear();
      gm.engine.board.addFirstTile(const DominoTile(3, 5));
      ai.hand = [DominoTile(5, 1), DominoTile(3, 2), DominoTile(6, 6)];
      gm.players[0].hand = [DominoTile(0, 0), DominoTile(1, 1)];
      gm.engine.deck.setTiles(const [DominoTile(2, 4), DominoTile(4, 4)]);
      gm.engine.currentPlayer = ai;

      final boardBefore = gm.engine.board.boardTiles.length;
      final action = gm.aiThink();
      expect(action, isA<PlayAction>());
      expect(gm.engine.board.boardTiles.length, boardBefore);
      expect(ai.hand.length, 3);
    });
  });
}
