import 'dart:io';
import 'package:google_fonts/google_fonts.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:vessel_assist/features/assistant/assistant_screen.dart';

void main() {
  late Box box;
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    final directory = await Directory.systemTemp.createTemp(
      'assistant-history-',
    );
    Hive.init(directory.path);
    box = await Hive.openBox('settings');
  });
  tearDownAll(() { box.close(); });
  testWidgets('Saved chat reopens after screen recreation and can be deleted', (
    tester,
  ) async {
    await tester.runAsync(
      () => box.put('assistant_chats', [
        {
          'id': 'saved',
          'title': 'Arrival email',
          'updated': '2026-11-27T12:30:00',
          'pendingId': null,
          'messages': [
            {'role': 'user', 'content': 'Draft arrival email'},
            {'role': 'assistant', 'content': 'Dear Agent'},
          ],
        },
      ]),
    );
    await tester.pumpWidget(const MaterialApp(home: AssistantScreen()));
    expect(find.text('Help with'), findsNothing);
    await tester.tap(find.byTooltip('Recent chats'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Arrival email'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Dear Agent'), findsOneWidget);
    await tester.tap(find.byTooltip('New chat'));
    await tester.pump();
    expect(find.text('Dear Agent'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(const MaterialApp(home: AssistantScreen()));
    await tester.tap(find.byTooltip('Recent chats'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Arrival email'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete chat'));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    expect(find.text('No saved chats yet.'), findsOneWidget);
    expect((box.get('assistant_chats') as List), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });
}
