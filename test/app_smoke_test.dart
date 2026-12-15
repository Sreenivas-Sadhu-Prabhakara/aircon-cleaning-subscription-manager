/// The app, driven for real: it opens, it shows the obligation, and the one
/// screen that handles somebody else's phone number refuses to save without
/// the referrer confirming permission.
library;

import 'package:aircon_subs/data/key_value_store.dart';
import 'package:aircon_subs/data/register_store.dart';
import 'package:aircon_subs/main.dart';
import 'package:aircon_subs/ui/action_sheets.dart';
import 'package:aircon_subs/ui/app_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  RegisterStore storeWith(Book book) => RegisterStore(
    MemoryStore(<String, String>{
      'aircon_register_v1': book.chain.toJsonString(),
    }),
  );

  /// Pumps the app on a tall screen, so that everything in a scrolling list is
  /// built and a `find` that misses means the text is genuinely absent.
  Future<void> pumpApp(WidgetTester tester, RegisterStore store) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(AirconSubsApp(store: store));
    await tester.pumpAndSettle();
  }

  testWidgets('an empty register says so without saying all clear', (
    tester,
  ) async {
    await pumpApp(tester, RegisterStore(MemoryStore()));

    expect(find.text('Due now'), findsOneWidget);
    expect(find.textContaining('No units are in the register yet'), findsOne);
    expect(find.textContaining('Nothing is being saved'), findsOne);
  });

  testWidgets('the dashboard shows what is owed, not what was collected', (
    tester,
  ) async {
    final book = Book()
      ..household()
      ..unit()
      ..block()
      ..pay()
      ..deliver(on: '2026-02-01');
    await pumpApp(tester, storeWith(book));

    expect(find.text('Cleanings paid for'), findsOneWidget);
    expect(find.text('Cleanings delivered'), findsOneWidget);
    expect(find.text('Cleanings still owed'), findsOneWidget);
    expect(find.text('Delivered work (earned)'), findsOneWidget);
    expect(find.text('Held for cleanings not yet delivered'), findsOneWidget);
    expect(find.textContaining('An obligation, not income'), findsOne);
  });

  testWidgets('a unit with no cleaning is shown as such, not as not due', (
    tester,
  ) async {
    final book = Book()
      ..household()
      ..unit()
      ..block()
      ..pay();
    await pumpApp(tester, storeWith(book));

    expect(find.text('No service history'), findsWidgets);
    expect(
      find.textContaining('Never cleaned by this firm - no due date yet'),
      findsOne,
    );
  });

  testWidgets('a broken register opens read-only and says why', (tester) async {
    await pumpApp(
      tester,
      RegisterStore(
        MemoryStore(<String, String>{
          'aircon_register_v1': '{"events": [{"seq": "one"}]}',
        }),
      ),
    );

    expect(find.textContaining('could not be read'), findsOne);
    expect(find.textContaining('This is not an empty register'), findsOne);
  });

  testWidgets('a referral cannot be saved until permission is confirmed', (
    tester,
  ) async {
    final book = Book()..household();
    await pumpApp(tester, storeWith(book));

    await tester.tap(find.text('Referrals'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();

    final save = find.widgetWithText(FilledButton, 'Save referred contact');
    expect(save, findsOneWidget);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
  });

  testWidgets('the sell-block button comes alive as the price is typed', (
    tester,
  ) async {
    // The button depends on text in a controller, which does not rebuild the
    // form by itself. Caught in a browser: a valid price left the button dead.
    final store = storeWith(
      Book()
        ..household()
        ..unit(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: RegisterScope(
          notifier: store,
          child: const Scaffold(
            body: SingleChildScrollView(
              child: SellBlockForm(householdId: 'H1'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final submit = find.widgetWithText(FilledButton, 'Sell block');
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilledButton>(submit).onPressed,
      isNull,
      reason: 'no price yet',
    );

    await tester.enterText(find.byType(TextField).at(1), '2400');
    await tester.pump();
    expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
  });

  testWidgets('the chain check reports an intact register', (tester) async {
    final book = Book()
      ..household()
      ..unit();
    await pumpApp(tester, storeWith(book));

    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check the chain'));
    await tester.pumpAndSettle();

    expect(find.text('The chain is intact'), findsOneWidget);
    expect(find.textContaining('2 entries re-hashed'), findsOne);
  });
}
