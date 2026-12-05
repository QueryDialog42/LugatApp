import 'package:flutter/material.dart';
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
}
