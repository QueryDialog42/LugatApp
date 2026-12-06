import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:lugat_core/lugat_core.dart';

import '../../data/dictionary.dart';
import '../debug_mode.dart';
import '../labels.dart';
import '../theme/tokens.dart';
import 'app_toast.dart';
import 'ottoman_scripts_dialog.dart';
import 'ottoman_text_style.dart';

/// One line under the meta line: a numbered sense or a word-class label that
/// starts another merged entry's senses.
class EntryLine {
  /// The line text.
  final String text;

  /// Whether this line labels a group of senses (styled like the meta line).
  final bool isLabel;

  /// Creates a line.
  const EntryLine(this.text, {this.isLabel = false});

  @override
  bool operator ==(Object other) =>
      other is EntryLine && other.text == text && other.isLabel == isLabel;

  @override
  int get hashCode => Object.hash(text, isLabel);

  @override
  String toString() => isLabel ? '[$text]' : text;
}

/// What the entry header shows.
class EntryHeaderData {
  /// The large Latin headword.
  final String latin;

  /// The Ottoman spelling; null shows nothing (the HTML's no-result state).
  final String? ottoman;

  /// The meta line, e.g. `Arapça • İsim`.
  final String meta;

  /// Senses and group labels below the meta line.
  final List<EntryLine> lines;

  /// Creates header data.
  const EntryHeaderData({
    required this.latin,
    required this.ottoman,
    required this.meta,
    required this.lines,
  });

  /// Meta line of the HTML's no-result state.
  static const String notFoundMeta = 'Kayıt bulunamadı';

  /// Message of the HTML's no-result state.
  static const String notFoundMessage =
      'Aradığınız kelime sözlükte yer almıyor. '
      'Başka bir Osmanlıca veya Latin harfli kelime deneyin.';

  /// Shown after the senses when some of them were mapped through the
  /// Wiktionary translation tables.
  static const String pivotNote =
      'Vikisözlük çevirisinden eşlendi, doğrulanmadı';

  /// Marks an entry without a Latin transliteration.
  static const String notTransliterated = 'çevrilemedi';

  /// Meta line of a word cut off inside a suffix.
  static const String awaitingSuffixMeta = 'Ek bekleniyor';

  /// The state of a [query] without results that a suffix can still finish
  /// (`yapd` on the way to `yapdıklar`): the query with a trailing hyphen,
  /// and no "not found" message.
  factory EntryHeaderData.awaitingSuffix(String query) {
    final text = query.trim();
    final rtl = containsArabicScript(text);
    return EntryHeaderData(
      latin: rtl ? '$text-\u200F' : '$text-',
      ottoman: null,
      meta: awaitingSuffixMeta,
      lines: const [],
    );
  }

  /// The HTML's no-result state for [query].
  factory EntryHeaderData.notFound(String query) => EntryHeaderData(
    latin: query.trim(),
    ottoman: null,
    meta: notFoundMeta,
    lines: const [EntryLine(notFoundMessage)],
  );

  /// The best result. Merged entries that share the same meta line pool their
  /// senses; otherwise each further group starts with its own label.
  ///
  /// When [query] is given and the result was found by stripping suffixes,
  /// the Ottoman spelling is the derived form of the query. The Latin
  /// headword is a Latin query as typed; for an Arabic-script query it is the
  /// derived Latin form, or the root's Latin spelling when there is none.
  factory EntryHeaderData.fromResult(ResultView result, {String? query}) {
    final primary = result.entries.first;
    final derived = result.derivedOttoman;
    final latin = derived == null || query == null
        ? primary.latin ?? missing
        : containsArabicScript(query)
        ? result.derivedLatin ?? primary.latin ?? missing
        : query.trim();
    final ottoman = derived ?? primary.arabic ?? missing;
    final withSenses = [
      for (final e in result.entries)
        if (e.senses.isNotEmpty) e,
    ];
    if (withSenses.isEmpty) {
      return EntryHeaderData(
        latin: latin,
        ottoman: ottoman,
        meta: _meta(primary),
        lines: const [],
      );
    }
    final groups = <String, List<SenseView>>{};
    for (final e in withSenses) {
      groups.putIfAbsent(_meta(e), () => []).addAll(e.senses);
    }
    final lines = <EntryLine>[];
    for (final (i, MapEntry(key: meta, value: senses))
        in groups.entries.indexed) {
      if (i > 0) lines.add(EntryLine(meta, isLabel: true));
      for (final (n, s) in senses.indexed) {
        lines.add(
          EntryLine(senses.length > 1 ? '${n + 1}. ${s.text}' : s.text),
        );
      }
    }
    if (withSenses.any((e) => e.senses.any((s) => s.isPivotMeaning))) {
      lines.add(const EntryLine(pivotNote, isLabel: true));
    }
    return EntryHeaderData(
      latin: latin,
      ottoman: ottoman,
      meta: groups.keys.first,
      lines: lines,
    );
  }

