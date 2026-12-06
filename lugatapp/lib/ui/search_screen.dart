import 'dart:async';

import 'package:flutter/material.dart';

import '../data/dictionary.dart';
import '../data/update_check.dart';
import 'components/app_toast.dart';
import 'components/entry_header.dart';
import 'components/ottoman_text_style.dart';
import 'components/search_bar.dart';
import 'debug_mode.dart';
import 'labels.dart';
import 'licenses_screen.dart';
import 'theme/tokens.dart';
import 'translate_screen.dart';

/// Unstyled search screen for testing the dictionary.
class SearchScreen extends StatefulWidget {
  /// The searched dictionary, or a future of it. The screen shows at once;
  /// a query made before the dictionary is ready runs when it arrives.
  final FutureOr<Dictionary> dictionary;

  /// How long typing must pause before a live search runs; zero searches on
  /// every change. Submitting always searches at once.
  final Duration liveSearchDelay;

  /// The sentence transliterator opened by the app bar's translate button;
  /// without it the button is hidden.
  final FutureOr<SentenceTranslator>? translator;

  /// Asked once when the screen opens whether a newer release exists; when
  /// it answers true, [updateMessage] is shown. Null skips the check.
  final Future<bool> Function()? checkForUpdate;

  /// Opens [UpdateCheck.downloadUrl] when [updateMessage] is tapped.
  final UrlOpener openUrl;

  /// Creates the search screen.
  const SearchScreen({
    super.key,
    required this.dictionary,
    this.liveSearchDelay = Duration.zero,
    this.translator,
    this.checkForUpdate,
    this.openUrl = LicensesScreen.openInBrowser,
  });

  /// Shown when [checkForUpdate] finds a newer release.
  static const String updateMessage = 'Yeni sürüm var! İndirmek için tıklayın';

  /// How long [updateMessage] stays on screen.
  static const Duration updateMessageFor = Duration(seconds: 8);

  /// Tooltip of the app bar button that opens the translate screen.
  static const String translateTooltip = 'Çeviri';

  /// App bar title.
  static const String title = 'LÜGÂT';

  /// The first prompt, shown when the search field becomes empty.
  static const String prompt = 'Kelime ara\n(kalem, klm, قلم)';

  /// Shown in turn in the middle of the screen while the search field is
  /// empty, starting with [prompt] and wrapping around after the last.
  static const List<String> prompts = [
    prompt,
    'Kelimenin Osmanlıca imlâsını öğrenin',
    'Kök hecelerle aratma yapabilirsiniz\n(klm, mlk, ktab)',
    'Osmanlıca yazın, Latin sonucu görün',
    'Eklerle beraber yazabilirsiniz\n(kalem-ler-im)',
    'Hızlı, ücretsiz, çevrimdışı',
  ];

  /// How long each of [prompts] stays before the next one.
  static const Duration promptInterval = Duration(seconds: 5);

  /// Length of each fade between two [prompts]: the old one fades out
  /// first, then the next one fades in.
  static const Duration promptFade = Duration(milliseconds: 500);

  /// Shown in place of the page when the dictionary fails to open.
  static const String openError = 'Sözlük açılamadı';

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  String _query = '';
  bool _fieldEmpty = true;
  List<ResultView> _results = const [];
  bool _awaitingSuffix = false;
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  Timer? _liveSearch;
  Dictionary? _dictionary;
  String? _pending;
  Object? _openError;

  /// Minimum trimmed length for searching while typing, as in the HTML.
  static const int _liveMinLength = 2;

  @override
  void initState() {
    super.initState();
    _checkForUpdate();
    final dictionary = widget.dictionary;
    if (dictionary is Dictionary) {
      _dictionary = dictionary;
      return;
    }
    dictionary.then(
      (d) {
        if (!mounted) return;
        _dictionary = d;
        final pending = _pending;
        _pending = null;
        if (pending != null) _search(pending);
      },
      onError: (Object e) {
        if (mounted) setState(() => _openError = e);
      },
    );
  }

