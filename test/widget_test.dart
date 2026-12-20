import 'package:boame/core/theme.dart';
import 'package:boame/screens/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('citizen sign-in screen renders', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: BoameTheme.build(), home: const LoginScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.text('BoaMe'), findsOneWidget);
    expect(find.text('Log In'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
  });
}
