// Earlier days by Sacco administrators: who has recorded today on Home, an
// intake for an earlier day (the day, whose milk, why), the records entered
// late, and moving records to the collector who made them. Each screen on
// the smallest phone at the largest text and on a normal phone; nothing
// scrolls sideways; saves send what the API expects. Fixtures were captured
// from the local API after the earlier-days scenario (backend
// docs/late-entries.md).
//
//   flutter test test/layout/earlier_days_test.dart

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

const _sizes = [(Size(320, 640), 2.0), (Size(412, 915), 1.0)];

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await _settle(tester);
  await tester.ensureVisible(finder);
  await _settle(tester);
  await tester.tap(finder);
  await _settle(tester);
}

Future<void> _type(WidgetTester tester, Finder field, String text) async {
  await tester.ensureVisible(field);
  await _settle(tester);
  await tester.enterText(field, text);
  await _settle(tester);
}

/// The intake form's save button (the screen's title says the same).
final _save = find.descendant(
  of: find.byType(Form),
  matching: find.text('Record Milk Intake'),
);

void _screen(WidgetTester tester, Size size, double scale) {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// The admin as shipped: the fixture's permissions plus the two new ones.
List<String> _admin({bool late = true, bool move = true}) => [
  ...userFor('admin').permissions,
  if (late) 'milk.records.late',
  if (move) 'milk.records.move',
];

/// The first farmer of the members fixture, as the details endpoint gives it.
Map<String, dynamic> _farmer() {
  final list =
      (jsonDecode(
            File(
              'test/layout/fixtures/admin/sacco_members.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>)['body']['data'];
  final rows = list is List
      ? list
      : ((list as Map)['members'] ?? list['items'] ?? list['data']) as List;
  return rows.first as Map<String, dynamic>;
}

void main() {
  setUpAll(loadFonts);

  for (final (size, scale) in _sizes) {
    final name = '${size.width.toInt()}dp @${scale}x';

    testWidgets('Home says who has recorded today $name', (tester) async {
      _screen(tester, size, scale);
      final app = await AppUnderTest.open(
        tester,
        'admin',
        '/dashboard',
        permissions: _admin(),
      );
      try {
        await _settle(tester);
        expect(find.text('Recording today'), findsOneWidget);
        expect(find.text('3 of 4'), findsOneWidget);
        expect(find.text('Alice Wanjiru'), findsOneWidget);
        expect(
          find.text('Nothing yet · last recorded 13 Dec'),
          findsOneWidget,
          reason: 'who has not recorded, and since when',
        );
        expect(app.errors, isEmpty, reason: app.errors.join('\n'));

        await _tap(tester, find.widgetWithText(TextButton, 'Entered late'));
        expect(find.text('For each collector'), findsOneWidget);
        expect(app.errors, isEmpty, reason: app.errors.join('\n'));
      } finally {
        await app.close();
      }
    });

    testWidgets('the board sees it too $name', (tester) async {
      _screen(tester, size, scale);
      final app = await AppUnderTest.open(tester, 'board', '/dashboard');
      try {
        await _settle(tester);
        expect(find.text('Recording today'), findsOneWidget);
        expect(app.errors, isEmpty, reason: app.errors.join('\n'));
      } finally {
        await app.close();
      }
    });

    testWidgets('an intake for an earlier day $name', (tester) async {
      _screen(tester, size, scale);
      final farmer = _farmer();
      final app = await AppUnderTest.open(
        tester,
        'admin',
        '/collections/record?memberId=${farmer['id']}',
        permissions: _admin(),
        replaced: {
          'sacco_members_${farmer['id']}': {
            'success': true,
            'data': {'member': farmer},
          },
        },
      );
      try {
        await _settle(tester);
        expect(find.text('Earlier day'), findsOneWidget);
        expect(app.errors, isEmpty, reason: app.errors.join('\n'));

        // Yesterday, from the calendar.
        final now = DateTime.now();
        final yesterday = DateTime(now.year, now.month, now.day - 1);
        await _tap(tester, find.text('Earlier day'));
        if (yesterday.month != now.month) {
          await _tap(tester, find.byTooltip('Previous month'));
        }
        await _tap(tester, find.text('${yesterday.day}').last);
        await _tap(tester, find.text('OK'));
        expect(find.text('Whose milk is it? (the collector)'), findsOneWidget);
        expect(find.text('Why is it entered late?'), findsOneWidget);
        expect(app.errors, isEmpty, reason: app.errors.join('\n'));

        // Without the collector and the reason it is not sent.
        await _type(
          tester,
          find.widgetWithText(TextFormField, 'e.g. 15.5'),
          '12',
        );
        await _tap(tester, _save);
        expect(
          find.text('Choose the collector the milk belongs to'),
          findsOneWidget,
        );
        expect(app.server.sentBodies['POST sacco_milk-collections'], isNull);

        await _tap(tester, find.text('Whose milk is it? (the collector)'));
        await _tap(tester, find.text('Alice Wanjiru').last);
        await _type(
          tester,
          find.widgetWithText(TextField, 'Why is it entered late?'),
          'From the paper book',
        );
        await _tap(tester, _save);
        final sent =
            app.server.sentBodies['POST sacco_milk-collections']
                as Map<String, dynamic>?;
        final day =
            '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';
        expect(sent?['collection_date'], day);
        expect(sent?['collector_id'], 3);
        expect(sent?['late_reason'], 'From the paper book');
        expect(sent?['quantity_litres'], 12);
        expect(app.errors, isEmpty, reason: app.errors.join('\n'));
      } finally {
        await app.close();
      }
    });

    for (final route in ['/field-sales/record', '/spoilage/record']) {
      testWidgets('$route for an earlier day $name', (tester) async {
        _screen(tester, size, scale);
        final app = await AppUnderTest.open(
          tester,
          'admin',
          route,
          permissions: _admin(),
        );
        try {
          await _settle(tester);
          final now = DateTime.now();
          final yesterday = DateTime(now.year, now.month, now.day - 1);
          await _tap(tester, find.text('Earlier day'));
          if (yesterday.month != now.month) {
            await _tap(tester, find.byTooltip('Previous month'));
          }
          await _tap(tester, find.text('${yesterday.day}').last);
          await _tap(tester, find.text('OK'));
          expect(
            find.text('Whose milk is it? (the collector)'),
            findsOneWidget,
          );
          expect(app.errors, isEmpty, reason: app.errors.join('\n'));
        } finally {
          await app.close();
        }
      });
    }

    testWidgets('without the permission there is no earlier day $name', (
      tester,
    ) async {
      _screen(tester, size, scale);
      final app = await AppUnderTest.open(
        tester,
        'admin',
        '/collections/record',
        permissions: _admin(late: false),
      );
      try {
        await _settle(tester);
        expect(find.text('Earlier day'), findsNothing);
        expect(app.errors, isEmpty, reason: app.errors.join('\n'));
      } finally {
        await app.close();
      }
    });

    testWidgets('records entered late $name', (tester) async {
      _screen(tester, size, scale);
      final app = await AppUnderTest.open(
        tester,
        'admin',
        '/corrections/late',
        permissions: _admin(),
      );
      try {
        await _settle(tester);
        expect(find.text('For each collector'), findsOneWidget);
        expect(find.text('Each record'), findsOneWidget);
        expect(
          find.widgetWithText(OutlinedButton, 'Move records'),
          findsOneWidget,
        );
        expect(
          find.textContaining('entered by Admin Transfer Test Sacco'),
          findsWidgets,
        );
        expect(app.errors, isEmpty, reason: app.errors.join('\n'));

        await _tap(tester, find.byTooltip('Month before'));
        expect(app.errors, isEmpty, reason: app.errors.join('\n'));
      } finally {
        await app.close();
      }
    });

    testWidgets('the board reads them but cannot move $name', (tester) async {
      _screen(tester, size, scale);
      final app = await AppUnderTest.open(tester, 'board', '/corrections/late');
      try {
        await _settle(tester);
        expect(find.text('For each collector'), findsOneWidget);
        expect(
          find.widgetWithText(OutlinedButton, 'Move records'),
          findsNothing,
        );
        expect(app.errors, isEmpty, reason: app.errors.join('\n'));
      } finally {
        await app.close();
      }
    });

    testWidgets('moving records to who made them $name', (tester) async {
      _screen(tester, size, scale);
      final app = await AppUnderTest.open(
        tester,
        'admin',
        '/corrections/move',
        permissions: _admin(),
      );
      try {
        await _settle(tester);
        expect(
          find.text('Choose the account to see what it saved.'),
          findsOneWidget,
        );
        expect(app.errors, isEmpty, reason: app.errors.join('\n'));

        await _tap(tester, find.text('Saved on whose account?'));
        await _tap(tester, find.text('Alice Wanjiru').last);
        expect(find.byType(CheckboxListTile), findsWidgets);
        expect(find.text('Intake · 12 L · 001 Ruth Achieng'), findsOneWidget);
        expect(app.errors, isEmpty, reason: app.errors.join('\n'));

        await _tap(tester, find.byType(CheckboxListTile).at(0));
        await _tap(tester, find.byType(CheckboxListTile).at(1));
        await _tap(tester, find.text('Who really made them?'));
        await _tap(tester, find.text('Bob Kamau').last);
        await _type(
          tester,
          find.widgetWithText(TextField, 'Why?'),
          "Recorded on Alice's phone",
        );
        app.server.writes['POST sacco_collector-records_move'] = {
          'success': true,
          'data': {'moved': 2},
        };
        await _tap(tester, find.text('Move 2'));
        expect(find.text('Move 2 to Bob Kamau?'), findsOneWidget);
        expect(app.errors, isEmpty, reason: app.errors.join('\n'));
        await _tap(tester, find.widgetWithText(FilledButton, 'Move'));
        final sent =
            app.server.sentBodies['POST sacco_collector-records_move']
                as Map<String, dynamic>?;
        expect(sent?['from_collector_id'], 3);
        expect(sent?['to_collector_id'], 4);
        expect(sent?['reason'], "Recorded on Alice's phone");
        expect((sent?['records'] as List?)?.length, 2);
        expect(app.errors, isEmpty, reason: app.errors.join('\n'));
      } finally {
        await app.close();
      }
    });
  }
}
