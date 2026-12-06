import 'package:flutter_test/flutter_test.dart';
import 'package:lugatapp/ui/lazy_fonts.dart';
import 'package:lugatapp/ui/theme/tokens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads each sample font once', () async {
    final first = LazyFonts.ensure(LugatFonts.naskhSample);
    expect(identical(LazyFonts.ensure(LugatFonts.naskhSample), first), isTrue);
    await first;
  });

  test('ignores fonts that are not lazy', () async {
    await LazyFonts.ensure(null);
    await LazyFonts.ensure(LugatFonts.ottoman);
  });

  test('every lazy font is a bundled asset', () async {
    await LazyFonts.ensureAll();
  });
}
