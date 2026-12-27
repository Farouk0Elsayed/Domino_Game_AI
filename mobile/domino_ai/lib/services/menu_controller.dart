import 'package:flutter/foundation.dart';

import '../core/theme.dart';
import '../models/game_config.dart';

/// State machine of the menu screens (port of `Main_Menu` in `gui/menu.py`).
///
/// Screens: splash (Start) -> main menu -> difficulty (Player vs AI only)
/// -> target score -> game. Rules screen from the main menu.
class DominoMenuController extends ChangeNotifier {
  DominoMenuController({this.initialState = 'splash'}) : state = initialState;

  final String initialState;

  /// One of: splash, main, difficulty, target, rules.
  String state;

  /// Mode/difficulty chosen while the target screen is open.
  String? pendingMode;
  String? pendingDifficulty;

  /// Set once mode + target score are chosen.
  GameConfig? selected;

  /// True after the "Exit" button on the main menu was pressed.
  bool exitSelected = false;

  /// Button labels/keys shown in the current state.
  List<String> get buttonKeys {
    switch (state) {
      case 'splash':
        return const ['start'];
      case 'main':
        return const ['pve', 'pvp', 'rules', 'exit'];
      case 'difficulty':
        return const [...gameLevels, 'back'];
      case 'target':
        return [...targetScores.map((score) => 'target_$score'), 'back'];
      case 'rules':
        return const ['back'];
      default:
        return const [];
    }
  }

  /// Handle one menu button key. Mirrors `Main_Menu.handle_events`.
  void handleKey(String key) {
    exitSelected = false;
    if (key == 'start') {
      state = 'main';
    } else if (key == 'pve') {
      state = 'difficulty';
    } else if (key == 'pvp') {
      pendingMode = 'pvp';
      pendingDifficulty = null;
      state = 'target';
    } else if (key == 'rules') {
      state = 'rules';
    } else if (key == 'exit') {
      exitSelected = true;
    } else if (key == 'back') {
      if (state == 'target' && pendingMode != null) {
        state = pendingMode == 'pve' ? 'difficulty' : 'main';
      } else {
        state = 'main';
      }
    } else if (gameLevels.contains(key)) {
      pendingMode = 'pve';
      pendingDifficulty = key;
      state = 'target';
    } else if (key.startsWith('target_')) {
      final score = int.tryParse(key.substring('target_'.length));
      if (score != null &&
          targetScores.contains(score) &&
          pendingMode != null) {
        selected = GameConfig(
          mode: pendingMode!,
          difficulty: pendingDifficulty,
          targetScore: score,
        );
      }
    }
    notifyListeners();
  }

  /// Android system back inside the menu.
  ///
  /// Returns true when the back press was consumed by navigating up one menu
  /// level; false on splash/main, where the host app should exit.
  bool handleBack() {
    if (state == 'target' && pendingMode != null) {
      state = pendingMode == 'pve' ? 'difficulty' : 'main';
      notifyListeners();
      return true;
    }
    if (state == 'difficulty' || state == 'rules') {
      state = 'main';
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Return to the fresh main menu (called when a game starts / ends),
  /// mirroring `Main_Menu.reset()`.
  void reset() {
    selected = null;
    pendingMode = null;
    pendingDifficulty = null;
    exitSelected = false;
    state = 'main';
    notifyListeners();
  }
}
