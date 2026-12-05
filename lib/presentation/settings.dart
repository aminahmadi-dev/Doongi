import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../application/state.dart';
import '../billing/billing.dart';
import '../data/repository.dart';
import '../domain/ledger.dart';
import '../localization/persian_date.dart';
import '../localization/strings.dart';
import '../notifications/reminders.dart';
import '../platform/android_local.dart';
import '../platform/gallery.dart';
import 'common.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});
  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool busy = false;

  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await task();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> preferences(
    RecordRow row, {
    String? language,
    String? theme,
    bool? expense,
    bool? settlement,
    int? expenseMinute,
    int? settlementMinute,
  }) => run(() async {
    final code = language ?? row['language'] as String?;
    final appearance = theme ?? row['theme'] as String;
    final expenseOn = expense ?? row['expense_reminder'] == 1;
    final settlementOn = settlement ?? row['settlement_reminder'] == 1;
    final expenseTime = expenseMinute ?? row['expense_minute'] as int;
    final settlementTime = settlementMinute ?? row['settlement_minute'] as int;
    if ((expense == true || settlement == true) &&
        !await Reminders.instance.requestPermission()) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.strings('permission'))));
      }
      return;
    }
    if (!mounted) return;
    if (language != null && (expenseOn || settlementOn) ||
        expense != null ||
        settlement != null ||
        (expenseMinute != null && expenseOn) ||
        (settlementMinute != null && settlementOn)) {
      await Reminders.instance.sync(
        Strings(Locale(code ?? Strings.defaultLanguage)),
        expense: expenseOn,
        settlement: settlementOn,
        expenseMinute: expenseTime,
        settlementMinute: settlementTime,
      );
    }
    await ref
        .read(repositoryProvider)
        .savePreferences(
          code,
          appearance,
          expenseOn,
          settlementOn,
          expenseMinute: expenseTime,
          settlementMinute: settlementTime,
        );
    if (mounted) ref.invalidate(ledgerProvider);
  });

  Future<void> pickReminderTime(RecordRow row, {required bool expense}) async {
    final initial =
        row[expense ? 'expense_minute' : 'settlement_minute'] as int;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
      helpText: context.strings(
        expense ? 'expenseReminderTime' : 'settlementReminderTime',
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    final minutes = picked.hour * 60 + picked.minute;
    await preferences(
      row,
      expenseMinute: expense ? minutes : null,
      settlementMinute: expense ? null : minutes,
    );
  }

  Future<void> shareBackup(BuildContext anchor) => run(() async {
    final content = await ref.read(repositoryProvider).backup();
    if (anchor.mounted) {
      await shareReportFile(anchor, content, ExportFormat.backup);
    }
  });

  Future<void> restore() => run(() async {
    if (!await confirm(context, 'restoreWarning', 'restore') || !mounted) {
      return;
    }
    final path = useAndroidLocal
        ? await AndroidLocal.channel.invokeMethod<String>('pickBackup')
        : (await FilePicker.platform.pickFiles(
            type: FileType.custom,
            allowedExtensions: ['json'],
          ))?.files.single.path;
    if (path == null || !mounted) return;
    final file = File(path);
    if (await file.length() > 32 * 1024 * 1024) {
      throw const LedgerError('invalidBackup');
    }
    final repository = ref.read(repositoryProvider);
    await repository.restore(await file.readAsString());
    if (!mounted) return;
    ref.invalidate(ledgerProvider);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.strings('restored'))));
    final state = await repository.settings();
    if (!mounted) return;
    final code = state['language'] as String? ?? Strings.defaultLanguage;
    await Reminders.instance.sync(
      Strings(Locale(code)),
      expense: state['expense_reminder'] == 1,
      settlement: state['settlement_reminder'] == 1,
      expenseMinute: state['expense_minute'] as int,
      settlementMinute: state['settlement_minute'] as int,
    );
  });

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return LoadLedger((ledger) {
      final row = ledger.settings;
      return pageList([
        Card(
          child: ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(s('profile')),
            subtitle: Text(row['name'] as String),
            onTap: () => context.push('/profile'),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: Text(s('usageGuide')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/guide'),
          ),
        ),
        Section(s('language')),
        DropdownButtonFormField<String>(
          key: ValueKey(row['language']),
          initialValue: row['language'] as String? ?? Strings.defaultLanguage,
          isExpanded: true,
          decoration: InputDecoration(labelText: s('language')),
          items: [
            for (final item in {'fa': 'persian', 'en': 'english'}.entries)
              DropdownMenuItem(value: item.key, child: Text(s(item.value))),
          ],
          onChanged: busy ? null : (value) => preferences(row, language: value),
        ),
        Section(s('theme')),
        DropdownButtonFormField<String>(
          key: ValueKey(row['theme']),
          initialValue: row['theme'] as String,
          isExpanded: true,
          decoration: InputDecoration(labelText: s('theme')),
          items: [
            for (final item in {
              'system': 'device',
              'light': 'light',
              'dark': 'dark',
            }.entries)
              DropdownMenuItem(value: item.key, child: Text(s(item.value))),
          ],
          onChanged: busy ? null : (value) => preferences(row, theme: value),
        ),
        Section(s('notifications')),
        Text(s(Platform.isIOS ? 'iosReminderNote' : 'reminderNote')),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                title: Text(s('expenseReminder')),
                subtitle: Text(s('expenseReminderDetail')),
                value: row['expense_reminder'] == 1,
                onChanged: busy
                    ? null
                    : (value) => preferences(row, expense: value),
              ),
              SwitchListTile(
                title: Text(s('settlementReminder')),
                subtitle: Text(s('settlementReminderDetail')),
                value: row['settlement_reminder'] == 1,
                onChanged: busy
                    ? null
                    : (value) => preferences(row, settlement: value),
              ),
              const Divider(),
              for (final expense in [true, false])
                ListTile(
                  enabled: !busy,
                  leading: const Icon(Icons.schedule_outlined),
                  title: Text(
                    s(
                      expense
                          ? 'expenseReminderTime'
                          : 'settlementReminderTime',
                    ),
                  ),
                  trailing: Text(
                    s.clock(
                      row[expense ? 'expense_minute' : 'settlement_minute']
                          as int,
                    ),
                  ),
                  onTap: () => pickReminderTime(row, expense: expense),
                ),
            ],
          ),
        ),
        Section(s('data')),
        Text(s('backupNote')),
        Card(
          child: Column(
            children: [
              Builder(
                builder: (anchor) => ListTile(
                  enabled: !busy,
                  leading: const Icon(Icons.save_alt),
                  title: Text(s('backup')),
                  onTap: () => shareBackup(anchor),
                ),
              ),
              ListTile(
                enabled: !busy,
                leading: const Icon(Icons.restore),
                title: Text(s('restore')),
                onTap: restore,
              ),
              ListTile(
                enabled: !busy,
                leading: const Icon(Icons.table_chart_outlined),
                title: Text(s('exportReport')),
                onTap: () => context.push('/export'),
              ),
            ],
          ),
        ),
        Section(s('annualPlan')),
        const _AnnualPlanCard(),
        if (ref.watch(offerProvider).value?.status != BillingStatus.unavailable)
          _PurchaseCard(run: run, busy: busy),
      ]);
    });
  }
}