  Future<void> _checkForUpdate() async {
    final check = widget.checkForUpdate;
    if (check == null) return;
    final bool available;
    try {
      available = await check();
    } on Object {
      return;
    }
    if (!available || !mounted) return;
    AppToast.show(
      context,
      SearchScreen.updateMessage,
      visibleFor: SearchScreen.updateMessageFor,
      onTap: () => widget.openUrl(UpdateCheck.downloadUrl),
    );
  }

  @override
  void dispose() {
    _liveSearch?.cancel();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _searchEntry(EntryView entry) {
    final term = entry.latin ?? entry.arabic;
    if (term == null) return;
    _controller.value = TextEditingValue(
      text: term,
      selection: TextSelection.collapsed(offset: term.length),
    );
    FocusScope.of(context).unfocus();
    setState(() => _fieldEmpty = false);
    _search(term);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _search(String text) {
    _liveSearch?.cancel();
    final query = text.trim();
    if (query.isEmpty) return;
    final dictionary = _dictionary;
    if (dictionary == null) {
      _pending = query;
      return;
    }
    final results = dictionary.search(query);
    setState(() {
      _query = query;
      _results = results;
      _awaitingSuffix = results.isEmpty && dictionary.awaitsSuffix(query);
    });
  }

  void _onChanged(String text) {
    _liveSearch?.cancel();
    _pending = null;
    final query = text.trim();
    if (query.isEmpty) {
      setState(() {
        _fieldEmpty = true;
        _query = '';
        _results = const [];
      });
      return;
    }
    if (_fieldEmpty) setState(() => _fieldEmpty = false);
    if (query.length < _liveMinLength) return;
    final delay = widget.liveSearchDelay;
    if (delay == Duration.zero) return _search(text);
    _liveSearch = Timer(delay, () => _search(text));
  }

  @override
  Widget build(BuildContext context) {
    final c = LugatColors.of(context);
    final rest = _results.skip(1).toList();
    final EntryHeaderData? header = _results.isNotEmpty
        ? EntryHeaderData.fromResult(_results.first, query: _query)
        : _query.isNotEmpty
        ? _awaitingSuffix
              ? EntryHeaderData.awaitingSuffix(_query)
              : EntryHeaderData.notFound(_query)
        : null;
    final headerName = _results.isNotEmpty
        ? 'EntryHeader · ${_results.first.group.name}'
        : _awaitingSuffix
        ? 'EntryHeader · awaitingSuffix'
        : 'EntryHeader · notFound';
    const padding = EdgeInsets.fromLTRB(
      LugatSpacing.pageMargin,
      LugatSpacing.gutterXl,
      LugatSpacing.pageMargin,
      LugatSpacing.gutterXl,
    );
    final Widget page;
    if (_openError != null) {
      page = Center(child: Text('${SearchScreen.openError}: $_openError'));
    } else if (_fieldEmpty) {
      page = Center(
        child: DebugTag(
          name: 'Prompt',
          child: _RotatingPrompt(
            style: LugatType.bodyLg.copyWith(
              color: c.explanation,
              fontFamilyFallback: const [LugatFonts.ottoman],
            ),
          ),
        ),
      );
    } else {
      page = Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null)
            DebugTag(
              name: headerName,
              child: EntryHeader(data: header),
            ),
          if (rest.isNotEmpty) ...[
            const SizedBox(height: LugatSpacing.gutterXl),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, r) in rest.indexed)
                  DebugTag(
                    name: 'ResultTile ${i + 2} · ${r.group.name}',
                    child: _ResultTile(r, onEntryTap: _searchEntry),
                  ),
              ],
            ),
          ],
        ],
      );
    }
    final titleStyle = Theme.of(context).textTheme.titleLarge?.copyWith(
      color: c.primary,
      fontWeight: FontWeight.w700,
      fontVariations: const [FontVariation('wght', 700)],
    );
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                controller: _scroll,
                slivers: [
                  SliverAppBar(
                    floating: true,
                    centerTitle: true,
                    title: DebugTag(
                      name: 'AppBar.title',
                      child: Text(SearchScreen.title, style: titleStyle),
                    ),
                    actions: [
                      if (widget.translator case final translator?)
                        DebugTag(
                          name: 'AppBar.translate',
                          child: IconButton(
                            tooltip: SearchScreen.translateTooltip,
                            icon: const Icon(Icons.translate),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    TranslateScreen(translator: translator),
                              ),
                            ),
                          ),
                        ),
                      DebugTag(
                        name: 'AppBar.licenses',
                        child: IconButton(
                          tooltip: 'Lisanslar',
                          icon: const Icon(Icons.info_outline),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const LicensesScreen(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Flexible(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: LugatSpacing.maxContentWidth,
                            ),
                            child: Padding(padding: padding, child: page),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: LugatSpacing.maxContentWidth,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    LugatSpacing.pageMargin,
                    LugatSpacing.gutterSm,
                    LugatSpacing.pageMargin,
                    LugatSpacing.gutterSm + LugatSpacing.gutterLg,
                  ),
                  child: LugatSearchBar(
                    controller: _controller,
                    onChanged: _onChanged,
                    onSubmitted: _search,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RotatingPrompt extends StatefulWidget {
  final TextStyle style;

  const _RotatingPrompt({required this.style});

  @override
  State<_RotatingPrompt> createState() => _RotatingPromptState();
}

class _RotatingPromptState extends State<_RotatingPrompt> {
  int _index = 0;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(SearchScreen.promptInterval, (_) {
      setState(() => _index = (_index + 1) % SearchScreen.prompts.length);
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
      duration: SearchScreen.promptFade * 2,
      switchInCurve: const Interval(0.5, 1),
      switchOutCurve: const Interval(0.5, 1),
      layoutBuilder: (current, previous) =>
          Stack(alignment: Alignment.center, children: [...previous, ?current]),
      child: Text(
        SearchScreen.prompts[_index],
        key: ValueKey(_index),
        textAlign: TextAlign.center,
        style: widget.style,
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  final ResultView result;
  final ValueChanged<EntryView> onEntryTap;

  const _ResultTile(this.result, {required this.onEntryTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        for (final e in result.entries)
          DebugTag(
            name: 'Entry #${e.id}',
            child: InkWell(
              onTap: e.latin == null && e.arabic == null
                  ? null
                  : () => onEntryTap(e),
              child: _EntryBlock(e),
            ),
          ),
      ],
    );
  }
}

class _EntryBlock extends StatelessWidget {
  final EntryView entry;

  const _EntryBlock(this.entry);

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final etymology = e.etymology.isEmpty ? missing : e.etymology.join(', ');
    final arabicStyle = ottomanTextStyle(
      context,
      const TextStyle(fontSize: 24),
    );
    final vocalizedStyle = ottomanTextStyle(
      context,
      const TextStyle(fontSize: 20),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          e.arabic ?? missing,
          textDirection: TextDirection.rtl,
          style: arabicStyle,
        ),
        for (final v in e.arabicVocalized)
          Text(v, textDirection: TextDirection.rtl, style: vocalizedStyle),
        Text(e.latin ?? '$missing (çevrilemedi)'),
        Text('$etymology • ${posLabel(e.pos)}'),
        for (final (i, s) in e.senses.indexed) Text('${i + 1}. ${s.text}'),
        if (e.senses.any((s) => s.isPivotMeaning))
          const Text(EntryHeaderData.pivotNote),
        if (e.sources.isNotEmpty)
          DebugTag(name: 'Entry.sources', child: _Sources(e.sources)),
      ],
    );
  }
}

class _Sources extends StatelessWidget {
  final List<SourceView> sources;

  const _Sources(this.sources);

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      title: const Text('Kaynaklar'),
      dense: true,
      tilePadding: EdgeInsets.zero,
      childrenPadding: EdgeInsets.zero,
      shape: const Border(),
      collapsedShape: const Border(),
      expandedAlignment: Alignment.centerLeft,
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [for (final s in sources) Text('${s.source} · ${s.license}')],
    );
  }
}
