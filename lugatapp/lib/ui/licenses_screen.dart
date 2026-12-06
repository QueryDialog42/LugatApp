import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'debug_mode.dart';
import 'settings_scope.dart';
import 'theme/tokens.dart';

/// Opens [url] outside the app; returns whether it could.
typedef UrlOpener = Future<bool> Function(Uri url);

/// The about page: the application name, version, "Powered by Flutter" and
/// a link to the website with every license, then the debug-mode and
/// dark-mode switches.
class LicensesScreen extends StatefulWidget {
  /// Creates the screen. [openUrl] defaults to the phone's browser.
  const LicensesScreen({super.key, this.openUrl = openInBrowser});

  /// Opens the website link.
  final UrlOpener openUrl;

  /// Opens [url] in an external browser app.
  static Future<bool> openInBrowser(Uri url) =>
      launchUrl(url, mode: LaunchMode.externalApplication);

  /// The website with the licenses and the privacy policy.
  static final Uri siteUrl = Uri.parse('https://lugathome.pages.dev');

  /// The link text of [siteUrl].
  static const String siteLabel = 'lugathome.pages.dev';

  /// The line Flutter's license page showed under the version.
  static const String poweredByFlutter = 'Powered by Flutter';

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

const double _textVerticalSeparation = 18;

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
      appBar: AppBar(),
      body: Column(
        children: [
          Expanded(
            child: DebugTag(
              name: 'LicensesScreen.about',
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: LugatSpacing.gutterMd,
                  vertical: LugatSpacing.gutterLg,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: FutureBuilder<PackageInfo>(
                    future: _packageInfo,
                    builder: (context, snapshot) => Column(
                      children: [
                        Text(
                          LicensesScreen.applicationName,
                          style: nameStyle,
                          textAlign: TextAlign.center,
                        ),
                        if (snapshot.hasData)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: _textVerticalSeparation,
                            ),
                            child: Text(
                              LicensesScreen.versionLabel(snapshot.requireData),
                              style: theme.textTheme.bodyMedium,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        const SizedBox(height: _textVerticalSeparation),
                        Text(
                          LicensesScreen.poweredByFlutter,
                          style: theme.textTheme.bodyMedium,
                          textAlign: TextAlign.center,
                        ),
                        DebugTag(
                          name: 'LicensesScreen.siteLink',
                          child: Semantics(
                            link: true,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(
                                LugatRadii.sm,
                              ),
                              onTap: () =>
                                  widget.openUrl(LicensesScreen.siteUrl),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: LugatSpacing.gutterSm,
                                  vertical: LugatSpacing.gutterSm,
                                ),
                                child: Text(
                                  LicensesScreen.siteLabel,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: LugatColors.of(context).primary,
                                    decoration: TextDecoration.underline,
                                    decorationColor: LugatColors.of(context)
                                        .primary,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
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
