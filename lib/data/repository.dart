import 'dart:convert';

import 'package:drift/drift.dart';

import '../domain/ledger.dart';
import 'database.dart';

typedef RecordRow = Map<String, dynamic>;

class LedgerRepository {
  LedgerRepository(this.db, {this.annualAccess});
  final DoongiDatabase db;
  final Future<bool> Function()? annualAccess;

  Future<void> _checkLimit(int count, int limit, String error) async {
    if (count >= limit && !(await annualAccess?.call() ?? false)) {
      throw LedgerError(error);
    }
  }

  Future<int> _count(String sql, [List<int> args = const []]) async =>
      (await rows(sql, args)).single['count'] as int;

  Future<List<RecordRow>> rows(String sql, [List<int> args = const []]) async {
    final result = await db
        .customSelect(sql, variables: args.map(Variable<int>.new).toList())
        .get();
    return result.map((row) => row.data).toList();
  }

  Future<RecordRow> settings() async =>
      (await rows('SELECT * FROM settings')).single;

  Future<void> saveProfile(String name, String phone, String? avatar) async {
    if (phone.isNotEmpty && !RegExp(r'^\+?[0-9]{7,15}$').hasMatch(phone)) {
      throw const LedgerError('invalidPhone');
    }
    await db.customStatement(
      'UPDATE settings SET name=?,phone=?,avatar=? WHERE id=1',
      [name.trim(), phone, avatar],
    );
  }

  Future<void> savePreferences(
    String? language,
    String theme,
    bool expense,
    bool settlement, {
    int? expenseMinute,
    int? settlementMinute,
  }) => db.customStatement(
    '''UPDATE settings SET language=?,theme=?,expense_reminder=?,settlement_reminder=?,
    expense_minute=COALESCE(?,expense_minute),settlement_minute=COALESCE(?,settlement_minute)
    WHERE id=1''',
    [
      language,
      theme,
      expense ? 1 : 0,
      settlement ? 1 : 0,
      expenseMinute,
      settlementMinute,
    ],
  );

  static int now() => DateTime.now().millisecondsSinceEpoch;

  Future<int> saveGroup(
    int? id,
    String name,
    String description,
    int icon, {
    String? photo,
    bool updatePhoto = false,
  }) async {
    _validateName(name);
    if (id != null) {
      await db.customStatement(
        'UPDATE groups SET name=?,description=?,icon=?,photo=CASE WHEN ?=1 THEN ? ELSE photo END WHERE id=?',
        [name.trim(), description.trim(), icon, updatePhoto ? 1 : 0, photo, id],
      );
      return id;
    }
    return db.transaction(() async {
      await _checkLimit(
        await _count('SELECT COUNT(*) AS count FROM groups'),
        freeGroupLimit,
        'freeGroupLimit',
      );
      final created = await db.customInsert(
        'INSERT INTO groups(name,description,icon,created,photo) VALUES(?,?,?,?,?)',
        variables: [
          Variable(name.trim()),
          Variable(description.trim()),
          Variable(icon),
          Variable(now()),
          Variable<String>(photo),
        ],
      );
      final profile = await settings();
      await db.customStatement(
        'INSERT INTO members(group_id,name,self) VALUES(?,?,1)',
        [created, (profile['name'] as String).isEmpty ? '•' : profile['name']],
      );
      return created;
    });
  }

  Future<void> deleteGroup(int id) => db.transaction(() async {
    for (final table in const [
      'settlements',
      'allocations',
      'expenses',
      'members',
    ]) {
      await db.customStatement('DELETE FROM $table WHERE group_id=?', [id]);
    }
    await db.customStatement('DELETE FROM groups WHERE id=?', [id]);
  });

  Future<List<RecordRow>> savedMembers() =>
      rows('SELECT * FROM saved_members ORDER BY last_used DESC,name,id');

  Future<void> setSavedMemberPhoto(int id, String? photo) =>
      db.transaction(() async {
        await db.customStatement(
          'UPDATE saved_members SET photo=? WHERE id=?',
          [photo, id],
        );
        await db.customStatement(
          'UPDATE members SET photo=? WHERE saved_id=?',
          [photo, id],
        );
      });

