import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boame/widgets/location_off_sheet.dart';

void main() {
  testWidgets('location sheet renders without layout errors', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: LocationOffSheet(seconds: 8))),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Location is off'), findsOneWidget);
    expect(find.text('Turn on location'), findsOneWidget);
    expect(find.text('Send alert now without location'), findsOneWidget);
    expect(find.textContaining('8 s'), findsOneWidget);
  });
}