class _AnnualPlanCard extends ConsumerWidget {
  const _AnnualPlanCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.strings;
    final offer = ref.watch(offerProvider).value;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Text(s('annualFree')),
            Text(s('annualTerm')),
            Text(s('annualExpiration')),
            if (offer?.hasAnnualAccess == true)
              Text(
                "${s('annualValidUntil')} ${s.date(offer!.annualExpiry!.millisecondsSinceEpoch)}",
              )
            else
              Text(s('annualUnavailable')),
          ],
        ),
      ),
    );
  }
}

enum ExportFormat {
  csv('csv', 'doongi-expenses.csv', 'text/csv'),
  groupJson('groupJson', 'doongi-group-report.json', 'application/json'),
  backup('json', 'doongi-backup.json', 'application/json');

  const ExportFormat(this.channelName, this.filename, this.mimeType);
  final String channelName, filename, mimeType;
}

Future<void> shareReportFile(
  BuildContext anchor,
  String content,
  ExportFormat format,
) async {
  if (useAndroidLocal) {
    await AndroidLocal.channel.invokeMethod<void>('share', {
      'content': content,
      'format': format.channelName,
    });
    return;
  }
  final directory = await (await getTemporaryDirectory()).createTemp(
    'doongi-export-',
  );
  final file = File('${directory.path}/${format.filename}');
  await file.writeAsString(content, flush: true);
  if (!anchor.mounted) return;
  final box = anchor.findRenderObject()! as RenderBox;
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: format.mimeType)],
      sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
    ),
  );
}

