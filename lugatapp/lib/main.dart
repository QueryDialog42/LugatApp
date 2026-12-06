import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'data/dictionary.dart';
import 'data/settings.dart';
import 'data/update_check.dart';
import 'splash.dart';
import 'ui/debug_mode.dart';
import 'ui/lazy_fonts.dart';
import 'ui/search_screen.dart';
import 'ui/theme/app_theme.dart';
import 'ui/settings_scope.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dictionary = openSqliteDictionary()..ignore();
  dictionary.whenComplete(hideSplash).ignore();
  final settings = await AppSettings.load();
  LazyFonts.ensure(settings.ottomanFont).ignore();
  runApp(LugatApp(settings: settings, dictionary: dictionary));
}

/// How long typing must pause before a live search runs on the web, where
/// search runs in dart2js over the wasm SQLite build; native platforms
/// search on every change.
const Duration webLiveSearchDelay = Duration(milliseconds: 120);

/// The app root: shows the search screen at once while the dictionary
/// opens.
class LugatApp extends StatefulWidget {
  /// The saved user settings.
  final AppSettings settings;

  /// The dictionary being opened; null opens the bundled one.
  final Future<SqliteDictionary>? dictionary;

  /// Creates the app with the saved [settings].
  const LugatApp({super.key, required this.settings, this.dictionary});

  @override
  State<LugatApp> createState() => _LugatAppState();
}

class _LugatAppState extends State<LugatApp> {
  late final Future<SqliteDictionary> _dictionary =
      widget.dictionary ?? openSqliteDictionary();
  final ValueNotifier<bool> _debugMode = ValueNotifier(false);

  @override
  void dispose() {
    _debugMode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DebugMode(
      notifier: _debugMode,
      child: SettingsScope(
        notifier: widget.settings,
        child: ListenableBuilder(
          listenable: widget.settings,
          builder: (context, _) => _app(widget.settings.themeMode),
        ),
      ),
    );
  }

  Widget _app(ThemeMode mode) {
    return MaterialApp(
      title: 'Lügât',
      theme: lugatTheme(Brightness.light),
      darkTheme: lugatTheme(Brightness.dark),
      themeMode: mode,
      debugShowCheckedModeBanner: false,
      home: SearchScreen(
        dictionary: _dictionary,
        translator: _dictionary,
        liveSearchDelay: kIsWeb ? webLiveSearchDelay : Duration.zero,
        checkForUpdate:
            !kIsWeb && defaultTargetPlatform == TargetPlatform.android
            ? UpdateCheck.isUpdateAvailable
            : null,
      ),
    );
  }
}
