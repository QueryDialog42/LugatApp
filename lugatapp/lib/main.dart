import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/dictionary.dart';
import 'data/settings.dart';
import 'ui/debug_mode.dart';
import 'ui/search_screen.dart';
import 'ui/theme/app_theme.dart';
import 'ui/settings_scope.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final (name, dir) in const [
      ('Noto Naskh Arabic', 'noto_naskh_arabic'),
      ('Crimson Pro', 'crimson_pro'),
      ('Commissioner', 'commissioner'),
      ('Amiri', 'amiri'),
      ('Aref Ruqaa', 'aref_ruqaa'),
      ('Noto Nastaliq Urdu', 'noto_nastaliq_urdu'),
      ('Lugat Sülüs', 'lugat_sulus'),
    ]) {
      final ofl = await rootBundle.loadString('assets/fonts/$dir/OFL.txt');
      yield LicenseEntryWithLineBreaks([name], ofl);
    }
    for (final (name, dir) in const [
      ('Aref Ruqaa', 'aref_ruqaa'),
      ('Lugat Sülüs', 'lugat_sulus'),
    ]) {
      final log = await rootBundle.loadString('assets/fonts/$dir/FONTLOG.txt');
      yield LicenseEntryWithLineBreaks([name], log);
    }
  });
  runApp(LugatApp(settings: await AppSettings.load()));
}

/// The app root: opens the dictionary, then shows the search screen.
class LugatApp extends StatefulWidget {
  /// The saved user settings.
  final AppSettings settings;

  /// Creates the app with the saved [settings].
  const LugatApp({super.key, required this.settings});

  @override
  State<LugatApp> createState() => _LugatAppState();
}

class _LugatAppState extends State<LugatApp> {
  final Future<SqliteDictionary> _dictionary = SqliteDictionary.open();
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
      home: FutureBuilder<SqliteDictionary>(
        future: _dictionary,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Scaffold(body: Text('Sözlük açılamadı: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Scaffold(
              body: Center(child: Text('Sözlük hazırlanıyor…')),
            );
          }
          return SearchScreen(dictionary: snapshot.data!);
        },
      ),
    );
  }
}