class ExpenseExportPage extends ConsumerStatefulWidget {
  const ExpenseExportPage({super.key});

  @override
  ConsumerState<ExpenseExportPage> createState() => _ExpenseExportPageState();
}

class _ExpenseExportPageState extends ConsumerState<ExpenseExportPage> {
  bool busy = false;
  static const headers = [
    'csvDate',
    'csvTime',
    'csvGroup',
    'csvExpense',
    'payer',
    'csvAmount',
    'csvMethod',
  ];

  String payer(Strings s, String name, bool removed) =>
      s.memberName(name == '\u2022' ? s('you') : name, removed: removed);

  final selected = <int>{};

  Future<void> share(
    BuildContext anchor,
    Set<int> groups,
    ExportFormat format,
  ) async {
    if (busy || groups.isEmpty) return;
    final s = context.strings;
    setState(() => busy = true);
    try {
      final repository = ref.read(repositoryProvider);
      final content = format == ExportFormat.csv
          ? await repository.csv(
              groupIds: groups,
              headers: headers.map(s.call).toList(),
              payerLabel: (name, removed) => payer(s, name, removed),
              methodLabel: s.call,
              dateLabel: s.isPersian
                  ? (date) => formatPersianDate(date, compact: true)
                  : null,
            )
          : await repository.groupReport(groups, selfName: s('you'));
      if (anchor.mounted) await shareReportFile(anchor, content, format);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(s('exportReport'))),
      body: SafeArea(
        child: LoadLedger((ledger) {
          final all = ledger.groups.map((group) => group.id).toSet();
          final groups = selected.intersection(all);
          final expenses = ledger.activity
              .where((entry) => groups.contains(entry['group_id']))
              .toList();
          return pageList([
            if (all.isEmpty)
              EmptyCard(s('emptyGroups'), Icons.groups_outlined)
            else ...[
              Section(s('selectReportGroups')),
              Text(s('selectReportGroupsNote')),
              Card(
                child: Column(
                  children: [
                    CheckboxListTile(
                      value: groups.length == all.length,
                      title: Text(s('selectAllGroups')),
                      onChanged: busy
                          ? null
                          : (enabled) => setState(() {
                              selected.clear();
                              if (enabled == true) selected.addAll(all);
                            }),
                    ),
                    for (final group in ledger.groups)
                      CheckboxListTile(
                        value: groups.contains(group.id),
                        title: Text(group.data['name'] as String),
                        onChanged: busy
                            ? null
                            : (checked) => setState(() {
                                if (checked == true) {
                                  selected.add(group.id);
                                } else {
                                  selected.remove(group.id);
                                }
                              }),
                      ),
                  ],
                ),
              ),
              if (groups.isNotEmpty) ...[
                if (expenses.isEmpty)
                  EmptyCard(s('emptyExpenses'), Icons.receipt_long_outlined)
                else ...[
                  if (expenses.length > 25) Text(s('exportPreviewLimited')),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor: WidgetStatePropertyAll(
                          colors.secondaryContainer,
                        ),
                        columns: [
                          for (final key in [
                            'date',
                            'csvGroup',
                            'csvExpense',
                            'payer',
                            'csvAmount',
                            'csvMethod',
                          ])
                            DataColumn(
                              label: Text(s(key)),
                              numeric: key == 'csvAmount',
                            ),
                        ],
                        rows: [
                          for (final row in expenses.take(25))
                            DataRow(
                              cells: [
                                DataCell(Text(s.date(row['created'] as int))),
                                DataCell(Text(row['group_name'] as String)),
                                DataCell(Text(row['title'] as String)),
                                DataCell(
                                  Text(
                                    payer(
                                      s,
                                      row['payer_name'] as String,
                                      row['payer_removed'] == 1,
                                    ),
                                  ),
                                ),
                                DataCell(Text(s.number(row['amount'] as int))),
                                DataCell(Text(s(row['method'] as String))),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 12),
              Builder(
                builder: (anchor) => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: busy || groups.isEmpty
                          ? null
                          : () => share(anchor, groups, ExportFormat.csv),
                      icon: const Icon(Icons.ios_share_outlined),
                      label: Text(s('exportCsv')),
                    ),
                    OutlinedButton.icon(
                      onPressed: busy || groups.isEmpty
                          ? null
                          : () => share(anchor, groups, ExportFormat.groupJson),
                      icon: const Icon(Icons.data_object),
                      label: Text(s('exportJson')),
                    ),
                  ],
                ),
              ),
            ],
          ]);
        }),
      ),
    );
  }
}