  Future<void> deleteSavedMember(int id) =>
      db.customStatement('DELETE FROM saved_members WHERE id=?', [id]);

  Future<void> saveMember(
    int group,
    int? id,
    String name, {
    int? savedId,
    String? photo,
    bool updatePhoto = false,
  }) async {
    final trimmed = name.trim();
    _validateName(trimmed);
    await db.transaction(() async {
      if (id != null) {
        final original = (await rows(
          'SELECT * FROM members WHERE group_id=? AND id=?',
          [group, id],
        )).firstOrNull;
        if (original == null) throw const LedgerError('recordMissing');
        final previousPhoto = original['photo'] as String?;
        final nextPhoto = updatePhoto ? photo : previousPhoto;
        await db.customStatement(
          '''UPDATE members SET name=?,photo=?,saved_id=CASE WHEN name=? COLLATE NOCASE
          THEN saved_id ELSE NULL END WHERE group_id=? AND id=?''',
          [trimmed, nextPhoto, trimmed, group, id],
        );
        if (updatePhoto &&
            original['name'] == trimmed &&
            original['saved_id'] is int) {
          await setSavedMemberPhoto(original['saved_id'] as int, nextPhoto);
        }
        return;
      }

      await _checkMemberLimit(group);
      final RecordRow saved;
      if (savedId != null) {
        final entry = (await rows('SELECT * FROM saved_members WHERE id=?', [
          savedId,
        ])).firstOrNull;
        if (entry == null) throw const LedgerError('recordMissing');
        final existing = (await rows(
          'SELECT id,archived FROM members WHERE saved_id=? AND group_id=? ORDER BY archived,id',
          [savedId, group],
        )).firstOrNull;
        if (existing != null) {
          if (existing['archived'] == 0) {
            throw const LedgerError('memberAlreadyInGroup');
          }
          await db.customStatement('UPDATE members SET archived=0 WHERE id=?', [
            existing['id'],
          ]);
          await db.customStatement(
            'UPDATE saved_members SET last_used=? WHERE id=?',
            [now(), savedId],
          );
          return;
        }
        saved = entry;
      } else {
        await db.customStatement(
          'INSERT OR IGNORE INTO saved_members(name,photo,last_used) VALUES(?,?,?)',
          [trimmed, photo, now()],
        );
        saved =
            (await db
                    .customSelect(
                      'SELECT * FROM saved_members WHERE name=? COLLATE NOCASE',
                      variables: [Variable(trimmed)],
                    )
                    .getSingle())
                .data;
      }
      final nextPhoto = updatePhoto ? photo : saved['photo'] as String?;
      await db.customStatement(
        'INSERT INTO members(group_id,name,saved_id,photo) VALUES(?,?,?,?)',
        [group, saved['name'], saved['id'], nextPhoto],
      );
      await db.customStatement(
        'UPDATE saved_members SET last_used=? WHERE id=?',
        [now(), saved['id']],
      );
      if (updatePhoto) await setSavedMemberPhoto(saved['id'] as int, nextPhoto);
    });
  }

  Future<void> _checkMemberLimit(int group) async => _checkLimit(
    await _count(
      'SELECT COUNT(*) AS count FROM members WHERE group_id=? AND archived=0',
      [group],
    ),
    freeMemberLimit,
    'freeMemberLimit',
  );

  Future<void> archiveMember(int group, int id, bool archive) =>
      db.transaction(() async {
        if (!archive) {
          final row = (await rows(
            'SELECT archived FROM members WHERE group_id=? AND id=?',
            [group, id],
          )).firstOrNull;
          if (row == null || row['archived'] == 0) return;
          await _checkMemberLimit(group);
        }
        await db.customStatement(
          'UPDATE members SET archived=? WHERE group_id=? AND id=?',
          [archive ? 1 : 0, group, id],
        );
      });

