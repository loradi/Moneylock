import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneylock/data/db.dart';
import 'package:moneylock/features/chat/chat_screen.dart';
import 'package:moneylock/llm/llm_provider.dart';
import 'package:moneylock/llm/mentor_agent.dart';
import 'package:moneylock/providers.dart';

import 'helpers/test_database.dart';

class _ThrowingLlm implements LlmProvider {
  @override
  Future<String> complete(
    String system,
    String user, {
    double temperature = 0.2,
  }) => throw StateError('model unavailable in audit');
}

Future<({AppDatabase db, WidgetTester tester})> _pumpEmptyChat(
  WidgetTester tester,
) async {
  final db = createTestDatabase();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        messagesStreamProvider.overrideWith((ref) => Stream.value(const [])),
        modelReadyProvider.overrideWith((ref) async => true),
      ],
      child: const MaterialApp(home: ChatScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return (db: db, tester: tester);
}

void main() {
  testWidgets('AUDIT: guided menu surface and missing-input coverage', (
    tester,
  ) async {
    final (:db, tester: _) = await _pumpEmptyChat(tester);
    expect(find.text('Money'), findsOneWidget);
    expect(find.text('Budget'), findsOneWidget);
    expect(find.text('Transactions'), findsOneWidget);
    expect(find.text('Categories'), findsOneWidget);
    expect(find.text('Goals'), findsOneWidget);
    expect(find.text('Subscriptions'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);

    await disposeTestDatabase(tester, db);
  });

  test(
    'AUDIT: backend requires all subscription fields before confirmation',
    () async {
      final db = createTestDatabase();
      final agent = MentorAgent(_ThrowingLlm(), db);
      final incomplete = await agent.classify(
        'Add a subscription. Name and amount:',
      );
      expect(incomplete.intent, 'chat');
      expect(incomplete.degraded, isFalse);

      final complete = await agent.chat(
        'guided subscription',
        preclassified: ChatIntent(
          intent: 'add_subscription',
          merchant: 'Netflix',
          amount: 15.99,
          dayOfMonth: 20,
        ),
      );
      expect(complete.kind, 'add_subscription_confirm');
      expect(complete.dataJson, contains('Netflix'));
      await db.close();
    },
  );

  testWidgets(
    'AUDIT: guided forms collect required fields without auto-sending',
    (tester) async {
      final (:db, tester: _) = await _pumpEmptyChat(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, -420));
    await tester.pumpAndSettle();
      await tester.tap(find.text('Subscriptions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add a subscription'));
      await tester.pumpAndSettle();
      expect(find.text('Add subscription'), findsOneWidget);
      expect(find.text('Name'), findsOneWidget);
      expect(find.text('Amount'), findsOneWidget);
      expect(find.text('Recurrence date'), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(3));
      expect(find.byType(SingleChildScrollView), findsAtLeastNWidgets(1));
      expect(find.text('Done — recorded'), findsNothing);
      await disposeTestDatabase(tester, db);
    },
  );

  test(
    'AUDIT: month query can be scoped to a selected YYYY-MM period',
    () async {
      final db = createTestDatabase();
      final agent = MentorAgent(_ThrowingLlm(), db);
      final result = await agent.chat(
        'guided month query',
        preclassified: ChatIntent(
          intent: 'query_transactions',
          period: '2025-03',
        ),
      );
      expect(result.content, contains("couldn't find"));
      await db.close();
    },
  );
}
