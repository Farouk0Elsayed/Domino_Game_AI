import 'package:flutter/painting.dart';

/// Egyptian palette copied from `gui/theme.py`.
class AppColors {
  static const gold = Color(0xFFD4AF37);
  static const goldLight = Color(0xFFF5D76E);
  static const goldDark = Color(0xFF967319);
  static const lapis = Color(0xFF183470);
  static const lapisDark = Color(0xFF0C1C46);
  static const lapisLight = Color(0xFF2D5AAA);
  static const turquoise = Color(0xFF26A69A);
  static const carnelian = Color(0xFFB23A26);
  static const sand = Color(0xFFE8D3A2);
  static const sandDark = Color(0xFFC4A56E);
  static const ivory = Color(0xFFFAF4E0);
  static const black = Color(0xFF181410);
  static const white = Color(0xFFFFFFFF);
  static const disabled = Color(0xFF6E6E6E);
  static const disabledText = Color(0xFF969696);
}

const String titleFontFamily = 'Cinzel';
const String bodyFontFamily = 'Lato';

/// All on-screen English texts, matching `TEXT` in `gui/theme.py`.
class AppTexts {
  static const Map<String, String> texts = {
    'title': 'DOMINO',
    'subtitle': 'Egyptian Edition',
    'start': 'Start Game',
    'pve': 'Player vs AI',
    'pvp': 'Player vs Player',
    'rules': 'How to Play',
    'exit': 'Exit',
    'back': 'Back',
    'choose_level': 'Choose the difficulty',
    'easy': 'Easy',
    'medium': 'Medium',
    'hard': 'Hard',
    'expert': 'Expert',
    'easy_d': 'Mostly random moves',
    'medium_d': 'Greedy + heuristic (BFS/DFS)',
    'hard_d': 'Minimax + Alpha-Beta',
    'expert_d': 'Deep Minimax + A* + inference',
    'your_turn': 'Your turn',
    'turn_of': 'Turn: {}',
    'ai_thinking': 'AI is thinking...',
    'draw_hint': 'No move! Click the boneyard to draw',
    'auto_pass': 'No move and boneyard is empty: pass',
    'boneyard': 'Boneyard: {}',
    'opp_tiles': '{} tiles',
    'wins': '{} wins!',
    'draw_game': "It's a draw!",
    'domino': 'Domino! Hand emptied',
    'blocked': 'Blocked game - lowest points wins',
    'blocked_draw': 'Blocked game - equal points: round drawn',
    'points': '+{} points',
    'again': 'Play again',
    'menu': 'Main menu',
    'score': 'Score',
    'choose_target': 'Choose the total score',
    'target_help': 'Rounds repeat until a player reaches this score',
    't80_d': 'Quick match',
    't120_d': 'Short match',
    't150_d': 'Long match',
    't151_d': 'Classic dominoes',
    't180_d': 'Marathon',
    'first_to': 'First to {}',
    'match_wins': '{} wins the match!',
    'final_score': 'Final score: {} - {}',
    'match_score': 'Match: {}',
    'new_match': 'New match',
    'ready': "I'm ready",
    'pass_device': 'Pass the device to {}',
    'level': 'Level: {}',
    'ai_name': 'AI',
    'draw': 'Draw',
    'drew': '{} drew a tile',
    'passed': '{} passed',
    'opens': '{} opens the game',
    'no_match': "This tile doesn't fit",
    'hand_of': "{}'s tiles",
    'you': 'You',
    'p1': 'Player1',
    'p2': 'Player2',
  };

  static const List<String> rulesText = [
    'Double-six set: 28 tiles, 7 tiles each, 14 in the boneyard.',
    'The highest double opens the first game.',
    'Match one open end of the chain with the same number.',
    'No move? Draw from the boneyard until you can play.',
    'Boneyard empty and no move? You pass.',
    'First to empty his hand wins the game.',
    'Blocked game: the lowest remaining points wins.',
    'Games repeat until someone reaches the total score (classic: 151).',
  ];

  static String tr(String key, [List<Object?> args = const []]) {
    var text = texts[key] ?? key;
    for (final arg in args) {
      text = text.replaceFirst('{}', '${arg ?? ''}');
    }
    return text;
  }
}

const List<String> gameLevels = ['medium', 'hard'];
const List<int> targetScores = [80, 120, 150, 151, 180];

String displayName(String internalName) {
  switch (internalName) {
    case 'AI':
      return AppTexts.tr('ai_name');
    case 'Player 1':
      return AppTexts.tr('p1');
    case 'Player 2':
      return AppTexts.tr('p2');
    default:
      return internalName;
  }
}

/// Pip positions on a 3x3 grid (col, row) for each number.
const Map<int, List<(int, int)>> pipGrid = {
  0: [],
  1: [(1, 1)],
  2: [(0, 0), (2, 2)],
  3: [(0, 0), (1, 1), (2, 2)],
  4: [(0, 0), (2, 0), (0, 2), (2, 2)],
  5: [(0, 0), (2, 0), (1, 1), (0, 2), (2, 2)],
  6: [(0, 0), (0, 1), (0, 2), (2, 0), (2, 1), (2, 2)],
};

/// Pip colours for each number, matching `PIP_COLORS` in components.py.
const Map<int, Color> pipColors = {
  1: AppColors.carnelian,
  2: AppColors.lapis,
  3: Color(0xFF14786E),
  4: AppColors.lapisDark,
  5: AppColors.carnelian,
  6: AppColors.black,
};

TextStyle bodyStyle({
  double size = 20,
  Color color = AppColors.ivory,
  bool bold = false,
  bool shadow = true,
  double? height,
}) {
  return TextStyle(
    fontFamily: bodyFontFamily,
    fontSize: size,
    fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
    color: color,
    height: height,
    shadows: shadow
        ? const [
            Shadow(
              color: Color(0x78000000),
              offset: Offset(2, 2),
              blurRadius: 0,
            ),
          ]
        : null,
  );
}

TextStyle titleStyle({
  double size = 48,
  Color color = AppColors.gold,
  bool bold = true,
  bool shadow = true,
}) {
  return TextStyle(
    fontFamily: titleFontFamily,
    fontSize: size,
    fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
    color: color,
    letterSpacing: 1.5,
    shadows: shadow
        ? const [
            Shadow(
              color: Color(0x78000000),
              offset: Offset(2, 2),
              blurRadius: 0,
            ),
          ]
        : null,
  );
}

Color withAlpha(Color color, double alpha) =>
    color.withValues(alpha: alpha.clamp(0.0, 1.0));
