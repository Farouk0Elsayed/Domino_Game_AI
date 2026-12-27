/// Choices made in the menu before starting a game.
class GameConfig {
  const GameConfig({
    required this.mode,
    this.difficulty,
    this.targetScore = 151,
  });

  /// "pve" or "pvp".
  final String mode;

  /// "medium" or "hard" for PvE; null for PvP.
  final String? difficulty;

  /// 80 / 120 / 150 / 151 / 180.
  final int targetScore;
}
