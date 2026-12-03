import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tripchit/main.dart';

void main() {
  testWidgets('TripChitApp renders login screen when unauthenticated',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: TripChitApp()));
    await tester.pumpAndSettle();

    expect(find.text('TripChit'), findsOneWidget);
    expect(find.text('Send OTP'), findsOneWidget);
  });
}
