import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lugatapp/ui/components/app_toast.dart';
import 'package:lugatapp/ui/components/entry_header.dart';
import 'package:lugatapp/ui/theme/app_theme.dart';
import 'package:lugatapp/ui/theme/tokens.dart';

Widget _app(Widget child) => MaterialApp(
  theme: lugatTheme(Brightness.dark),
  home: Scaffold(body: child),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          calls.add(call);
          return null;
        });
  });

  tearDown(() {
    AppToast.dismiss();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('long-pressing the Ottoman spelling copies it and shows a toast', (
    t,
  ) async {
    await t.pumpWidget(
      _app(
        const EntryHeader(
          data: EntryHeaderData(
            latin: 'kalem',
            ottoman: 'قلم',
            meta: '— • İsim',
            lines: [],
          ),
        ),
      ),
    );

    await t.longPress(find.text('قلم'));
    await t.pump();

    final copy = calls.singleWhere((c) => c.method == 'Clipboard.setData');
    expect((copy.arguments as Map<Object?, Object?>)['text'], 'قلم');

    final message = find.text(EntryHeader.copiedMessage);
    expect(message, findsOneWidget);
    final material = t.widget<Material>(
      find
          .descendant(of: find.byType(AppToast), matching: find.byType(Material))
          .first,
    );
    expect(material.color, LugatColors.dark.accent);

    await t.pump(AppToast.visibleFor);
    await t.pumpAndSettle();
    expect(message, findsNothing);
  });

  testWidgets('tapping the toast dismisses it before the timeout', (t) async {
    await t.pumpWidget(_app(const SizedBox()));
    AppToast.show(t.element(find.byType(SizedBox)), 'Kopyalandı');
    await t.pumpAndSettle();
    expect(find.text('Kopyalandı'), findsOneWidget);

    await t.tap(find.text('Kopyalandı'));
    await t.pumpAndSettle();
    expect(find.text('Kopyalandı'), findsNothing);
  });

  testWidgets('tapping a toast with onTap calls it once and dismisses', (
    t,
  ) async {
    var taps = 0;
    await t.pumpWidget(_app(const SizedBox()));
    AppToast.show(
      t.element(find.byType(SizedBox)),
      'Yeni sürüm',
      onTap: () => taps++,
    );
    await t.pumpAndSettle();

    await t.tap(find.text('Yeni sürüm'));
    await t.pump();
    await t.tap(find.text('Yeni sürüm'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(taps, 1);
    expect(find.text('Yeni sürüm'), findsNothing);
  });

  testWidgets('a toast stays for its own visibleFor', (t) async {
    await t.pumpWidget(_app(const SizedBox()));
    AppToast.show(
      t.element(find.byType(SizedBox)),
      'Uzun',
      visibleFor: const Duration(seconds: 8),
    );
    await t.pumpAndSettle();

    await t.pump(AppToast.visibleFor);
    await t.pumpAndSettle();
    expect(find.text('Uzun'), findsOneWidget);

    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    expect(find.text('Uzun'), findsNothing);
  });

  testWidgets('a toast sits above the open keyboard', (t) async {
    t.view.viewInsets = const FakeViewPadding(bottom: 600);
    addTearDown(t.view.resetViewInsets);
    await t.pumpWidget(_app(const SizedBox()));
    AppToast.show(t.element(find.byType(SizedBox)), 'Kopyalandı');
    await t.pumpAndSettle();

    final keyboardTop =
        (t.view.physicalSize.height - 600) / t.view.devicePixelRatio;
    expect(t.getBottomLeft(find.text('Kopyalandı')).dy, lessThan(keyboardTop));
  });
}
