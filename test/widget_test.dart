// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:voice_call/main.dart';

void main() {
  testWidgets('Voice Call App smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const ProviderScope(child: VoiceCallApp()));

    // Verify that the main screen loads
    expect(find.text('Voice Call Demo'), findsOneWidget);
    expect(find.text('Voice Calling SDK'), findsOneWidget);
    expect(find.text('Agora'), findsOneWidget);
    expect(find.text('100ms'), findsOneWidget);
  });
}
