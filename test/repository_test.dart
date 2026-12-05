import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:doongi/data/database.dart';
import 'package:doongi/data/repository.dart';
import 'package:doongi/domain/ledger.dart';

void main() {
  group('expense repository', () {
    late DoongiDatabase database;
    late LedgerRepository repository;
    late int group, payer, member;

    setUp(() async {
      database = DoongiDatabase(NativeDatabase.memory());
      repository = LedgerRepository(database);
      group = await repository.saveGroup(null, 'Trip', '', 0);
      await repository.saveMember(group, null, 'Friend');
      final members = await repository.members(group);
      payer = members.first['id'] as int;
      member = members.last['id'] as int;
    });

    tearDown(() => database.close());

    Future<void> add(int amount, {int? id}) => repository.saveExpense(
      group: group,
      id: id,
      title: 'Dinner',
      amount: amount,
      payer: payer,
      method: SplitMethod.equal,
      inputs: {payer: 1, member: 1},
      date: LedgerRepository.now(),
    );

    test(
      'create, edit and delete recalculate balances with allocation cascade',
      () async {
        await add(110);
        final id = (await repository.expenses(group)).single['id'] as int;
        expect(await repository.balances(group), {payer: 55, member: -55});
        await add(75, id: id);
        expect(await repository.balances(group), {payer: 37, member: -37});
        await repository.deleteExpense(group, id);
        expect(await repository.allocations(id), isEmpty);
        expect(await repository.balances(group), {payer: 0, member: 0});
      },
    );

    test(
      'deleting a group is atomic and removes only its report records',
      () async {
        await add(100);
        final expenseId =
            (await repository.expenses(group)).single['id'] as int;
        final transfer = suggestTransfers(
          await repository.balances(group),
        ).single;
        await repository.settle(group, transfer);
        final retained = await repository.saveGroup(null, 'Keep', '', 0);
        final retainedPayer =
            (await repository.members(retained)).single['id'] as int;
        await repository.saveExpense(
          group: retained,
          title: 'Keep this expense',
          amount: 60,
          payer: retainedPayer,
          method: SplitMethod.equal,
          inputs: {retainedPayer: 1},
          date: 0,
        );

        final before = await repository.backup();
        await database.customStatement("""
        CREATE TRIGGER fail_group_delete BEFORE DELETE ON groups WHEN OLD.id = $group
        BEGIN SELECT RAISE(ABORT, 'group deletion failure'); END
      """);
        await expectLater(
          repository.deleteGroup(group),
          throwsA(isA<Exception>()),
        );
        expect(await repository.backup(), before);
        await database.customStatement('DROP TRIGGER fail_group_delete');

        await repository.deleteGroup(group);
        await repository.deleteGroup(group);
        expect((await repository.groups()).single['id'], retained);
        expect(await repository.members(group), isEmpty);
        expect(await repository.expenses(group), isEmpty);
        expect(await repository.allocations(expenseId), isEmpty);
        expect(await repository.settlements(group), isEmpty);
        expect(await repository.balances(group), isEmpty);
        expect(
          (await repository.activity()).single['title'],
          'Keep this expense',
        );
        expect(
          (await repository.spendingByMember()).single['group_name'],
          'Keep',
        );
        expect(await repository.csv(), isNot(contains('Dinner')));
        final selected =
            jsonDecode(
                  await repository.groupReport({
                    group,
                    retained,
                  }, selfName: 'Me'),
                )
                as Map;
        expect((selected['groups'] as List).single['id'], retained);
        expect((await repository.savedMembers()).single['name'], 'Friend');
      },
    );

    test('concurrent settlement taps record only one payment', () async {
      await add(100);
      final transfer = suggestTransfers(
        await repository.balances(group),
      ).single;
      Future<bool> apply() async {
        try {
          await repository.settle(group, transfer);
          return true;
        } on LedgerError {
          return false;
        }
      }

      final outcomes = await Future.wait([apply(), apply()]);
      expect(outcomes.where((result) => result).length, 1);
      expect(await repository.balances(group), {payer: 0, member: 0});
      final payment = (await repository.settlements(group)).single['id'] as int;
      await repository.deleteSettlement(group, payment);
      expect(await repository.balances(group), {payer: 50, member: -50});
    });

    test(
      'archiving a historical participant preserves old allocations',
      () async {
        await add(90);
        final id = (await repository.expenses(group)).single['id'] as int;
        await repository.archiveMember(group, member, true);
        await add(70, id: id);
        await expectLater(add(40), throwsA(isA<LedgerError>()));
        expect(await repository.balances(group), {payer: 35, member: -35});
      },
    );

    test(
      'bulk removal keeps self, debts, settlements and photo data in backups',
      () async {
        final photo = base64Encode([1, 2, 3]);
        await repository.saveGroup(
          group,
          'Trip',
          '',
          0,
          photo: photo,
          updatePhoto: true,
        );
        await add(100);
        await repository.removeMembers(group, [payer, member, member]);
        expect(
          (await repository.members(group)).map((r) => r['archived']),
          everyElement(1),
        );
        expect(await repository.balances(group), {payer: 50, member: -50});
        await repository.settle(
          group,
          suggestTransfers(await repository.balances(group)).single,
        );
        final backup = await repository.backup();
        await repository.restore(backup);
        expect((await repository.groups()).single['photo'], photo);
        expect((await repository.settlements(group)).single['sender'], member);
        expect(await repository.balances(group), {payer: 0, member: 0});
        expect((await repository.activity()).single['payer_removed'], 1);

        final oldBackup = jsonDecode(backup) as Map;
        oldBackup['version'] = 2;
        (oldBackup['groups'] as List).single.remove('photo');
        await repository.restore(jsonEncode(oldBackup));
        expect((await repository.groups()).single['photo'], isNull);
        expect((await repository.settlements(group)), hasLength(1));
      },
    );

    test('free limits, paid access and CSV numeric columns', () async {
      await repository.saveGroup(null, 'Second', '', 0);
      await expectLater(
        repository.saveGroup(null, 'Third', '', 0),
        throwsA(
          isA<LedgerError>().having((e) => e.key, 'key', 'freeGroupLimit'),
        ),
      );
      for (var i = 0; i < 3; i++) {
        await repository.saveMember(group, null, 'Member $i');
      }
      await expectLater(
        repository.saveMember(group, null, 'Sixth'),
        throwsA(
          isA<LedgerError>().having((e) => e.key, 'key', 'freeMemberLimit'),
        ),
      );
      var active = true;
      final paidRepository = LedgerRepository(
        database,
        annualAccess: () async => active,
      );
      await paidRepository.saveGroup(null, 'Third', '', 0);
      await paidRepository.saveMember(group, null, 'Sixth');
      active = false;
      await expectLater(
        paidRepository.saveMember(group, null, 'Seventh'),
        throwsA(isA<LedgerError>()),
      );
      await paidRepository.saveGroup(group, 'Renamed', '', 0);
      await repository.saveExpense(
        group: group,
        title: '=SUM(1, 2)',
        amount: 120000,
        payer: payer,
        method: SplitMethod.equal,
        inputs: {payer: 1, member: 1},
        date: 1733011200000,
      );
      final csv = await repository.csv(
        headers: const [
          'تاریخ',
          'ساعت',
          'گروه',
          'شرح',
          'پرداخت‌کننده',
          'مبلغ',
          'روش',
        ],
      );
      expect(csv, startsWith('\ufeff"تاریخ","ساعت"'));
      expect(csv, contains('"Renamed","\'=SUM(1, 2)"'));
      expect(csv, contains(',120000,"equal"\r\n'));
    });

    test(
      'export filters both file formats and history removal preserves group members',
      () async {
        await add(100);
        final friend = (await repository.savedMembers()).single;
        final savedId = friend['id'] as int;
        final photo = base64Encode([5, 6, 7]);
        await repository.setSavedMemberPhoto(savedId, photo);
        final second = await repository.saveGroup(null, 'Other group', '', 0);
        await repository.saveMember(second, null, 'Friend', savedId: savedId);
        final copied = (await repository.members(second)).last;
        expect(copied['photo'], photo);
        expect(copied['saved_id'], savedId);
        expect((await repository.members(group)).last['photo'], photo);

        final secondPayer =
            (await repository.members(second)).first['id'] as int;
        await repository.saveExpense(
          group: second,
          title: 'Only in other group',
          amount: 450,
          payer: secondPayer,
          method: SplitMethod.equal,
          inputs: {secondPayer: 1},
          date: 0,
        );
        final csv = await repository.csv(groupIds: {group});
        expect(csv, contains('Dinner'));
        expect(csv, isNot(contains('Only in other group')));
        final parsed =
            jsonDecode(await repository.groupReport({group}, selfName: 'Me'))
                as Map;
        expect(parsed['format'], 'doongi-group-report');
        final reportGroup = (parsed['groups'] as List).single as Map;
        expect(reportGroup['id'], group);
        expect((reportGroup['expenses'] as List).single['title'], 'Dinner');
        expect(parsed.containsKey('settings'), isFalse);

        await repository.deleteSavedMember(savedId);
        expect(await repository.savedMembers(), isEmpty);
        expect(await repository.balances(group), {payer: 50, member: -50});
        expect((await repository.members(group)).last['photo'], photo);
        expect((await repository.members(second)).last['saved_id'], isNull);
        final backup = await repository.backup();
        await repository.restore(backup);
        expect(await repository.savedMembers(), isEmpty);
        expect((await repository.members(second)).last['name'], 'Friend');
      },
    );

    test('JSON round trip and tampered backup rollback', () async {
      await add(100);
      await repository.saveProfile('آزاده', '09123456789', null);
      await repository.savePreferences(
        'fa',
        'dark',
        settlement: true,
        settlementMinute: 1215,
      );
      final original = await repository.backup();
      final document = jsonDecode(original) as Map<String, dynamic>;
      (document['allocations'] as List).first['amount'] = 1;
      await expectLater(
        repository.restore(jsonEncode(document)),
        throwsA(isA<LedgerError>()),
      );
      expect(await repository.backup(), original);
      await repository.saveGroup(null, 'Other', '', 0);
      await repository.restore(original);
      expect(await repository.backup(), original);
      expect(await repository.csv(), contains('Dinner'));
    });
  });

  test(
    'version 3 migration makes existing members reusable and defaults reminders to off',
    () async {
      final database = DoongiDatabase(
        NativeDatabase.memory(
          setup: (raw) {
            for (final statement in DoongiDatabase.schemaV1) {
              raw.execute(statement);
            }
            raw.execute(DoongiDatabase.addAvatar);
            raw.execute(DoongiDatabase.addGroupPhoto);
            raw.execute(
              "INSERT INTO groups(id,name,icon,created) VALUES (1,'Existing',0,0)",
            );
            raw.execute(
              "INSERT INTO members(group_id,name,self) VALUES (1,'Self',1),(1,'Friend',0)",
            );
            raw.execute('PRAGMA user_version=3');
          },
        ),
      );
      addTearDown(database.close);
      final repository = LedgerRepository(database);
      final state = await repository.settings();
      expect(state['settlement_minute'], defaultReminderMinute);
      expect(state['settlement_reminder'], 0);
      final history = (await repository.savedMembers()).single;
      expect(history['name'], 'Friend');
      expect((await repository.members(1)).last['saved_id'], history['id']);
    },
  );

  test(
    'migrates a version 1 file, preserves data, and persists edits after reopening',
    () async {
      final folder = await Directory.systemTemp.createTemp('doongi-db-test');
      final file = File('${folder.path}/ledger.sqlite');
      try {
        final legacy = DoongiDatabase(
          NativeDatabase(
            file,
            setup: (raw) {
              for (final sql in DoongiDatabase.schemaV1) {
                raw.execute(sql);
              }
              raw.execute("UPDATE settings SET name='Legacy' WHERE id=1");
              raw.execute('PRAGMA user_version=1');
            },
          ),
        );
        final oldRepository = LedgerRepository(legacy);
        expect((await oldRepository.settings())['name'], 'Legacy');
        expect((await oldRepository.settings()).containsKey('avatar'), true);
        await oldRepository.saveProfile('Updated', '', null);
        await legacy.close();
        final reopened = DoongiDatabase(NativeDatabase(file));
        expect(
          (await LedgerRepository(reopened).settings())['name'],
          'Updated',
        );
        await reopened.close();
      } finally {
        await folder.delete(recursive: true);
      }
    },
  );
}