  Future<void> removeMembers(int group, Iterable<int> ids) =>
      db.transaction(() async {
        for (final id in ids.toSet()) {
          await db.customStatement(
            'UPDATE members SET archived=1 WHERE group_id=? AND id=?',
            [group, id],
          );
        }
      });

  Future<List<RecordRow>> groups() =>
      rows('SELECT * FROM groups ORDER BY created DESC,id DESC');
  Future<List<RecordRow>> members(int group) => rows(
    'SELECT * FROM members WHERE group_id=? ORDER BY self DESC,id',
    [group],
  );
  Future<List<RecordRow>> expenses(int group) => rows(
    'SELECT * FROM expenses WHERE group_id=? ORDER BY created DESC,id DESC',
    [group],
  );
  Future<List<RecordRow>> allocations(int expense) => rows(
    'SELECT * FROM allocations WHERE expense_id=? ORDER BY member_id',
    [expense],
  );
  Future<List<RecordRow>> settlements(int group) => rows(
    'SELECT * FROM settlements WHERE group_id=? ORDER BY created DESC,id DESC',
    [group],
  );

  Future<void> saveExpense({
    required int group,
    int? id,
    required String title,
    required int amount,
    required int payer,
    required SplitMethod method,
    required Map<int, int> inputs,
    required int date,
  }) async {
    _validateName(title);
    final split = splitExpense(amount, method, inputs);
    await db.transaction(() async {
      final people = {
        for (final row in await members(group)) row['id'] as int: row,
      };
      final old = id == null
          ? <RecordRow>[]
          : await rows('SELECT * FROM expenses WHERE group_id=? AND id=?', [
              group,
              id,
            ]);
      if (id != null && old.isEmpty) throw const LedgerError('recordMissing');
      final previous = id == null
          ? <int>{}
          : {
              old.single['payer'] as int,
              for (final allocation in await allocations(id))
                allocation['member_id'] as int,
            };
      for (final member in {payer, ...inputs.keys}) {
        if (!people.containsKey(member) ||
            (people[member]!['archived'] == 1 && !previous.contains(member))) {
          throw const LedgerError('memberUnavailable');
        }
      }
      final expenseId =
          id ??
          await db.customInsert(
            'INSERT INTO expenses(group_id,title,amount,payer,method,created) VALUES(?,?,?,?,?,?)',
            variables: [
              Variable(group),
              Variable(title.trim()),
              Variable(amount),
              Variable(payer),
              Variable(method.name),
              Variable(date),
            ],
          );
      if (id != null) {
        await db.customStatement(
          'UPDATE expenses SET title=?,amount=?,payer=?,method=?,created=? WHERE id=?',
          [title.trim(), amount, payer, method.name, date, id],
        );
        await db.customStatement('DELETE FROM allocations WHERE expense_id=?', [
          id,
        ]);
      }
      for (final entry in split.entries) {
        await db.customStatement('INSERT INTO allocations VALUES(?,?,?,?,?)', [
          group,
          expenseId,
          entry.key,
          entry.value,
          method == SplitMethod.equal ? 1 : inputs[entry.key],
        ]);
      }
    });
  }

  Future<void> deleteExpense(int group, int id) => db.customStatement(
    'DELETE FROM expenses WHERE group_id=? AND id=?',
    [group, id],
  );

  Future<Map<int, int>> balances(int group) async {
    final result = await rows(
      '''SELECT member.id,
      COALESCE((SELECT SUM(amount) FROM expenses WHERE group_id=member.group_id AND payer=member.id),0)
      - COALESCE((SELECT SUM(amount) FROM allocations WHERE group_id=member.group_id AND member_id=member.id),0)
      + COALESCE((SELECT SUM(amount) FROM settlements WHERE group_id=member.group_id AND sender=member.id),0)
      - COALESCE((SELECT SUM(amount) FROM settlements WHERE group_id=member.group_id AND recipient=member.id),0)
      AS balance FROM members AS member WHERE group_id=?''',
      [group],
    );
    return {for (final row in result) row['id'] as int: row['balance'] as int};
  }

