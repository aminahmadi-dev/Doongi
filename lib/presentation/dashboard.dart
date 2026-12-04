import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../application/state.dart';
import '../billing/billing.dart';
import '../data/repository.dart';
import '../localization/strings.dart';
import 'common.dart';
import 'groups.dart';

class Dashboard extends StatelessWidget {
  const Dashboard({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final colors = Theme.of(context).colorScheme;
    return LoadLedger((ledger) {
      final owed = ledger.groups.fold<int>(
        0,
        (sum, g) => sum + max(-g.personal, 0),
      );
      final receivable = ledger.groups.fold<int>(
        0,
        (sum, g) => sum + max(g.personal, 0),
      );
      final pending = ledger.groups.fold<int>(
        0,
        (sum, g) => sum + g.suggestions.length,
      );
      return pageList([
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [colors.primaryContainer, colors.secondaryContainer],
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
            ),
            borderRadius: BorderRadius.circular(28),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                color: colors.onPrimaryContainer,
                size: 30,
              ),
              const SizedBox(height: 16),
              Text(
                s('overview'),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: colors.onPrimaryContainer,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 24,
                runSpacing: 14,
                children: [
                  _Metric(s('owed'), s.money(owed), balanceColor(context, -1)),
                  _Metric(
                    s('receivable'),
                    s.money(receivable),
                    balanceColor(context, 1),
                  ),
                  _Metric(
                    s('pending'),
                    s.number(pending),
                    balanceColor(context, 0),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: colors.tertiaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              spacing: 12,
              children: [
                Icon(Icons.favorite, color: colors.onTertiaryContainer),
                Expanded(
                  child: Text(
                    s('forLeila'),
                    style: TextStyle(color: colors.onTertiaryContainer),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (ledger.settings['name'] == '')
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.person_add_alt),
              label: Text(s('welcome')),
              onPressed: () => context.push('/profile?start=1'),
            ),
          ),
        Section(s('active')),
        if (ledger.groups.isEmpty)
          EmptyCard(s('emptyGroups'), Icons.groups_outlined),
        for (final group in ledger.groups.take(4)) GroupTile(group),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton.icon(
            onPressed: () => editGroup(context),
            icon: const Icon(Icons.add),
            label: Text(s('newGroup')),
          ),
        ),
        Section(s('recent')),
        if (ledger.activity.isEmpty)
          EmptyCard(s('emptyExpenses'), Icons.receipt_long_outlined),
        for (final row in ledger.activity.take(5)) ActivityTile(row),
      ]);
    });
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, this.color);
  final String label, value;
  final Color color;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: color)),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    ),
  );
}

class ActivityPage extends StatelessWidget {
  const ActivityPage({super.key});
  @override
  Widget build(BuildContext context) => LoadLedger(
    (ledger) => pageList([
      if (ledger.activity.isEmpty)
        EmptyCard(
          context.strings('emptyExpenses'),
          Icons.receipt_long_outlined,
        ),
      for (final row in ledger.activity) ActivityTile(row),
    ]),
  );
}

class ActivityTile extends StatelessWidget {
  const ActivityTile(this.row, {super.key});
  final RecordRow row;
  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return Card(
      child: ListTile(
        leading: const Icon(Icons.receipt_long_outlined),
        title: Text(row['title'] as String),
        subtitle: Text(
          "${row['group_name']} · ${s.date(row['created'] as int)}",
        ),
        trailing: Text(s.money(row['amount'] as int)),
        onTap: () => context.push('/groups/${row['group_id']}'),
      ),
    );
  }
}

final _memberSpendingProvider = FutureProvider.autoDispose<List<RecordRow>>((
  ref,
) {
  ref.watch(ledgerProvider);
  return ref.watch(repositoryProvider).spendingByMember();
});

class ReportsPage extends ConsumerWidget {
  const ReportsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plus = ref.watch(offerProvider).value?.status == BillingStatus.active;
    final memberSpending = plus ? ref.watch(_memberSpendingProvider) : null;
    return LoadLedger((ledger) {
      final s = context.strings;
      final total = ledger.groups.fold<int>(0, (sum, g) => sum + g.total);
      return pageList([
        Card(
          child: ListTile(
            leading: const Icon(Icons.bar_chart),
            title: Text(s('total')),
            subtitle: Text(
              s.money(total),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
        ),
        Section(s('reportsTitle')),
        if (ledger.groups.isEmpty) EmptyCard(s('emptyGroups'), Icons.bar_chart),
        for (final group in ledger.groups)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group.data['name'] as String,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(s.money(group.total)),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: total == 0 ? 0 : group.total / total,
                    semanticsLabel: group.data['name'] as String,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ],
              ),
            ),
          ),
        if (memberSpending != null) ...[
          Section(s('premiumFeature')),
          memberSpending.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Text(s('error')),
            data: (rows) => Column(
              children: [
                if (rows.isEmpty)
                  EmptyCard(s('emptyExpenses'), Icons.receipt_long_outlined),
                for (final entry in rows)
                  Card(
                    child: ListTile(
                      title: Text(
                        entry['self'] == 1 && entry['member_name'] == '•'
                            ? s('you')
                            : entry['member_name'] as String,
                      ),
                      subtitle: Text(entry['group_name'] as String),
                      trailing: Text(s.money(entry['amount'] as int)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ]);
    });
  }
}
