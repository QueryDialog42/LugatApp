import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lugat_core/lugat_core.dart';

import '../debug_mode.dart';
import '../theme/tokens.dart';

/// The `searchbar-standard` component: a rounded field with a centered input
/// and a search button, whose border turns `accent` while focused.
class LugatSearchBar extends StatefulWidget {
  /// Called on every edit with the raw text.
  final ValueChanged<String> onChanged;

  /// Called when the user submits from the keyboard or the search button.
  final ValueChanged<String> onSubmitted;

  /// Optional controller for the input text.
  final TextEditingController? controller;

  /// Most characters the input accepts; defaults to [maxLength].
  final int inputLimit;

  /// Most lines the input grows to before it scrolls; long text wraps when
  /// it is more than one.
  final int maxLines;

  /// Placeholder text; defaults to [placeholder].
  final String hintText;

  /// Accessible label of the button; defaults to [buttonLabel].
  final String buttonSemantics;

  /// Creates the search bar.
  const LugatSearchBar({
    super.key,
    required this.onChanged,
    required this.onSubmitted,
    this.controller,
    this.inputLimit = maxLength,
    this.maxLines = 1,
    this.hintText = placeholder,
    this.buttonSemantics = buttonLabel,
  });

  /// Input placeholder.
  static const String placeholder = 'Buradan aratın';

  /// Accessible label of the search button.
  static const String buttonLabel = 'Ara';

  /// Most characters the input accepts; longer typed or pasted text is cut.
  static const int maxLength = 100;

  @override
  State<LugatSearchBar> createState() => _LugatSearchBarState();
}

class _LugatSearchBarState extends State<LugatSearchBar> {
  final _focus = FocusNode();
  TextEditingController? _ownController;

  TextEditingController get _controller =>
      widget.controller ?? (_ownController ??= TextEditingController());

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    _ownController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = LugatColors.of(context);
    final rtl = containsArabicScript(_controller.text);
    final inputStyle = LugatType.bodyLg.copyWith(
      color: c.onSurface,
      fontFamilyFallback: const [LugatFonts.ottoman],
    );
    final strut = StrutStyle.fromTextStyle(
      LugatType.bodyLg,
      forceStrutHeight: true,
    );
    return DebugTag(
      name: 'SearchBar',
      child: AnimatedContainer(
        duration: LugatMotion.stateChange,
        curve: LugatMotion.stateChangeCurve,
        padding: const EdgeInsets.symmetric(
          horizontal: LugatSpacing.gutterMd,
          vertical: LugatSpacing.gutterSm,
        ),
        decoration: BoxDecoration(
          color: c.surfaceContainerHigh,
          border: Border.all(
            color: _focus.hasFocus ? c.accent : c.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(LugatRadii.lg),
        ),
        child: Row(
          children: [
            const SizedBox(width: LugatSpacing.gutterLg),
            Expanded(
              child: DebugTag(
                name: 'SearchBar.input',
                child: TextField(
                  controller: _controller,
                  focusNode: _focus,
                  onChanged: (text) {
                    setState(() {});
                    widget.onChanged(text);
                  },
                  onSubmitted: widget.onSubmitted,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(widget.inputLimit),
                  ],
                  minLines: 1,
                  maxLines: widget.maxLines,
                  textInputAction: TextInputAction.search,
                  autocorrect: false,
                  enableSuggestions: false,
                  textAlign: TextAlign.center,
                  textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                  style: inputStyle,
                  strutStyle: strut,
                  cursorColor: c.onSurface,
                  decoration: InputDecoration(
                    hint: Text(
                      widget.hintText,
                      style: inputStyle.copyWith(color: c.explanation),
                      strutStyle: strut,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    border: InputBorder.none,
                    isCollapsed: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                ),
              ),
            ),
            DebugTag(
              name: 'SearchBar.button',
              child: _SearchButton(
                label: widget.buttonSemantics,
                onPressed: () => widget.onSubmitted(_controller.text),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchButton extends StatefulWidget {
  final String label;
  final VoidCallback onPressed;

  const _SearchButton({required this.label, required this.onPressed});

  @override
  State<_SearchButton> createState() => _SearchButtonState();
}

class _SearchButtonState extends State<_SearchButton> {
  bool _pressed = false;
  bool _hovered = false;

  void _set(bool v) => setState(() => _pressed = v);

  @override
  Widget build(BuildContext context) {
    final c = LugatColors.of(context);
    return Semantics(
      button: true,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _set(true),
          onTapUp: (_) => _set(false),
          onTapCancel: () => _set(false),
          onTap: widget.onPressed,
          child: SizedBox(
            width: LugatSpacing.gutterLg,
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(
                end: _pressed || _hovered ? c.secondary : c.primary,
              ),
              duration: LugatMotion.stateChange,
              curve: LugatMotion.stateChangeCurve,
              builder: (context, color, _) =>
                  Icon(Icons.search, size: 16, color: color),
            ),
          ),
        ),
      ),
    );
  }
}
