import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../billing/billing.dart';
import '../data/database.dart';
import '../data/repository.dart';
import '../domain/ledger.dart';

final repositoryProvider = Provider<LedgerRepository>((ref) {
  final database = DoongiDatabase(driftDatabase(name: 'doongi'));
  ref.onDispose(database.close);
  return LedgerRepository(database, annualAccess: () => hasAnnualAccess(ref));
});

Future<bool> hasAnnualAccess(Ref ref) async {
  try {
    return (await ref.read(offerProvider.future)).hasAnnualAccess;
  } catch (_) {
    return false;
  }
}

final savedMembersProvider = FutureProvider.autoDispose<List<RecordRow>>(
  (ref) => ref.watch(repositoryProvider).savedMembers(),
);

final ledgerProvider = FutureProvider<LedgerSnapshot>((ref) async {
  final repository = ref.watch(repositoryProvider);
  return repository.db.transaction(() async {
    final groups = <GroupSnapshot>[];
    for (final group in await repository.groups()) {
      final id = group['id'] as int;
      groups.add(
        GroupSnapshot(
          group,
          await repository.members(id),
          await repository.expenses(id),
          await repository.balances(id),
          await repository.settlements(id),
        ),
      );
    }
    return LedgerSnapshot(
      await repository.settings(),
      groups,
      await repository.activity(),
    );
  });
});

class GroupSnapshot {
  GroupSnapshot(
    this.data,
    this.members,
    this.expenses,
    this.balances,
    this.settlements,
  );
  final RecordRow data;
  final List<RecordRow> members, expenses, settlements;
  final Map<int, int> balances;
  int get id => data['id'] as int;
  Iterable<RecordRow> get activeMembers =>
      members.where((m) => m['archived'] == 0);
  int get personal =>
      balances[members.where((m) => m['self'] == 1).firstOrNull?['id']] ?? 0;
  int get total =>
      expenses.fold<int>(0, (total, row) => total + (row['amount'] as int));
  List<Transfer> get suggestions => suggestTransfers(balances);
  RecordRow? person(int id) => members.where((m) => m['id'] == id).firstOrNull;
}

class LedgerSnapshot {
  LedgerSnapshot(this.settings, this.groups, this.activity);
  final RecordRow settings;
  final List<GroupSnapshot> groups;
  final List<RecordRow> activity;
}
