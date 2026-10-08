import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app/main.dart';

void main() {
  testWidgets('SpinBite home screen renders title and theme', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: SpinBiteApp()),
    );

    expect(find.text('SpinBite'), findsOneWidget);
    expect(find.text('What are we eating today?'), findsOneWidget);
    expect(find.byIcon(Icons.restaurant), findsOneWidget);
    expect(find.byIcon(Icons.settings), findsOneWidget);
    expect(find.byIcon(Icons.history), findsOneWidget);
  });
}
