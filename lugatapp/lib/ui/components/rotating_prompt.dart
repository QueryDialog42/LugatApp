import 'dart:async';

import 'package:flutter/widgets.dart';

/// Shows [prompts] in turn, each for [interval], starting with the first
/// and wrapping around after the last. Between two prompts the old one
/// fades out for [fade], then the next one fades in for [fade].
class RotatingPrompt extends StatefulWidget {
  /// The texts shown in turn.
  final List<String> prompts;

  /// How long each prompt stays before the next one.
  final Duration interval;

  /// Length of each half of the change: fading out, then fading in.
  final Duration fade;

  /// Style of every prompt.
  final TextStyle style;

  /// Creates a rotating prompt.
  const RotatingPrompt({
    super.key,
    required this.prompts,
    required this.interval,
    required this.fade,
    required this.style,
  });

  @override
  State<RotatingPrompt> createState() => _RotatingPromptState();
}

class _RotatingPromptState extends State<RotatingPrompt> {
  int _index = 0;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.interval, (_) {
      setState(() => _index = (_index + 1) % widget.prompts.length);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: widget.fade * 2,
      switchInCurve: const Interval(0.5, 1),
      switchOutCurve: const Interval(0.5, 1),
      layoutBuilder: (current, previous) =>
          Stack(alignment: Alignment.center, children: [...previous, ?current]),
      child: Text(
        widget.prompts[_index],
        key: ValueKey(_index),
        textAlign: TextAlign.center,
        style: widget.style,
      ),
    );
  }
}
