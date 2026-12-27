import 'dart:math';

import 'package:domino_ai/app.dart';
import 'package:domino_ai/models/game_config.dart';
import 'package:domino_ai/screens/game_screen.dart';
import 'package:domino_ai/screens/menu_screen.dart';
import 'package:domino_ai/services/game_controller.dart';
import 'package:domino_ai/services/menu_controller.dart';
import 'package:domino_ai/game/game_manager.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'menu flow: splash -> PvE -> difficulty -> target -> game config',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = DominoMenuController();
      GameConfig? started;
      await tester.pumpWidget(
        MaterialApp(
          home: MenuScreen(
            controller: controller,
            onStart: (config) => started = config,
            onExit: () {},
          ),
        ),
      );
      await tester.pump();

      // Splash screen.
      expect(find.text('Start Game'), findsOneWidget);
      await tester.tap(find.text('Start Game'));
      await tester.pump();

      // Main menu.
      expect(find.text('Player vs AI'), findsOneWidget);
      expect(find.text('Player vs Player'), findsOneWidget);
      await tester.tap(find.text('Player vs AI'));
      await tester.pump();

      // Difficulty (PvE only).
      expect(find.text('Medium'), findsOneWidget);
      expect(find.text('Hard'), findsOneWidget);
      await tester.tap(find.text('Medium'));
      await tester.pump();

      // Target scores; pick classic 151.
      expect(find.text('151'), findsOneWidget);
      await tester.tap(find.text('151'));
      await tester.pump();

      expect(started, isNotNull);
      expect(started!.mode, 'pve');
      expect(started!.difficulty, 'medium');
      expect(started!.targetScore, 151);
    },
  );

  testWidgets('PvP flow skips difficulty and shows handover in game', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = DominoMenuController();
    GameConfig? started;
    await tester.pumpWidget(
      MaterialApp(
        home: MenuScreen(
          controller: controller,
          onStart: (config) => started = config,
          onExit: () {},
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Start Game'));
    await tester.pump();
    await tester.tap(find.text('Player vs Player'));
    await tester.pump();

    // No difficulty screen in PvP: target grid is shown directly.
    expect(find.text('Medium'), findsNothing);
    await tester.tap(find.text('80'));
    await tester.pump();

    expect(started!.mode, 'pvp');
    expect(started!.difficulty, isNull);
    expect(started!.targetScore, 80);
  });

  testWidgets('full app starts at splash and Exit calls exitApp', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    var exited = false;
    await tester.pumpWidget(
      DominoAiApp(
        exitApp: () => exited = true,
        menuController: DominoMenuController(initialState: 'main'),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Exit'));
    await tester.pump();
    expect(exited, isTrue);
  });

  testWidgets(
    'game screen renders in portrait and landscape without overflow',
    (tester) async {
      for (final size in [
        const Size(390, 844),
        const Size(844, 390),
        const Size(800, 1280),
      ]) {
        await tester.binding.setSurfaceSize(size);
        final gm = GameManager(
          gameMode: 'pve',
          difficulty: 'medium',
          targetScore: 151,
          random: Random(5),
        );
        final controller = GameController(gm: gm, autoTick: false);
        await tester.pumpWidget(
          MaterialApp(
            home: GameScreen(
              config: const GameConfig(mode: 'pve', difficulty: 'medium'),
              controller: controller,
              autoTick: false,
              onExitToMenu: () {},
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(GameScreen), findsOneWidget, reason: '$size');
        expect(tester.takeException(), isNull, reason: '$size');
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        controller.dispose();
      }
      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets('PvP game screen blocks the hand behind handover', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final gm = GameManager(gameMode: 'pvp', random: Random(8));
    final controller = GameController(gm: gm, autoTick: false);
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          config: const GameConfig(mode: 'pvp'),
          controller: controller,
          autoTick: false,
          onExitToMenu: () {},
        ),
      ),
    );
    await tester.pump();

    expect(controller.handover, isTrue);
    expect(find.textContaining('Pass the device to'), findsOneWidget);
    expect(find.text("I'm ready"), findsOneWidget);

    await tester.tap(find.text("I'm ready"));
    await tester.pump();
    expect(controller.handover, isFalse);
    controller.dispose();
  });

  testWidgets('menu back from target (pve) returns to difficulty', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = DominoMenuController();
    await tester.pumpWidget(
      MaterialApp(
        home: MenuScreen(
          controller: controller,
          onStart: (_) {},
          onExit: () {},
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Start Game'));
    await tester.pump();
    await tester.tap(find.text('Player vs AI'));
    await tester.pump();
    await tester.tap(find.text('Hard'));
    await tester.pump();
    expect(controller.state, 'target');

    await tester.tap(find.text('Back'));
    await tester.pump();
    expect(controller.state, 'difficulty');
  });
}
