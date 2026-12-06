import 'package:material_ui/material_ui.dart';

import 'theme/tokens.dart';

/// Shares the debug-mode switch with the widgets below it.
class DebugMode extends InheritedNotifier<ValueNotifier<bool>> {
  /// Provides [notifier] as the debug-mode switch to [child].
  const DebugMode({
    super.key,
    required ValueNotifier<bool> super.notifier,
    required super.child,
  });

  /// Whether debug mode is on; rebuilds [context] when it changes.
  static bool of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<DebugMode>()
          ?.notifier
          ?.value ??
      false;

  /// The switch itself, to turn debug mode on or off.
  static ValueNotifier<bool>? switchOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<DebugMode>()?.notifier;
}

/// Outlines [child] and names it while debug mode is on, so a part of the
/// screen can be referred to by [name]. Layout is the same either way.
class DebugTag extends StatelessWidget {
  /// The reference name shown on the outline.
  final String name;

  /// The tagged widget.
  final Widget child;

  /// Creates a tag.
  const DebugTag({super.key, required this.name, required this.child});

  /// Outline and label color.
  static const Color color = Color(0xFFD81B60);

  @override
  Widget build(BuildContext context) {
    if (!DebugMode.of(context)) return child;
    return CustomPaint(foregroundPainter: _TagPainter(name), child: child);
  }
}

class _TagPainter extends CustomPainter {
  final String name;

  _TagPainter(this.name);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = DebugTag.color,
    );
    final label = TextPainter(
      text: TextSpan(
        text: name,
        style: const TextStyle(
          fontFamily: LugatFonts.body,
          fontSize: 9,
          height: 1.2,
          fontWeight: FontWeight.w600,
          fontVariations: [FontVariation('wght', 600)],
          color: Color(0xFFFFFFFF),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.drawRect(
      Rect.fromLTWH(0, 0, label.width + 6, label.height),
      Paint()..color = DebugTag.color.withValues(alpha: 0.85),
    );
    label.paint(canvas, const Offset(3, 0));
    label.dispose();
  }

  @override
  bool shouldRepaint(_TagPainter old) => old.name != name;
}
