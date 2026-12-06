import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// A short message that fades in above the bottom edge and dismisses itself.
class AppToast extends StatefulWidget {
  /// The message shown in the toast.
  final String message;

  /// Called once after the toast has faded out.
  final VoidCallback onDismissed;

  /// Called when the toast is tapped, before it fades out.
  final VoidCallback? onTap;

  /// How long this toast stays fully visible.
  final Duration duration;

  /// Creates a toast; prefer [show].
  const AppToast({
    super.key,
    required this.message,
    required this.onDismissed,
    this.onTap,
    this.duration = visibleFor,
  });

  /// How long a toast stays fully visible by default.
  static const Duration visibleFor = Duration(seconds: 2);

  /// Fade and slide duration.
  static const Duration transition = LugatMotion.stateChange;

  /// Space between the toast and the bottom edge, above the search bar; the
  /// on-screen keyboard's height is added while it is open.
  static const double bottomOffset = 96;

  static OverlayEntry? _current;

  /// Shows [message] in the root overlay for [visibleFor], replacing any
  /// visible toast. A tap calls [onTap], then fades the toast out.
  static void show(
    BuildContext context,
    String message, {
    VoidCallback? onTap,
    Duration visibleFor = AppToast.visibleFor,
  }) {
    final overlay = Overlay.of(context, rootOverlay: true);
    dismiss();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => AppToast(
        message: message,
        onTap: onTap,
        duration: visibleFor,
        onDismissed: () {
          if (_current == entry) _current = null;
          if (entry.mounted) entry.remove();
        },
      ),
    );
    _current = entry;
    overlay.insert(entry);
  }

  /// Removes the visible toast, if any.
  static void dismiss() {
    final entry = _current;
    _current = null;
    if (entry != null && entry.mounted) entry.remove();
  }

  @override
  State<AppToast> createState() => _AppToastState();
}

class _AppToastState extends State<AppToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppToast.transition,
    reverseDuration: AppToast.transition,
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: LugatMotion.stateChangeCurve,
    reverseCurve: LugatMotion.stateChangeCurve,
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.25),
    end: Offset.zero,
  ).animate(_fade);
  Timer? _timer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _controller.forward();
    _timer = Timer(widget.duration, _dismiss);
  }

  Future<void> _dismiss() async {
    if (_dismissing) return;
    _dismissing = true;
    _timer?.cancel();
    await _controller.reverse();
    if (mounted) widget.onDismissed();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = LugatColors.of(context);
    final onAccent =
        ThemeData.estimateBrightnessForColor(c.accent) == Brightness.dark
        ? Colors.white
        : Colors.black;
    return Positioned(
      left: LugatSpacing.pageMargin,
      right: LugatSpacing.pageMargin,
      bottom:
          AppToast.bottomOffset + MediaQuery.viewInsetsOf(context).bottom,
      child: Center(
        child: FadeTransition(
          opacity: _fade,
          child: SlideTransition(
            position: _slide,
            child: Semantics(
              liveRegion: true,
              container: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (!_dismissing) widget.onTap?.call();
                  _dismiss();
                },
                child: Material(
                  color: c.accent,
                  borderRadius: BorderRadius.circular(LugatRadii.md),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: LugatSpacing.gutterMd,
                      vertical: LugatSpacing.gutterSm + LugatSpacing.gutterXs,
                    ),
                    child: Text(
                      widget.message,
                      textAlign: TextAlign.center,
                      style: LugatType.labelLg.copyWith(color: onAccent),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