class _PurchaseCard extends ConsumerWidget {
  const _PurchaseCard({required this.run, required this.busy});
  final Future<void> Function(Future<void> Function()) run;
  final bool busy;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.strings;
    final offer = ref.watch(offerProvider).value;
    Future<void> store(bool restore) => run(() async {
      final billing = ref.read(billingProvider);
      final result = restore
          ? await billing.restore()
          : await billing.purchase();
      ref.invalidate(offerProvider);
      if (context.mounted && result.status == BillingStatus.pending) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(s('purchasePending'))));
      }
    });
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s('premiumNote')),
            Text(s('premiumFeature')),
            if (offer?.status == BillingStatus.active) Text(s('premiumActive')),
            if (offer?.status == BillingStatus.unavailable ||
                ref.watch(offerProvider).hasError)
              Text(s('storeUnavailable')),
            if (offer?.price != null && offer?.status == BillingStatus.free)
              FilledButton(
                onPressed: busy ? null : () => store(false),
                child: Text("${s('purchase')} · ${offer!.price}"),
              ),
            if (offer != null && offer.status != BillingStatus.unavailable)
              TextButton(
                onPressed: busy ? null : () => store(true),
                child: Text(s('restorePurchase')),
              ),
          ],
        ),
      ),
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({this.onboarding = false, super.key});
  final bool onboarding;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(context.strings(onboarding ? 'welcome' : 'profile')),
    ),
    body: SafeArea(
      child: LoadLedger((ledger) => _ProfileForm(ledger.settings, onboarding)),
    ),
  );
}

class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm(this.profile, this.onboarding);
  final RecordRow profile;
  final bool onboarding;
  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  late final name = TextEditingController(
    text: widget.profile['name'] as String,
  );
  late final phone = TextEditingController(
    text: widget.profile['phone'] as String,
  );
  late String? avatar = widget.profile['avatar'] as String?;
  bool busy = false;
  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    super.dispose();
  }

  Future<void> pick() async {
    try {
      final content = await pickGalleryPhoto(maxBytes: 2000000);
      if (mounted && content != null) setState(() => avatar = content);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return pageList([
      Text(s('profileNote')),
      const SizedBox(height: 22),
      Center(
        child: CircleAvatar(
          radius: 42,
          backgroundImage: avatar == null
              ? null
              : MemoryImage(base64Decode(avatar!)),
          child: avatar == null
              ? const Icon(Icons.person_outline, size: 36)
              : null,
        ),
      ),
      Center(
        child: Wrap(
          children: [
            TextButton(onPressed: busy ? null : pick, child: Text(s('photo'))),
            if (avatar != null)
              TextButton(
                onPressed: busy ? null : () => setState(() => avatar = null),
                child: Text(s('removePhoto')),
              ),
          ],
        ),
      ),
      TextField(
        controller: name,
        maxLength: 120,
        decoration: InputDecoration(labelText: s('name')),
      ),
      TextField(
        controller: phone,
        textDirection: TextDirection.ltr,
        keyboardType: TextInputType.phone,
        decoration: InputDecoration(labelText: s('phone')),
      ),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: busy
            ? null
            : () async {
                setState(() => busy = true);
                final ok = await commit(
                  context,
                  ref,
                  () => ref
                      .read(repositoryProvider)
                      .saveProfile(
                        name.text,
                        normalizeDigits(
                          phone.text,
                        ).replaceAll(RegExp(r'[\s()-]'), ''),
                        avatar,
                      ),
                );
                if (!context.mounted) return;
                if (ok) {
                  context.pop();
                } else {
                  setState(() => busy = false);
                }
              },
        child: Text(s('save')),
      ),
      if (widget.onboarding)
        TextButton(onPressed: () => context.pop(), child: Text(s('skip'))),
    ]);
  }
}