  static String _meta(EntryView e) => [
    e.etymology.isEmpty ? missing : e.etymology.join(', '),
    posLabel(e.pos),
    if (e.latin == null) notTransliterated,
  ].join(' • ');
}

/// The "Active word definition" section: headword row, meta line, meanings.
class EntryHeader extends StatelessWidget {
  /// What to show.
  final EntryHeaderData data;

  /// Creates the header.
  const EntryHeader({super.key, required this.data});

  /// Accessible hint of the tappable Ottoman spelling.
  static const String showScriptsHint = 'Farklı yazı türlerinde göster';

  /// Accessible hint of the long-pressable Ottoman spelling.
  static const String copyHint = 'Osmanlıca yazımı kopyala';

  /// Toast shown after the Ottoman spelling is copied.
  static const String copiedMessage = 'Osmanlıca yazım kopyalandı';

  @override
  Widget build(BuildContext context) {
    final c = LugatColors.of(context);
    final latinStyle = LugatType.displayLg.copyWith(
      color: c.primary,
      fontFamilyFallback: const [LugatFonts.ottoman],
    );
    final ottomanStyle = ottomanTextStyle(
      context,
      LugatType.displayLg.copyWith(color: c.primary, letterSpacing: 0),
    );
    final metaStyle = LugatType.labelSm.copyWith(
      color: c.explanation,
      fontFamilyFallback: const [LugatFonts.ottoman],
    );
    final bodyStyle = LugatType.bodyLg.copyWith(
      color: c.explanation,
      fontFamilyFallback: const [LugatFonts.ottoman],
    );
    return Padding(
      padding: const EdgeInsets.only(top: LugatSpacing.gutterMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _HeadwordRow(
            latin: data.latin,
            ottoman: data.ottoman,
            latinStyle: latinStyle,
            ottomanStyle: ottomanStyle,
          ),
          const SizedBox(height: LugatSpacing.gutterMd),
          DebugTag(
            name: 'EntryHeader.meta',
            child: Text(data.meta, style: metaStyle),
          ),
          if (data.lines.isNotEmpty) ...[
            const SizedBox(height: LugatSpacing.gutterMd),
            DebugTag(
              name: 'EntryHeader.senses',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, line) in data.lines.indexed) ...[
                    if (i > 0)
                      SizedBox(
                        height: line.isLabel
                            ? LugatSpacing.gutterMd
                            : LugatSpacing.gutterSm,
                      ),
                    Text(
                      line.text,
                      style: line.isLabel ? metaStyle : bodyStyle,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeadwordRow extends StatelessWidget {
  final String latin;
  final String? ottoman;
  final TextStyle latinStyle;
  final TextStyle ottomanStyle;

  const _HeadwordRow({
    required this.latin,
    required this.ottoman,
    required this.latinStyle,
    required this.ottomanStyle,
  });

  @override
  Widget build(BuildContext context) {
    final heading = DebugTag(
      name: 'EntryHeader.latin',
      child: Semantics(header: true, child: Text(latin, style: latinStyle)),
    );
    final ottoman = this.ottoman;
    if (ottoman == null || ottoman.isEmpty) return heading;
    final Widget spelling = Text(
      ottoman,
      textDirection: TextDirection.rtl,
      style: ottomanStyle,
    );
    return BaselineWrapRow(
      gap: LugatSpacing.gutterMd,
      children: [
        heading,
        DebugTag(
          name: 'EntryHeader.ottoman',
          child: ottoman == missing
              ? spelling
              : Semantics(
                  button: true,
                  onTapHint: EntryHeader.showScriptsHint,
                  onLongPressHint: EntryHeader.copyHint,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => showOttomanScriptsDialog(context, ottoman),
                      onLongPress: () async {
                        await Clipboard.setData(ClipboardData(text: ottoman));
                        if (context.mounted) {
                          AppToast.show(context, EntryHeader.copiedMessage);
                        }
                      },
                      child: spelling,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

/// Two children laid out like CSS `flex flex-wrap items-baseline
/// justify-between` with an equal row and column [gap]: on one line, aligned
/// on their alphabetic baselines at the start and end edges when both fit,
/// otherwise stacked at the start edge.
class BaselineWrapRow extends MultiChildRenderObjectWidget {
  /// Space between the children, horizontally or vertically.
  final double gap;

  /// Creates the row; [children] must hold exactly two widgets.
  const BaselineWrapRow({super.key, required this.gap, required super.children})
    : assert(children.length == 2);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderBaselineWrapRow(gap);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderBaselineWrapRow renderObject,
  ) {
    renderObject.gap = gap;
  }
}

class _WrapParentData extends ContainerBoxParentData<RenderBox> {}

/// Render object of [BaselineWrapRow].
class RenderBaselineWrapRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _WrapParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _WrapParentData> {
  /// Creates the render object with [_gap] between the children.
  RenderBaselineWrapRow(this._gap);

  double _gap;

  /// Space between the children, horizontally or vertically.
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _WrapParentData) {
      child.parentData = _WrapParentData();
    }
  }

  RenderBox get _first => firstChild!;
  RenderBox get _second => lastChild!;

  bool _fits(double maxWidth) =>
      _first.getMaxIntrinsicWidth(double.infinity) +
          _gap +
          _second.getMaxIntrinsicWidth(double.infinity) <=
      maxWidth;

  ({Size size, Offset a, Offset b}) _arrange(
    BoxConstraints constraints, {
    required bool dry,
  }) {
    final child = BoxConstraints(maxWidth: constraints.maxWidth);
    Size sizeOf(RenderBox box) {
      if (dry) return box.getDryLayout(child);
      box.layout(child, parentUsesSize: true);
      return box.size;
    }

    double baselineOf(RenderBox box, Size size) =>
        (dry
            ? box.getDryBaseline(child, TextBaseline.alphabetic)
            : box.getDistanceToBaseline(TextBaseline.alphabetic)) ??
        size.height;

    final sa = sizeOf(_first);
    final sb = sizeOf(_second);
    if (_fits(constraints.maxWidth)) {
      final ba = baselineOf(_first, sa);
      final bb = baselineOf(_second, sb);
      final top = ba > bb ? ba : bb;
      final a = Offset(0, top - ba);
      final width = constraints.hasBoundedWidth
          ? constraints.maxWidth
          : sa.width + _gap + sb.width;
      final b = Offset(width - sb.width, top - bb);
      final height = [
        a.dy + sa.height,
        b.dy + sb.height,
      ].reduce((x, y) => x > y ? x : y);
      return (size: constraints.constrain(Size(width, height)), a: a, b: b);
    }
    final width = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : (sa.width > sb.width ? sa.width : sb.width);
    return (
      size: constraints.constrain(Size(width, sa.height + _gap + sb.height)),
      a: Offset.zero,
      b: Offset(0, sa.height + _gap),
    );
  }

  @override
  void performLayout() {
    final r = _arrange(constraints, dry: false);
    (_first.parentData! as _WrapParentData).offset = r.a;
    (_second.parentData! as _WrapParentData).offset = r.b;
    size = r.size;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _arrange(constraints, dry: true).size;

  @override
  double computeMinIntrinsicWidth(double height) {
    final a = _first.getMinIntrinsicWidth(height);
    final b = _second.getMinIntrinsicWidth(height);
    return a > b ? a : b;
  }

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _first.getMaxIntrinsicWidth(height) +
      _gap +
      _second.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _arrange(BoxConstraints(maxWidth: width), dry: true).size.height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
