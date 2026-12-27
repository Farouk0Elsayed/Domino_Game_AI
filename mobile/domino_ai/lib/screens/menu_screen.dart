import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/layout.dart';
import '../core/theme.dart';
import '../models/game_config.dart';
import '../services/menu_controller.dart';
import '../ui/painters.dart';
import '../ui/widgets.dart';

class _RulesLine {
  const _RulesLine({
    required this.text,
    required this.position,
    required this.size,
    required this.maxWidth,
    required this.minSize,
  });

  final String text;
  final Offset position;
  final double size;
  final double maxWidth;
  final double minSize;
}

class _MenuButtonSpec {
  const _MenuButtonSpec(this.rect, this.label, this.key);

  final Rect rect;
  final String label;
  final String key;
}

/// Start screen, main menu, difficulty/target selection and rules screen.
///
/// Visual and behavioural port of `Main_Menu` (`gui/menu.py`).
class MenuScreen extends StatefulWidget {
  const MenuScreen({
    super.key,
    required this.controller,
    required this.onStart,
    required this.onExit,
  });

  final DominoMenuController controller;
  final ValueChanged<GameConfig> onStart;
  final VoidCallback onExit;

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  void _handleKey(String key) {
    final controller = widget.controller;
    controller.handleKey(key);
    if (controller.exitSelected) {
      widget.onExit();
      return;
    }
    final selected = controller.selected;
    if (selected != null) {
      widget.onStart(selected);
    }
  }

  void _handleSystemBack() {
    if (widget.controller.handleBack()) return;
    widget.onExit();
  }

  List<_RulesLine> _computeRulesLines(MenuLayout layout) {
    final panel = layout.rulesPanel();
    final pad = math.max(10, layout.font(16)).toDouble();
    final items = AppTexts.rulesText;
    final width = panel.width - 2 * pad;
    var size = math.max(layout.font(26), 17).toDouble();
    final minimum = math.max(10, layout.font(12)).toDouble();

    late List<List<String>> blocks;
    late int lineHeight;
    late int paragraphGap;
    late int total;
    while (true) {
      final style = bodyStyle(
        size: size,
        color: AppColors.ivory,
        shadow: false,
      );
      blocks = [
        for (final item in items)
          wrapTextLines(text: item, maxWidth: width, style: style),
      ];
      lineHeight = (size * 1.32).truncate();
      paragraphGap = (size * 0.4).truncate();
      final lineCount = blocks.fold<int>(0, (sum, b) => sum + b.length);
      total = lineCount * lineHeight + (blocks.length - 1) * paragraphGap;
      if (total <= panel.height - 2 * pad || size <= minimum) break;
      size -= 1;
    }

    final centerY = panel.top + (panel.height / 2).floorToDouble();
    final centerX = panel.left + (panel.width / 2).floorToDouble();
    var y = centerY - (total ~/ 2) + (lineHeight ~/ 2);
    final lines = <_RulesLine>[];
    for (final block in blocks) {
      for (final line in block) {
        lines.add(
          _RulesLine(
            text: line,
            position: Offset(centerX, y),
            size: size,
            maxWidth: width,
            minSize: minimum,
          ),
        );
        y += lineHeight;
      }
      y += paragraphGap;
    }
    return lines;
  }

