import 'package:drift/drift.dart';

class DoongiDatabase extends GeneratedDatabase {
  DoongiDatabase(super.executor);

  @override
  int get schemaVersion => 4;

  @override
  Iterable<TableInfo> get allTables => const [];
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) => transaction(() async {
      for (final statement in schemaV1) {
        await customStatement(statement);
      }
      await _ensureColumn('settings', 'avatar', addAvatar);
      await _ensureColumn('groups', 'photo', addGroupPhoto);
      await _upgradeV4();
      await customStatement('PRAGMA user_version = $schemaVersion');
    }),
    onUpgrade: (_, from, to) async {
      await transaction(() async {
        if (from < 2 && to >= 2) {
          await _ensureColumn('settings', 'avatar', addAvatar);
        }
        if (from < 3 && to >= 3) {
          await _ensureColumn('groups', 'photo', addGroupPhoto);
        }
        if (from < 4 && to >= 4) await _upgradeV4();
        await customStatement('PRAGMA user_version = $to');
      });
    },
    beforeOpen: (_) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<void> _ensureColumn(
    String table,
    String name,
    String migration,
  ) async {
    final columns = await customSelect('PRAGMA table_info($table)').get();
    if (!columns.any((column) => column.read<String>('name') == name)) {
      await customStatement(migration);
    }
  }

  Future<void> _upgradeV4() async {
    await customStatement(createSavedMembers);
    await _ensureColumn(
      'members',
      'saved_id',
      'ALTER TABLE members ADD COLUMN saved_id INTEGER REFERENCES saved_members(id) ON DELETE SET NULL',
    );
    await _ensureColumn(
      'members',
      'photo',
      'ALTER TABLE members ADD COLUMN photo TEXT',
    );
    for (final kind in ['expense', 'settlement']) {
      final column = '${kind}_minute';
      await _ensureColumn(
        'settings',
        column,
        'ALTER TABLE settings ADD COLUMN $column INTEGER NOT NULL DEFAULT 1140 CHECK($column BETWEEN 0 AND 1439)',
      );
    }
    await seedSavedMembers();
  }

  Future<void> seedSavedMembers() async {
    await customStatement('''
      INSERT OR IGNORE INTO saved_members(name, last_used)
      SELECT trim(name), 0 FROM members WHERE self=0 ORDER BY id
    ''');
    await customStatement('''
      UPDATE members SET saved_id=(
        SELECT id FROM saved_members WHERE name=trim(members.name) COLLATE NOCASE
      ) WHERE self=0 AND saved_id IS NULL
    ''');
  }

  static const createSavedMembers = '''
    CREATE TABLE IF NOT EXISTS saved_members (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL COLLATE NOCASE UNIQUE CHECK(length(trim(name)) BETWEEN 1 AND 120),
      photo TEXT,
      last_used INTEGER NOT NULL
    )''';

  static const addAvatar = 'ALTER TABLE settings ADD COLUMN avatar TEXT';
  static const addGroupPhoto = 'ALTER TABLE groups ADD COLUMN photo TEXT';
  static const schemaV1 = <String>[
    '''CREATE TABLE IF NOT EXISTS settings (
      id INTEGER PRIMARY KEY CHECK(id=1),
      name TEXT NOT NULL DEFAULT '', phone TEXT NOT NULL DEFAULT '',
      language TEXT CHECK(language IN ('en','fa')),
      theme TEXT NOT NULL DEFAULT 'system' CHECK(theme IN ('system','light','dark')),
      expense_reminder INTEGER NOT NULL DEFAULT 0 CHECK(expense_reminder IN (0,1)),
      settlement_reminder INTEGER NOT NULL DEFAULT 0 CHECK(settlement_reminder IN (0,1))
    )''',
    'INSERT OR IGNORE INTO settings(id) VALUES(1)',
    '''CREATE TABLE IF NOT EXISTS groups (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL CHECK(length(trim(name)) BETWEEN 1 AND 120),
      description TEXT NOT NULL DEFAULT '', icon INTEGER NOT NULL CHECK(icon BETWEEN 0 AND 5),
      created INTEGER NOT NULL
    )''',
    '''CREATE TABLE IF NOT EXISTS members (
      id INTEGER PRIMARY KEY AUTOINCREMENT, group_id INTEGER NOT NULL REFERENCES groups(id),
      name TEXT NOT NULL CHECK(length(trim(name)) BETWEEN 1 AND 120),
      self INTEGER NOT NULL DEFAULT 0 CHECK(self IN (0,1)),
      archived INTEGER NOT NULL DEFAULT 0 CHECK(archived IN (0,1)),
      UNIQUE(group_id,id)
    )''',
    'CREATE UNIQUE INDEX IF NOT EXISTS one_self ON members(group_id) WHERE self=1',
    '''CREATE TABLE IF NOT EXISTS expenses (
      id INTEGER PRIMARY KEY AUTOINCREMENT, group_id INTEGER NOT NULL REFERENCES groups(id),
      payer INTEGER NOT NULL, title TEXT NOT NULL CHECK(length(trim(title)) BETWEEN 1 AND 120),
      amount INTEGER NOT NULL CHECK(amount BETWEEN 1 AND 1000000000000),
      method TEXT NOT NULL CHECK(method IN ('equal','amounts','percentages','shares')),
      created INTEGER NOT NULL, UNIQUE(group_id,id),
      FOREIGN KEY(group_id,payer) REFERENCES members(group_id,id)
    )''',
    '''CREATE TABLE IF NOT EXISTS allocations (
      group_id INTEGER NOT NULL, expense_id INTEGER NOT NULL, member_id INTEGER NOT NULL,
      amount INTEGER NOT NULL CHECK(amount BETWEEN 0 AND 1000000000000),
      input INTEGER NOT NULL CHECK(input BETWEEN 0 AND 1000000000000),
      PRIMARY KEY(expense_id,member_id),
      FOREIGN KEY(group_id,expense_id) REFERENCES expenses(group_id,id) ON DELETE CASCADE,
      FOREIGN KEY(group_id,member_id) REFERENCES members(group_id,id)
    )''',
    '''CREATE TABLE IF NOT EXISTS settlements (
      id INTEGER PRIMARY KEY AUTOINCREMENT, group_id INTEGER NOT NULL REFERENCES groups(id),
      sender INTEGER NOT NULL, recipient INTEGER NOT NULL CHECK(sender<>recipient),
      amount INTEGER NOT NULL CHECK(amount>0), created INTEGER NOT NULL,
      FOREIGN KEY(group_id,sender) REFERENCES members(group_id,id),
      FOREIGN KEY(group_id,recipient) REFERENCES members(group_id,id)
    )''',
    'CREATE INDEX IF NOT EXISTS expense_group_date ON expenses(group_id,created)',
    'CREATE INDEX IF NOT EXISTS settlement_group_date ON settlements(group_id,created)',
  ];
}
