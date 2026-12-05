import 'package:flutter/widgets.dart';

import '../data/settings.dart';

/// Shares the app settings with the widgets below it.
class SettingsScope extends InheritedNotifier<AppSettings> {
  /// Provides [notifier] to [child].
  const SettingsScope({
    super.key,
    required AppSettings super.notifier,
    required super.child,
  });

  /// The settings, or null when no scope is above [context]; rebuilds
  /// [context] when they change.
  static AppSettings? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsScope>()?.notifier;
}
