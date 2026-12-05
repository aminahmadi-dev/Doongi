import 'package:material_ui/material_ui.dart';

import '../localization/strings.dart';
import 'common.dart';

class GuidePage extends StatelessWidget {
  const GuidePage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final colors = Theme.of(context).colorScheme;
    final steps = [
      (
        'guideGroup',
        'guideGroupBody',
        [
          ListTile(
            leading: const GroupAvatar(icon: 0),
            title: Text(s('guideExampleGroup')),
            subtitle: Text(s('groupPhoto')),
            trailing: const Icon(Icons.add_a_photo_outlined),
          ),
        ],
      ),
      (
        'guideMembers',
        'guideMembersBody',
        [
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(s('guideExampleName')),
            trailing: const Icon(Icons.check_box_outlined),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: 16,
              end: 16,
              bottom: 12,
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Chip(
                  avatar: const Icon(Icons.person_add_alt),
                  label: Text(s('addMember')),
                ),
                Chip(
                  avatar: Icon(
                    Icons.person_remove_outlined,
                    color: colors.error,
                  ),
                  label: Text(
                    s('removeMembers'),
                    style: TextStyle(color: colors.error),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      (
        'guideMemberHistory',
        'guideMemberHistoryBody',
        [
          ListTile(
            leading: const Icon(Icons.contacts_outlined),
            title: Text(s('savedMembers')),
          ),
          ListTile(
            leading: const PhotoAvatar(icon: Icons.person_outline),
            title: Text(s('guideExampleName')),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                const Icon(Icons.add_a_photo_outlined),
                Icon(Icons.person_remove_outlined, color: colors.error),
              ],
            ),
          ),
        ],
      ),
      (
        'guideExpense',
        'guideExpenseBody',
        [
          ListTile(
            leading: const Icon(Icons.receipt_long_outlined),
            title: Text(s('guideExampleExpense')),
            trailing: Text(s.money(240000)),
          ),
          ListTile(
            leading: const Icon(Icons.call_split_outlined),
            title: Text(s('method')),
            trailing: Text(s('equal')),
          ),
        ],
      ),
      (
        'guideSettle',
        'guideSettleBody',
        [
          ListTile(
            leading: Icon(Icons.north_east, color: balanceColor(context, -1)),
            title: Text(
              s.settlementPerson(s('settlementSender'), s('guideExampleName')),
              style: TextStyle(color: balanceColor(context, -1)),
            ),
          ),
          ListTile(
            leading: Icon(Icons.south_west, color: balanceColor(context, 1)),
            title: Text(
              s.settlementPerson(s('settlementRecipient'), s('you')),
              style: TextStyle(color: balanceColor(context, 1)),
            ),
          ),
          ListTile(
            title: Text(s('settleAction')),
            trailing: Text(s.money(120000)),
          ),
        ],
      ),
      (
        'guideSettlementHistory',
        'guideSettlementHistoryBody',
        [
          ListTile(
            leading: const Icon(Icons.history),
            title: Text(
              s.settlementPerson(s('settlementSender'), s('guideExampleName')),
            ),
            subtitle: Text(
              s.settlementPerson(s('settlementRecipient'), s('you')),
            ),
            trailing: Text(s.money(120000)),
          ),
        ],
      ),
      (
        'guideReminders',
        'guideRemindersBody',
        [
          ListTile(
            leading: const Icon(Icons.notifications_active_outlined),
            title: Text(s('settlementReminder')),
            trailing: Icon(Icons.toggle_on, color: colors.primary),
          ),
          ListTile(
            leading: const Icon(Icons.schedule_outlined),
            title: Text(s('settlementReminderTime')),
            trailing: Text(s.clock(1170)),
          ),
        ],
      ),
      (
        'guideExport',
        'guideExportBody',
        [
          ListTile(
            leading: const Icon(Icons.check_box_outlined),
            title: Text(s('guideExampleGroup')),
            subtitle: Text(s('selectReportGroups')),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: 16,
              end: 16,
              bottom: 12,
            ),
            child: Wrap(
              spacing: 8,
              children: [
                Chip(
                  avatar: const Icon(Icons.table_chart_outlined),
                  label: Text(s('exportCsv')),
                ),
                Chip(
                  avatar: const Icon(Icons.data_object),
                  label: Text(s('exportJson')),
                ),
                Chip(
                  avatar: const Icon(Icons.picture_as_pdf_outlined),
                  label: Text(s('exportPdf')),
                ),
              ],
            ),
          ),
        ],
      ),
      (
        'guideBackup',
        'guideBackupBody',
        [
          ListTile(
            leading: const Icon(Icons.save_alt),
            title: Text(s('backup')),
            trailing: const Icon(Icons.insert_drive_file_outlined),
          ),
        ],
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(s('usageGuide'))),
      body: SafeArea(
        child: pageList([
          for (var i = 0; i < steps.length; i++) ...[
            Section("${s.number(i + 1)}. ${s(steps[i].$1)}"),
            Text(s(steps[i].$2)),
            const SizedBox(height: 10),
            Card(
              color: colors.surfaceContainerLow,
              child: Column(children: steps[i].$3),
            ),
          ],
        ]),
      ),
    );
  }
}
