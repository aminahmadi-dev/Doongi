import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:doongi/application/state.dart';
import 'package:doongi/data/database.dart';
import 'package:doongi/data/repository.dart';
import 'package:doongi/domain/ledger.dart';
import 'package:doongi/localization/strings.dart';
import 'package:doongi/main_android_local.dart' as offline;
import 'package:doongi/platform/android_database.dart';
import 'package:doongi/platform/android_local.dart';
import 'package:doongi/presentation/app.dart';

const fa = Strings(Locale('fa'));

Future<void> openApp(WidgetTester tester, ProviderContainer container) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const DoongiApp()),
  );
  await tester.runAsync(() => container.read(ledgerProvider.future));
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

ProviderContainer makeContainer(LedgerRepository repository) {
  final container = ProviderContainer(
    overrides: [repositoryProvider.overrideWithValue(repository)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  testWidgets('fresh installs use Persian RTL on an English device', (
    tester,
  ) async {
    tester.binding.platformDispatcher.localeTestValue = const Locale('en');
    addTearDown(tester.binding.platformDispatcher.clearLocaleTestValue);
    final database = DoongiDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = LedgerRepository(database);
    final container = makeContainer(repository);
    await openApp(tester, container);

    final title = find.text(fa('app'));
    expect(title, findsOneWidget);
    expect(Directionality.of(tester.element(title)), TextDirection.rtl);
    expect(find.text(fa('overview')), findsOneWidget);

    await tester.runAsync(() async {
      await repository.savePreferences('en', 'system', settlement: false);
      container.invalidate(ledgerProvider);
      await container.read(ledgerProvider.future);
    });
    await tester.pumpAndSettle();
    final englishTitle = find.text('Doongi');
    expect(englishTitle, findsOneWidget);
    expect(Directionality.of(tester.element(englishTitle)), TextDirection.ltr);
  });

  testWidgets('confirm permanent group deletion and refresh the reports', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final database = DoongiDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = LedgerRepository(database);
    final removed = await repository.saveGroup(null, 'گروه آزمایشی', '', 0);
    final retained = await repository.saveGroup(null, 'گروه ماندنی', '', 0);
    for (final expense in [
      (removed, 'هزینهٔ حذف‌شدنی', 124000),
      (retained, 'هزینهٔ ماندنی', 31000),
    ]) {
      final payer = (await repository.members(expense.$1)).single['id'] as int;
      await repository.saveExpense(
        group: expense.$1,
        title: expense.$2,
        amount: expense.$3,
        payer: payer,
        method: SplitMethod.equal,
        inputs: {payer: 1},
        date: 0,
      );
    }
    Finder nav(IconData icon) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.byIcon(icon),
    );
    await openApp(tester, makeContainer(repository));
    await tap(tester, nav(Icons.bar_chart));
    expect(find.text(fa.money(155000)), findsOneWidget);
    await tap(tester, nav(Icons.groups_outlined));
    await tap(tester, find.text('گروه آزمایشی'));

    final approval = find.widgetWithText(
      FilledButton,
      fa('confirmGroupDeletion'),
    );
    final acknowledge = find.widgetWithText(
      CheckboxListTile,
      fa('acknowledgeGroupDeletion'),
    );
    await tap(tester, find.byTooltip(fa('deleteGroup')));
    expect(find.text(fa('deleteGroupWarning')), findsOneWidget);
    expect(tester.widget<FilledButton>(approval).onPressed, isNull);
    await tap(tester, find.widgetWithText(TextButton, fa('cancel')));
    expect(find.text('هزینهٔ حذف‌شدنی'), findsOneWidget);

    await tap(tester, find.byTooltip(fa('deleteGroup')));
    await tap(tester, acknowledge);
    await tap(tester, approval);
    expect(find.text('گروه آزمایشی'), findsNothing);
    expect(find.text('گروه ماندنی'), findsOneWidget);
    await tap(tester, nav(Icons.bar_chart));
    expect(find.text(fa.money(155000)), findsNothing);
    expect(find.text(fa.money(31000)), findsNWidgets(2));
    await tap(tester, nav(Icons.receipt_long_outlined));
    expect(find.text('هزینهٔ حذف‌شدنی'), findsNothing);
    expect(find.text('هزینهٔ ماندنی'), findsOneWidget);
  });

  testWidgets('black and white settings survive reopening the app', (
    tester,
  ) async {
    final database = DoongiDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = LedgerRepository(database);
    await openApp(tester, makeContainer(repository));

    final settings = find.byIcon(Icons.settings_outlined);
    Finder theme(String value) => find.byWidgetPredicate(
      (widget) =>
          widget is DropdownButtonFormField<String> &&
          widget.initialValue == value,
    );
    ThemeData currentTheme() =>
        Theme.of(tester.element(find.byType(NavigationBar)));

    await tap(tester, settings);
    await tap(tester, theme('system'));
    await tap(tester, find.text(fa('dark')).last);
    expect(currentTheme().brightness, Brightness.dark);
    expect(currentTheme().scaffoldBackgroundColor, Colors.black);

    await tester.pumpWidget(const SizedBox.shrink());
    await openApp(tester, makeContainer(repository));
    expect(currentTheme().scaffoldBackgroundColor, Colors.black);
    await tap(tester, settings);
    await tap(tester, theme('dark'));
    await tap(tester, find.text(fa('light')).last);
    expect(currentTheme().brightness, Brightness.light);
    expect(currentTheme().scaffoldBackgroundColor, Colors.white);

    await tester.pumpWidget(const SizedBox.shrink());
    await openApp(tester, makeContainer(repository));
    expect(currentTheme().scaffoldBackgroundColor, Colors.white);
  });

  testWidgets('create a group, member, expense, and settlement in Persian', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(440, 940));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final database = DoongiDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = LedgerRepository(database);
    await openApp(tester, makeContainer(repository));

    await tap(
      tester,
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.byIcon(Icons.groups_outlined),
      ),
    );
    await tap(tester, find.text(fa('newGroup')));
    await tester.enterText(find.byType(TextField).first, 'سفر دوستانه');
    await tap(tester, find.text(fa('save')));
    await tap(tester, find.text('سفر دوستانه'));
    await tap(tester, find.widgetWithText(Tab, fa('members')));
    await tap(tester, find.text(fa('addMember')));
    await tester.enterText(find.byType(TextField).first, 'مریم');
    await tap(tester, find.text(fa('save')));
    expect(find.text('مریم'), findsOneWidget);

    await tap(tester, find.widgetWithText(Tab, fa('expenses')));
    await tap(tester, find.text(fa('newExpense')));
    await tester.enterText(find.byType(TextField).at(0), 'شام');
    await tester.enterText(find.byType(TextField).at(1), '۱۲۰۰۰۰');
    expect(
      tester.widget<TextField>(find.byType(TextField).at(1)).controller!.text,
      '۱۲۰٬۰۰۰',
    );
    await tap(tester, find.byIcon(Icons.calendar_month_outlined));
    final picker = find.byType(DatePickerDialog);
    expect(find.byType(CalendarDatePicker), findsOneWidget);
    final ok = MaterialLocalizations.of(tester.element(picker)).okButtonLabel;
    await tap(tester, find.byIcon(Icons.edit_outlined));
    final dateInput = find.descendant(
      of: picker,
      matching: find.byType(TextField),
    );
    final confirm = find.descendant(of: picker, matching: find.text(ok));
    await tester.enterText(dateInput, '۱۴۰۴/۱۲/۳۰');
    await tap(tester, confirm);
    expect(picker, findsOneWidget);
    await tester.enterText(dateInput, '۱۴۰۳/۱۲/۳۰');
    await tap(tester, confirm);
    expect(picker, findsNothing);
    expect(find.text('۳۰ اسفند ۱۴۰۳'), findsOneWidget);
    await tap(tester, find.text(fa('save')));
    await tap(tester, find.text('شام'));
    expect(find.text(fa('expenseDetails')), findsOneWidget);
    expect(find.text(fa.money(60000)), findsNWidgets(2));
    expect(find.text('۳۰ اسفند ۱۴۰۳'), findsOneWidget);
    final expenses = await tester.runAsync(() async {
      final id = (await repository.groups()).single['id'] as int;
      return repository.expenses(id);
    });
    expect(
      expenses!.single['created'],
      DateTime(2025, 3, 20).millisecondsSinceEpoch,
    );
    await tap(
      tester,
      find.descendant(
        of: find.widgetWithText(AppBar, fa('expenseDetails')),
        matching: find.byType(BackButton),
      ),
    );
    await tester.pumpAndSettle();

    await tap(tester, find.widgetWithText(Tab, fa('balances')));
    await tap(tester, find.text(fa('settleAction')));
    await tap(
      tester,
      find.widgetWithText(FilledButton, fa('recordSettlement')),
    );
    expect(find.text(fa('emptySettlements')), findsOneWidget);
    await tap(tester, find.widgetWithText(Tab, fa('history')));
    expect(find.textContaining('مریم'), findsOneWidget);

    await tap(tester, find.widgetWithText(Tab, fa('members')));
    await tap(tester, find.text(fa('removeMembers')));
    for (final name in ['مریم', fa('you')]) {
      await tap(tester, find.widgetWithText(CheckboxListTile, name));
    }
    await tap(tester, find.text(fa('confirmRemoveMembers')));
    expect(find.text('مریم'), findsNothing);
    expect(find.text(fa('noActiveMembers')), findsOneWidget);
    await tap(tester, find.widgetWithText(Tab, fa('balances')));
    expect(find.textContaining(fa('removedMember')), findsNWidgets(2));
    await tap(tester, find.widgetWithText(Tab, fa('history')));
    expect(find.textContaining('مریم (کاربر حذف شده)'), findsOneWidget);

    await tap(
      tester,
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.byIcon(Icons.receipt_long_outlined),
      ),
    );
    expect(find.text('شام'), findsOneWidget);
    await tap(
      tester,
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.byIcon(Icons.bar_chart),
      ),
    );
    expect(find.text(fa('reports')), findsWidgets);
    await tap(tester, find.byTooltip(fa('profile')).first);
    await tester.enterText(find.byType(TextField).first, 'علی');
    await tap(tester, find.text(fa('save')));

    final state = await tester.runAsync(() async {
      final id = (await repository.groups()).single['id'] as int;
      return (
        await repository.balances(id),
        await repository.settings(),
        await repository.csv(),
        await repository.backup(),
      );
    });
    expect(state!.$1.values, everyElement(0));
    expect(state.$2['name'], 'علی');
    expect(state.$3, contains('شام'));
    expect(state.$4, contains('سفر دوستانه'));

    await tap(tester, find.byIcon(Icons.settings_outlined));
    await tap(tester, find.text(fa('usageGuide')));
    expect(find.widgetWithText(AppBar, fa('usageGuide')), findsOneWidget);
    expect(find.text(fa('guideGroupBody')), findsOneWidget);
    await tap(
      tester,
      find.descendant(
        of: find.widgetWithText(AppBar, fa('usageGuide')),
        matching: find.byType(BackButton),
      ),
    );
    final exportLink = find.text(fa('exportReport'));
    if (exportLink.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        exportLink,
        150,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tap(tester, exportLink);
    expect(find.widgetWithText(AppBar, fa('exportReport')), findsOneWidget);
    await tap(tester, find.widgetWithText(CheckboxListTile, 'سفر دوستانه'));
    expect(find.text('شام'), findsOneWidget);
    expect(find.text(fa('exportCsv')), findsOneWidget);
  });

  testWidgets(
    'Android gallery photo can be selected and replaced by the group icon',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(440, 940));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final database = DoongiDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = LedgerRepository(database);
      final directory = Directory.systemTemp.createTempSync('doongi-gallery-');
      final file = File('${directory.path}/picked.png');
      const photo =
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jY0cAAAAASUVORK5CYII=';
      file.writeAsBytesSync(base64Decode(photo));
      addTearDown(() {
        file.deleteSync();
        directory.deleteSync();
      });

      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(AndroidLocal.channel, (call) async {
        expect(call.method, 'pickPhoto');
        return file.path;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(AndroidLocal.channel, null),
      );

      await openApp(tester, makeContainer(repository));
      await tap(tester, find.text(fa('newGroup')));
      await tap(tester, find.text(fa('groupPhoto')));
      final defaultIcon = find.text(fa('useGroupIcon'));
      for (
        var frame = 0;
        frame < 100 && defaultIcon.evaluate().isEmpty;
        frame++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      expect(defaultIcon, findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'گروه عکس‌دار');
      await tap(tester, find.text(fa('save')));
      expect(
        (await tester.runAsync(repository.groups))!.single['photo'],
        photo,
      );

      await tap(tester, find.text('گروه عکس‌دار'));
      await tap(tester, find.byTooltip(fa('editGroup')));
      await tap(tester, defaultIcon);
      await tap(tester, find.text(fa('save')));
      expect(
        (await tester.runAsync(repository.groups))!.single['photo'],
        isNull,
      );
    },
    skip: !useAndroidLocal,
  );

  testWidgets(
    'select a group before sharing CSV, JSON, or PDF and reuse a member',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(440, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final database = DoongiDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = LedgerRepository(database);
      final first = await repository.saveGroup(null, 'سفر یک', '', 0);
      final second = await repository.saveGroup(null, 'سفر دو', '', 0);
      await repository.saveMember(first, null, 'رها');
      final payer = (await repository.members(first)).first['id'] as int;
      await repository.saveExpense(
        group: first,
        title: 'هزینهٔ اول',
        amount: 2020,
        payer: payer,
        method: SplitMethod.equal,
        inputs: {payer: 1},
        date: DateTime(2025, 3, 21).millisecondsSinceEpoch,
      );
      final otherPayer = (await repository.members(second)).first['id'] as int;
      await repository.saveExpense(
        group: second,
        title: 'هزینهٔ دوم',
        amount: 4040,
        payer: otherPayer,
        method: SplitMethod.equal,
        inputs: {otherPayer: 1},
        date: 0,
      );
      final messenger = tester.binding.defaultBinaryMessenger;
      final shared = <Map>[];
      messenger.setMockMethodCallHandler(AndroidLocal.channel, (call) async {
        expect(call.method, 'share');
        final payload = call.arguments as Map;
        shared.add(payload);
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(AndroidLocal.channel, null),
      );
      await openApp(tester, makeContainer(repository));

      await tap(tester, find.text('سفر دو'));
      await tap(tester, find.widgetWithText(Tab, fa('members')));
      await tap(tester, find.text(fa('addMember')));
      await tap(tester, find.text(fa('savedMembers')));
      await tap(tester, find.widgetWithText(ListTile, 'رها'));
      await tap(tester, find.text(fa('save')));
      expect(find.text('رها'), findsOneWidget);
      await tap(tester, find.text(fa('addMember')));
      await tap(tester, find.text(fa('savedMembers')));
      await tap(tester, find.byTooltip(fa('deleteSavedMember')));
      expect(find.text(fa('noSavedMembers')), findsOneWidget);
      await tap(tester, find.widgetWithText(TextButton, fa('cancel')).last);
      await tap(tester, find.widgetWithText(TextButton, fa('cancel')));
      expect(find.text('رها'), findsOneWidget);

      await tap(tester, find.byIcon(Icons.settings_outlined));
      final exportLink = find.text(fa('exportReport'));
      if (exportLink.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          exportLink,
          150,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await tap(tester, exportLink);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, fa('exportCsv')),
            )
            .onPressed,
        isNull,
      );
      final pdfButton = find.widgetWithText(OutlinedButton, fa('exportPdf'));
      expect(tester.widget<OutlinedButton>(pdfButton).onPressed, isNull);
      await tap(tester, find.widgetWithText(CheckboxListTile, 'سفر یک'));
      expect(find.text('هزینهٔ اول'), findsOneWidget);
      expect(find.text('هزینهٔ دوم'), findsNothing);
      await tap(tester, find.text(fa('exportCsv')));
      await tap(tester, find.text(fa('exportJson')));
      expect(shared.map((payload) => payload['format']), ['csv', 'groupJson']);
      expect(
        utf8.decode(shared.first['content'] as List<int>),
        contains('۱۴۰۴/۰۱/۰۱'),
      );
      for (final payload in shared) {
        final content = utf8.decode(payload['content'] as List<int>);
        expect(content, contains('هزینهٔ اول'));
        expect(content, isNot(contains('هزینهٔ دوم')));
      }
      await tester.ensureVisible(pdfButton);
      await tester.pumpAndSettle();
      await tester.tap(pdfButton);
      // Let the native rasterizer finish and pump its callbacks in the test zone.
      for (var frame = 0; frame < 250 && shared.length < 3; frame++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(shared.map((payload) => payload['format']), [
        'csv',
        'groupJson',
        'pdf',
      ]);
      final pdf = latin1.decode(shared.last['content'] as List<int>);
      expect(pdf, startsWith('%PDF-1.4'));
      expect(pdf, contains('/Count 1'));
      expect(pdf, endsWith('%%EOF\n'));
    },
    skip: !useAndroidLocal,
  );

  testWidgets('one daily reminder is scheduled only after enabling it', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final database = DoongiDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = LedgerRepository(database);
    final messenger = tester.binding.defaultBinaryMessenger;
    final schedules = <List>[];
    var permissionGranted = false;
    var permissionRequests = 0;
    messenger.setMockMethodCallHandler(AndroidLocal.channel, (call) async {
      if (call.method == 'requestNotifications') {
        permissionRequests++;
        return permissionGranted;
      }
      expect(call.method, 'syncReminders');
      schedules.add(call.arguments as List);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(AndroidLocal.channel, null),
    );
    await openApp(tester, makeContainer(repository));
    await tap(tester, find.byIcon(Icons.settings_outlined));
    expect(find.byType(SwitchListTile), findsOneWidget);
    expect(find.text(fa('settlementReminderDetail')), findsOneWidget);
    final toggle = find.widgetWithText(
      SwitchListTile,
      fa('settlementReminder'),
    );
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);

    Future<void> choose(String hour, String minute) async {
      await tap(tester, find.text(fa('settlementReminderTime')));
      final dialog = find.byType(TimePickerDialog);
      await tap(
        tester,
        find.descendant(
          of: dialog,
          matching: find.byIcon(Icons.keyboard_outlined),
        ),
      );
      final fields = find.descendant(
        of: dialog,
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.at(0), hour);
      await tester.enterText(fields.at(1), minute);
      final ok = MaterialLocalizations.of(tester.element(dialog)).okButtonLabel;
      await tap(tester, find.descendant(of: dialog, matching: find.text(ok)));
    }

    await choose('12', '30');
    expect(schedules, isEmpty);
    expect(permissionRequests, 0);
    await tap(tester, toggle);
    expect(permissionRequests, 1);
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    expect(schedules, isEmpty);

    permissionGranted = true;
    await tap(tester, toggle);
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    expect(schedules.single.single['id'], 2);
    expect(schedules.single.single['minute'], 750);
    await choose('20', '15');
    expect(schedules.last.single['minute'], 1215);
    expect(permissionRequests, 2);

    await tap(tester, toggle);
    expect(schedules, hasLength(3));
    expect(schedules.last, isEmpty);
    final configuration = (await tester.runAsync(repository.settings))!;
    expect(configuration['settlement_minute'], 1215);
    expect(configuration['settlement_reminder'], 0);
    expect(configuration['expense_reminder'], 0);
  }, skip: !useAndroidLocal);

  testWidgets('Android database bridge retries and preserves existing data', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(440, 940));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final directory = Directory.systemTemp.createTempSync('doongi-bridge-');
    final file = File('${directory.path}/doongi.sqlite');
    final seed = sqlite3.open(file.path);
    for (final statement in DoongiDatabase.schemaV1.take(2)) {
      seed.execute(statement);
    }
    seed.execute('UPDATE settings SET name = ?', ['پروفایل قبلی']);
    seed.close();
    addTearDown(() {
      if (file.existsSync()) file.deleteSync();
      directory.deleteSync();
    });

    final connections = <int, Database>{};
    var unavailable = true;
    var nextConnection = 1;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(androidDatabaseChannel, (call) async {
      if (call.method == 'open') {
        if (unavailable) {
          throw PlatformException(
            code: 'DB-open-SQLiteCantOpenDatabaseException',
          );
        }
        final db = sqlite3.open(file.path);
        db.execute('PRAGMA foreign_keys = ON');
        connections[nextConnection] = db;
        return nextConnection++;
      }

      final args = (call.arguments as Map).cast<String, Object?>();
      final id = args['connection'] as int;
      final db = connections[id]!;
      switch (call.method) {
        case 'close':
          connections.remove(id)!.close();
          return null;
        case 'getVersion':
          return db.select('PRAGMA user_version').single.values.single;
        case 'setVersion':
          db.execute('PRAGMA user_version = ${args['version']}');
          return null;
      }

      final sql = args['sql'] as String;
      final values = args['args'] as List<Object?>;
      switch (call.method) {
        case 'select':
          final result = db.select(sql, values);
          return [
            result.columnNames,
            [for (final row in result) row.values.toList()],
          ];
        case 'execute':
          db.execute(sql, values);
          return null;
        case 'insert':
          db.execute(sql, values);
          return db.lastInsertRowId;
        case 'update':
          db.execute(sql, values);
          return db.updatedRows;
        default:
          throw MissingPluginException();
      }
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(androidDatabaseChannel, null);
      for (final db in connections.values) {
        db.close();
      }
    });

    await tester.pumpWidget(const offline.AndroidLocalApp());
    await tester.pumpAndSettle();
    expect(find.text(fa('ledgerLoadError')), findsOneWidget);
    expect(
      find.text('DB-open-SQLiteCantOpenDatabaseException'),
      findsOneWidget,
    );
    unavailable = false;
    await tap(tester, find.text(fa('retry')));
    expect(find.text(fa('overview')), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(DoongiApp)),
      listen: false,
    );
    final repository = container.read(repositoryProvider);
    expect((await repository.settings())['name'], 'پروفایل قبلی');
    expect((await repository.settings()).containsKey('avatar'), isTrue);

    await tap(tester, find.text(fa('newGroup')));
    await tester.enterText(find.byType(TextField).first, 'ثبت در اندروید');
    await tap(tester, find.text(fa('save')));
    expect(find.text('ثبت در اندروید'), findsOneWidget);
    expect((await repository.groups()).single['name'], 'ثبت در اندروید');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(const offline.AndroidLocalApp());
    await tester.pumpAndSettle();
    expect(find.text('ثبت در اندروید'), findsOneWidget);
    expect(nextConnection, 3);
  });
}