  Future<void> settle(int group, Transfer transfer) => db.transaction(() async {
    final current = suggestTransfers(await balances(group));
    if (!current.contains(transfer)) {
      throw const LedgerError('settlementChanged');
    }
    await db.customStatement(
      'INSERT INTO settlements(group_id,sender,recipient,amount,created) VALUES(?,?,?,?,?)',
      [group, transfer.from, transfer.to, transfer.amount, now()],
    );
  });

  Future<void> deleteSettlement(int group, int id) => db.customStatement(
    'DELETE FROM settlements WHERE group_id=? AND id=?',
    [group, id],
  );

  static void _validateName(String name) {
    if (name.trim().isEmpty || name.trim().length > 120) {
      throw const LedgerError('invalidName');
    }
  }

  static const fields = <String, List<String>>{
    'settings': [
      'id',
      'name',
      'phone',
      'language',
      'theme',
      'expense_reminder',
      'settlement_reminder',
      'avatar',
      'expense_minute',
      'settlement_minute',
    ],
    'groups': ['id', 'name', 'description', 'icon', 'created', 'photo'],
    'saved_members': ['id', 'name', 'photo', 'last_used'],
    'members': [
      'id',
      'group_id',
      'name',
      'self',
      'archived',
      'saved_id',
      'photo',
    ],
    'expenses': [
      'id',
      'group_id',
      'payer',
      'title',
      'amount',
      'method',
      'created',
    ],
    'allocations': ['group_id', 'expense_id', 'member_id', 'amount', 'input'],
    'settlements': [
      'id',
      'group_id',
      'sender',
      'recipient',
      'amount',
      'created',
    ],
  };

  Future<String> backup() => db.transaction(
    () async => jsonEncode({
      'format': 'doongi',
      'version': 4,
      for (final table in fields.keys)
        table: await rows('SELECT * FROM $table'),
    }),
  );

  Future<void> restore(String content) async {
    try {
      final document = jsonDecode(content) as RecordRow;
      final version = document['version'];
      if (document['format'] != 'doongi' || ![1, 2, 3, 4].contains(version)) {
        throw const FormatException();
      }
      await db.transaction(() async {
        for (final table in fields.keys.toList().reversed) {
          await db.customStatement('DELETE FROM $table');
        }
        for (final entry in fields.entries) {
          final legacy = version != 4;
          if (legacy && entry.key == 'saved_members') continue;
          final columns = [
            for (final column in entry.value)
              if (!(legacy &&
                      const {
                        'expense_minute',
                        'settlement_minute',
                        'saved_id',
                      }.contains(column)) &&
                  !(legacy && entry.key == 'members' && column == 'photo'))
                column,
          ];
          for (final item in document[entry.key] as List) {
            final row = item as RecordRow;
            if (columns.any(
              (column) =>
                  !row.containsKey(column) &&
                  !(version == 1 && column == 'avatar') &&
                  !((version == 1 || version == 2) && column == 'photo'),
            )) {
              throw const FormatException();
            }
            if (columns.contains('photo')) {
              final photo = row['photo'];
              if (photo != null &&
                  (photo is! String ||
                      photo.length > 1400000 ||
                      base64Decode(photo).isEmpty)) {
                throw const FormatException();
              }
            }
            final placeholders = List.filled(columns.length, '?').join(',');
            await db.customStatement(
              'INSERT INTO ${entry.key} (${columns.join(',')}) VALUES($placeholders)',
              columns.map((column) => row[column]).toList(),
            );
          }
        }
        if (version != 4) await db.seedSavedMembers();
        final profile = await settings();
        final avatar = profile['avatar'];
        if (avatar != null &&
            (avatar is! String ||
                avatar.length > 4000000 ||
                base64Decode(avatar).isEmpty)) {
          throw const FormatException();
        }
        final missingSelf = await rows(
          'SELECT id FROM groups WHERE NOT EXISTS (SELECT 1 FROM members WHERE group_id=groups.id AND self=1)',
        );
        if (missingSelf.isNotEmpty) throw const FormatException();
        for (final expense in await rows('SELECT * FROM expenses')) {
          final components = await allocations(expense['id'] as int);
          final split = splitExpense(
            expense['amount'] as int,
            SplitMethod.values.byName(expense['method'] as String),
            {
              for (final row in components)
                row['member_id'] as int: row['input'] as int,
            },
          );
          if (components.any(
            (row) => split[row['member_id']] != row['amount'],
          )) {
            throw const FormatException();
          }
        }
      });
    } on Exception {
      throw const LedgerError('invalidBackup');
    } on TypeError {
      throw const LedgerError('invalidBackup');
    }
  }

