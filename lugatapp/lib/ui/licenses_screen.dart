import 'package:flutter/material.dart';

import 'debug_mode.dart';
import 'settings_scope.dart';

/// The license page, with the debug-mode and dark-mode switches below it.
class LicensesScreen extends StatelessWidget {
  /// Creates the screen.
  const LicensesScreen({super.key});

  /// Label of the debug-mode switch.
  static const String debugModeLabel = 'Debug mode';

  /// Label of the dark-mode switch.
  static const String darkModeLabel = 'Dark mode';

  @override
  Widget build(BuildContext context) {
    final debug = DebugMode.switchOf(context);
    final settings = SettingsScope.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: Column(
        children: [
          const Expanded(
            child: DebugTag(
              name: 'LicensesScreen.licenses',
              child: LicensePage(applicationName: 'Lügat'),
            ),
          ),
          SafeArea(
            top: false,
            child: Column(
              children: [
                DebugTag(
                  name: 'LicensesScreen.debugSwitch',
                  child: SwitchListTile(
                    title: const Text(debugModeLabel),
                    value: DebugMode.of(context),
                    onChanged: debug == null ? null : (v) => debug.value = v,
                  ),
                ),
                DebugTag(
                  name: 'LicensesScreen.darkModeSwitch',
                  child: SwitchListTile(
                    title: const Text(darkModeLabel),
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
