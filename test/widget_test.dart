import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:meshchat/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MyApp(uniqueId: 'TEST12345'));

    // Verify that our app starts
    expect(find.text('MeshChat Home'), findsOneWidget);
  });
}