  List<_MenuButtonSpec> _buttonSpecs(MenuLayout layout, String state) {
    switch (state) {
      case 'splash':
        return [
          for (final rect in layout.splashButtons())
            _MenuButtonSpec(rect, AppTexts.tr('start'), 'start'),
        ];
      case 'main':
        final rects = layout.mainButtons();
        const keys = ['pve', 'pvp', 'rules', 'exit'];
        return [
          for (var i = 0; i < rects.length; i++)
            _MenuButtonSpec(rects[i], AppTexts.tr(keys[i]), keys[i]),
        ];
      case 'difficulty':
        final rects = layout.difficultyButtons();
        return [
          for (var i = 0; i < rects.length; i++)
            _MenuButtonSpec(
              rects[i],
              AppTexts.tr(gameLevels[i]),
              gameLevels[i],
            ),
          _MenuButtonSpec(layout.backButton(), AppTexts.tr('back'), 'back'),
        ];
      case 'target':
        final rects = layout.targetGrid();
        return [
          for (var i = 0; i < rects.length; i++)
            _MenuButtonSpec(
              rects[i],
              '${targetScores[i]}',
              'target_${targetScores[i]}',
            ),
          _MenuButtonSpec(layout.backButton(), AppTexts.tr('back'), 'back'),
        ];
      case 'rules':
        return [
          _MenuButtonSpec(layout.backButton(), AppTexts.tr('back'), 'back'),
        ];
      default:
        return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleSystemBack();
      },
      child: ColoredBox(
        color: const Color(0xFF18120E),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final layout = MenuLayout(
                constraints.maxWidth,
                constraints.maxHeight,
              );
              return AnimatedBuilder(
                animation: widget.controller,
                builder: (context, _) => _buildMenu(layout),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildMenu(MenuLayout m) {
    final state = widget.controller.state;
    final cx = (m.w / 2).floorToDouble();
    final children = <Widget>[
      Positioned.fill(
        child: CustomPaint(
          painter: MenuScenePainter(
            layout: m,
            showEye: state == 'splash' || state == 'main',
          ),
        ),
      ),
    ];

    if (state == 'splash' || state == 'main') {
      final (_, titleY, subtitleY) = m.titlePositions();
      final maxWidth = m.w - 2 * m.margin;
      children.addAll([
        AnchoredFitText(
          text: AppTexts.tr('title'),
          position: Offset(cx, titleY),
          maxWidth: maxWidth,
          baseSize: m.titleSize,
          styleBuilder: (size) =>
              titleStyle(size: size, color: AppColors.gold, bold: true),
          minSize: 10,
        ),
        AnchoredFitText(
          text: AppTexts.tr('subtitle'),
          position: Offset(cx, subtitleY),
          maxWidth: maxWidth,
          baseSize: math.max(16, (m.titleSize * 0.34).truncateToDouble()),
          styleBuilder: (size) =>
              titleStyle(size: size, color: AppColors.ivory, bold: false),
          minSize: 10,
        ),
      ]);
    } else if (state == 'difficulty') {
      children.add(
        AnchoredFitText(
          text: AppTexts.tr('choose_level'),
          position: Offset(cx, m.headingY),
          maxWidth: m.w - 2 * m.margin,
          baseSize: m.headingSize,
          styleBuilder: (size) =>
              titleStyle(size: size, color: AppColors.gold, bold: true),
          minSize: 10,
        ),
      );
    } else if (state == 'target') {
      children.addAll([
        AnchoredFitText(
          text: AppTexts.tr('choose_target'),
          position: Offset(cx, m.headingY),
          maxWidth: m.w - 2 * m.margin,
          baseSize: m.headingSize,
          styleBuilder: (size) =>
              titleStyle(size: size, color: AppColors.gold, bold: true),
          minSize: 10,
        ),
        AnchoredFitText(
          text: AppTexts.tr('target_help'),
          position: m.targetHelpPos(),
          maxWidth: m.w - 2 * m.margin,
          baseSize: m.font(24),
          styleBuilder: (size) => bodyStyle(size: size, color: AppColors.sand),
          minSize: 10,
        ),
      ]);
    } else if (state == 'rules') {
      children.add(
        AnchoredFitText(
          text: AppTexts.tr('rules'),
          position: Offset(cx, m.headingY),
          maxWidth: m.w - 2 * m.margin,
          baseSize: m.headingSize,
          styleBuilder: (size) =>
              titleStyle(size: size, color: AppColors.gold, bold: true),
          minSize: 10,
        ),
      );
    }

    if (state == 'rules') {
      final panel = m.rulesPanel();
      children.add(PanelBox(rect: panel));
      for (final line in _computeRulesLines(m)) {
        children.add(
          AnchoredFitText(
            text: line.text,
            position: line.position,
            maxWidth: line.maxWidth,
            baseSize: line.size,
            minSize: line.minSize,
            styleBuilder: (size) =>
                bodyStyle(size: size, color: AppColors.ivory, shadow: false),
          ),
        );
      }
    } else if (state == 'target') {
      final rects = m.targetGrid();
      for (var i = 0; i < rects.length; i++) {
        final rect = rects[i];
        final score = targetScores[i];
        children.add(
          AnchoredFitText(
            text: AppTexts.tr('t${score}_d'),
            position: Offset(
              rect.left + (rect.width / 2).floorToDouble(),
              rect.bottom + m.font(12),
            ),
            maxWidth: rect.width + m.font(18),
            baseSize: m.font(20),
            minSize: 10,
            styleBuilder: (size) =>
                bodyStyle(size: size, color: AppColors.sand, bold: true),
          ),
        );
      }
    }

    for (final spec in _buttonSpecs(m, state)) {
      children.add(
        PositionedEgyptianButton(
          key: ValueKey('menu-button-${spec.key}'),
          rect: spec.rect,
          label: spec.label,
          onTap: () => _handleKey(spec.key),
        ),
      );
    }

    return SizedBox(
      width: m.w,
      height: m.h,
      child: Stack(clipBehavior: Clip.hardEdge, children: children),
    );
  }
}
