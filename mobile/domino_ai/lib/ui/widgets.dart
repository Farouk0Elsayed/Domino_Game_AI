import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

/// Measure the width of a single-line text at the given style.
double measureTextWidth(String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    maxLines: 1,
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.noScaling,
  )..layout();
  return painter.width;
}

/// Largest font size <= [base] whose rendered text fits [maxWidth]
/// (port of `fit_font_size`). Decrements by 1 from the base size.
double fitFontSize({
  required String text,
  required double maxWidth,
  required double base,
  double minimum = 10,
  required TextStyle Function(double size) styleBuilder,
}) {
  var size = math.max(minimum, base.floorToDouble());
  if (!maxWidth.isFinite || maxWidth <= 0) return size;
  while (size > minimum) {
    final width = measureTextWidth(text, styleBuilder(size));
    if (width <= maxWidth) break;
    size -= 1;
  }
  return math.max(minimum, size);
}

/// Split [text] into lines that fit [maxWidth] at the given style
/// (port of `wrap_text`).
List<String> wrapTextLines({
  required String text,
  required double maxWidth,
  required TextStyle style,
}) {
  final lines = <String>[];
  var current = '';
  for (final word in text.split(RegExp(r'\s+'))) {
    if (word.isEmpty) continue;
    final trial = current.isEmpty ? word : '$current $word';
    if (current.isEmpty || measureTextWidth(trial, style) <= maxWidth) {
      current = trial;
    } else {
      lines.add(current);
      current = word;
    }
  }
  if (current.isNotEmpty) lines.add(current);
  return lines;
}

/// Single-line text that shrinks from [baseSize] down to [minSize] to fit.
class FitText extends StatelessWidget {
  const FitText({
    super.key,
    required this.text,
    required this.maxWidth,
    required this.baseSize,
    required this.styleBuilder,
    this.minSize = 8,
    this.align = TextAlign.center,
  });

  final String text;
  final double maxWidth;
  final double baseSize;
  final double minSize;
  final TextStyle Function(double size) styleBuilder;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final size = fitFontSize(
      text: text,
      maxWidth: maxWidth,
      base: baseSize,
      minimum: minSize,
      styleBuilder: styleBuilder,
    );
    return Text(
      text,
      style: styleBuilder(size),
      maxLines: 1,
      softWrap: false,
      textAlign: align,
      textScaler: TextScaler.noScaling,
      overflow: TextOverflow.visible,
    );
  }
}

enum TextAnchor { center, left, right, midTop }

/// A screen-positioned [FitText], reproducing the Pygame text anchors.
class AnchoredFitText extends StatelessWidget {
  const AnchoredFitText({
    super.key,
    required this.text,
    required this.position,
    required this.maxWidth,
    required this.baseSize,
    required this.styleBuilder,
    this.minSize = 8,
    this.anchor = TextAnchor.center,
  });

  final String text;

  /// Anchor point in layout coordinates (absolute, like Pygame `pos`).
  final Offset position;

  /// The width available for fitting/shrinking the text.
  final double maxWidth;
  final double baseSize;
  final double minSize;
  final TextStyle Function(double size) styleBuilder;
  final TextAnchor anchor;

  @override
  Widget build(BuildContext context) {
    final boxHeight = math.max(18.0, baseSize * 1.5);
    late final double left;
    late final double top;
    late final Alignment alignment;
    switch (anchor) {
      case TextAnchor.center:
        left = position.dx - maxWidth / 2;
        top = position.dy - boxHeight / 2;
        alignment = Alignment.center;
      case TextAnchor.left:
        left = position.dx;
        top = position.dy - boxHeight / 2;
        alignment = Alignment.centerLeft;
      case TextAnchor.right:
        left = position.dx - maxWidth;
        top = position.dy - boxHeight / 2;
        alignment = Alignment.centerRight;
      case TextAnchor.midTop:
        left = position.dx - maxWidth / 2;
        top = position.dy;
        alignment = Alignment.topCenter;
    }
    return Positioned(
      left: left,
      top: top,
      width: maxWidth,
      height: boxHeight,
      child: Align(
        alignment: alignment,
        child: FitText(
          text: text,
          maxWidth: maxWidth,
          baseSize: baseSize,
          minSize: minSize,
          styleBuilder: styleBuilder,
          align: anchor == TextAnchor.left
              ? TextAlign.left
              : anchor == TextAnchor.right
              ? TextAlign.right
              : TextAlign.center,
        ),
      ),
    );
  }
}

/// Egyptian styled button (lapis gradient body, gold frame), port of `Button`.
class PositionedEgyptianButton extends StatefulWidget {
  const PositionedEgyptianButton({
    super.key,
    required this.rect,
    required this.label,
    required this.onTap,
    this.enabled = true,
  });

  final Rect rect;
  final String label;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  State<PositionedEgyptianButton> createState() =>
      _PositionedEgyptianButtonState();
}

class _PositionedEgyptianButtonState extends State<PositionedEgyptianButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final rect = widget.rect;
    final enabled = widget.enabled;
    final hovered = _hover && enabled;
    final top = hovered ? AppColors.lapisLight : AppColors.lapis;
    final borderColor = hovered ? AppColors.goldLight : AppColors.gold;
    final borderWidth = math.max(1.0, math.min(3.0, rect.height / 18));
    final labelSize = math.max(12.0, math.min(34.0, rect.height * 0.45));
    final textColor = enabled ? AppColors.ivory : AppColors.disabledText;

    return Positioned.fromRect(
      rect: rect,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: widget.label,
        child: MouseRegion(
          cursor: enabled && widget.onTap != null
              ? SystemMouseCursors.click
              : MouseCursor.defer,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: enabled ? widget.onTap : null,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [top, AppColors.lapisDark],
                ),
                border: Border.all(
                  color: enabled ? borderColor : AppColors.disabled,
                  width: borderWidth,
                ),
              ),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: FitText(
                text: widget.label,
                maxWidth: rect.width - 16,
                baseSize: labelSize,
                minSize: 11,
                styleBuilder: (size) =>
                    bodyStyle(size: size, color: textColor, bold: true),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Translucent rounded panel with gold border (port of `draw_panel`).
class PanelBox extends StatelessWidget {
  const PanelBox({
    super.key,
    required this.rect,
    this.color = const Color.fromARGB(190, 10, 20, 55),
    this.border = AppColors.gold,
    this.radius = 14,
    this.borderWidth = 2,
    this.child,
  });

  final Rect rect;
  final Color color;
  final Color border;
  final double radius;
  final double borderWidth;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Positioned.fromRect(
      rect: rect,
      child: Container(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: border, width: borderWidth),
        ),
        child: child,
      ),
    );
  }
}