  Future<List<RecordRow>> activity() => rows(
    '''SELECT e.*,g.name AS group_name,m.name AS payer_name,m.archived AS payer_removed
    FROM expenses e JOIN groups g ON e.group_id=g.id JOIN members m ON e.payer=m.id
    ORDER BY e.created DESC,e.id DESC''',
  );

  Future<List<RecordRow>> spendingByMember() => rows('''SELECT
    g.name AS group_name, m.id AS member_id, m.name AS member_name, m.self,
    SUM(a.amount) AS amount
    FROM allocations a JOIN members m ON m.id=a.member_id
    JOIN groups g ON g.id=a.group_id
    GROUP BY g.id,m.id ORDER BY g.name,amount DESC,m.id''');

  Future<String> groupReport(
    Set<int> groupIds, {
    required String selfName,
  }) => db.transaction(() async {
    final entries = <RecordRow>[];
    for (final group in await rows(
      'SELECT id,name,description,created FROM groups ORDER BY created DESC,id DESC',
    )) {
      final id = group['id'] as int;
      if (!groupIds.contains(id)) continue;
      final groupMembers = await members(id);
      final balancesById = await balances(id);
      entries.add({
        ...group,
        'members': [
          for (final member in groupMembers)
            {
              'id': member['id'],
              'name': member['self'] == 1 && member['name'] == '\u2022'
                  ? selfName
                  : member['name'],
              'removed': member['archived'] == 1,
              'balance_toman': balancesById[member['id']] ?? 0,
            },
        ],
        'expenses': [
          for (final expense in await expenses(id))
            {
              ...expense,
              'allocations': await allocations(expense['id'] as int),
            },
        ],
        'settlements': await settlements(id),
      });
    }
    return const JsonEncoder.withIndent('  ').convert({
      'format': 'doongi-group-report',
      'version': 1,
      'currency': 'toman',
      'groups': entries,
    });
  });

  Future<String> csv({
    Set<int>? groupIds,
    List<String> headers = const [
      'date',
      'time',
      'group',
      'expense',
      'payer',
      'amount_toman',
      'split_method',
    ],
    String Function(String name, bool removed)? payerLabel,
    String Function(String method)? methodLabel,
    String Function(DateTime date)? dateLabel,
  }) async {
    String cell(String value) {
      final safe = RegExp(r'^\s*[=+@\-\t\r]').hasMatch(value)
          ? "'$value"
          : value;
      return '"${safe.replaceAll('"', '""')}"';
    }

    String two(int value) => value.toString().padLeft(2, '0');

    final output = StringBuffer('\ufeff')
      ..write(headers.map(cell).join(','))
      ..write('\r\n');
    for (final expense in await activity()) {
      if (groupIds != null && !groupIds.contains(expense['group_id'])) continue;
      final date = DateTime.fromMillisecondsSinceEpoch(
        expense['created'] as int,
      );
      final name = expense['payer_name'] as String;
      final method = expense['method'] as String;
      output
        ..write(
          [
            cell(
              dateLabel?.call(date) ??
                  "${date.year}-${two(date.month)}-${two(date.day)}",
            ),
            cell("${two(date.hour)}:${two(date.minute)}"),
            cell(expense['group_name'] as String),
            cell(expense['title'] as String),
            cell(payerLabel?.call(name, expense['payer_removed'] == 1) ?? name),
            expense['amount'].toString(),
            cell(methodLabel?.call(method) ?? method),
          ].join(','),
        )
        ..write('\r\n');
    }
    return output.toString();
  }
}
