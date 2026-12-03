import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tripchit/theme/app_palette.dart';

void main() {
  test('AppTheme provides Emerald/Slate light and dark AppPalette extensions', () {
    final lightTheme = AppTheme.build(AppPalette.light);
    final darkTheme = AppTheme.build(AppPalette.dark);

    final lightExt = lightTheme.extension<AppPalette>();
    final darkExt = darkTheme.extension<AppPalette>();

    expect(lightExt, isNotNull);
    expect(darkExt, isNotNull);
    expect(lightExt!.brightness, Brightness.light);
    expect(darkExt!.brightness, Brightness.dark);
    expect(lightExt.emerald, const Color(0xFF059669));
    expect(darkExt.emerald, const Color(0xFF34D399));
  });
}
