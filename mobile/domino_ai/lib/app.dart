import 'package:flutter/services.dart' show SystemNavigator;
import 'package:material_ui/material_ui.dart';

import 'core/theme.dart';
import 'models/game_config.dart';
import 'screens/game_screen.dart';
import 'screens/menu_screen.dart';
import 'services/menu_controller.dart';

/// Root widget of the Android app: switches between the menu and one active
/// game, mirroring the `run_game()` loop in the Python reference.
class DominoAiApp extends StatefulWidget {
  const DominoAiApp({super.key, this.exitApp, this.menuController});

  /// Overrides the Android exit action (used by tests).
  final VoidCallback? exitApp;

  /// Optional externally-owned menu state controller.
  final DominoMenuController? menuController;

  @override
  State<DominoAiApp> createState() => _DominoAiAppState();
}

class _DominoAiAppState extends State<DominoAiApp> {
  late final DominoMenuController _menu;
  late final bool _ownsMenu;
  GameConfig? _config;
  int _gameSerial = 0;

  @override
  void initState() {
    super.initState();
    final external = widget.menuController;
    if (external != null) {
      _menu = external;
      _ownsMenu = false;
    } else {
      _menu = DominoMenuController();
      _ownsMenu = true;
    }
  }

  @override
  void dispose() {
    if (_ownsMenu) _menu.dispose();
    super.dispose();
  }

  void _startGame(GameConfig config) {
    // The Python loop resets the menu as soon as the chosen mode is read.
    _menu.reset();
    setState(() {
      _config = config;
      _gameSerial += 1;
    });
  }

  void _exitGameToMenu() {
    setState(() {
      _config = null;
    });
  }

  void _exitApp() {
    if (widget.exitApp != null) {
      widget.exitApp!();
    } else {
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = _config;
    return MaterialApp(
      title: 'Domino-AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.lapis,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF18120E),
        fontFamily: bodyFontFamily,
      ),
      home: config == null
          ? MenuScreen(
              key: const ValueKey('menu-screen'),
              controller: _menu,
              onStart: _startGame,
              onExit: _exitApp,
            )
          : GameScreen(
              key: ValueKey('game-screen-$_gameSerial'),
              config: config,
              onExitToMenu: _exitGameToMenu,
            ),
    );
  }
}
