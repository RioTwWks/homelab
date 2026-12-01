// Basic Flutter widget test for HomelabApp.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:homelab_app/main.dart';

void main() {
  testWidgets('HomelabApp builds', (WidgetTester tester) async {
    await tester.pumpWidget(const HomelabApp());
    await tester.pump();

    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
