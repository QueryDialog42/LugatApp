import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'debug_mode.dart';
import 'settings_scope.dart';
import 'theme/tokens.dart';

/// The license page, with the debug-mode and dark-mode switches below it.
class LicensesScreen extends StatefulWidget {
  /// Creates the screen.
  const LicensesScreen({super.key});

  /// Label of the debug-mode switch.
  static const String debugModeLabel = 'Debug mode';

  /// Label of the dark-mode switch.
  static const String darkModeLabel = 'Dark mode';

  /// Application name at the top of the license page.
  static const String applicationName = 'LÜGÂT';

  /// The version line under the application name, e.g. `Sürüm 0.1.0 (1)`.
  static String versionLabel(PackageInfo info) => info.buildNumber.isEmpty
      ? 'Sürüm ${info.version}'
      : 'Sürüm ${info.version} (${info.buildNumber})';

  @override
  State<LicensesScreen> createState() => _LicensesScreenState();
}

class _LicensesScreenState extends State<LicensesScreen> {
  final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();

  @override
  Widget build(BuildContext context) {
    final debug = DebugMode.switchOf(context);
    final settings = SettingsScope.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final nameStyle = theme.textTheme.headlineSmall?.copyWith(
      color: LugatColors.of(context).primary,
      fontWeight: FontWeight.w700,
      fontVariations: const [FontVariation('wght', 700)],
    );
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: DebugTag(
              name: 'LicensesScreen.licenses',
              child: Theme(
                data: theme.copyWith(
                  textTheme: theme.textTheme.copyWith(headlineSmall: nameStyle),
                ),
                child: FutureBuilder<PackageInfo>(
                  future: _packageInfo,
                  builder: (context, snapshot) => LicensePage(
                    applicationName: LicensesScreen.applicationName,
                    applicationVersion: snapshot.hasData
                        ? LicensesScreen.versionLabel(snapshot.requireData)
                        : null,
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Column(
              children: [
                DebugTag(
                  name: 'LicensesScreen.debugSwitch',
                  child: SwitchListTile(
                    title: const Text(LicensesScreen.debugModeLabel),
                    value: DebugMode.of(context),
                    onChanged: debug == null ? null : (v) => debug.value = v,
                  ),
                ),
                DebugTag(
                  name: 'LicensesScreen.darkModeSwitch',
                  child: SwitchListTile(
                    title: const Text(LicensesScreen.darkModeLabel),
                    value: dark,
                    onChanged: settings == null
                        ? null
                        : (v) => settings.themeMode = v
                              ? ThemeMode.dark
                              : ThemeMode.light,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
