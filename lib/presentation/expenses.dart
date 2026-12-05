import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/state.dart';
import '../data/repository.dart';
import '../domain/ledger.dart';
import '../localization/strings.dart';
import 'common.dart';
import 'money_input.dart';
import 'persian_calendar_delegate.dart';

Future<void> openExpenseEditor(
  BuildContext context,
  GroupSnapshot group, [
  RecordRow? expense,
  List<RecordRow>? allocations,
]) => Navigator.of(context).push<void>(
  MaterialPageRoute(builder: (_) => ExpenseEditor(group, expense, allocations)),
);

Future<void> openExpenseDetails(
  BuildContext context,
  GroupSnapshot group,
  RecordRow expense,
) => Navigator.of(context).push<void>(
  MaterialPageRoute(builder: (_) => _ExpenseDetails(group, expense)),
);

class _ExpenseDetails extends ConsumerStatefulWidget {
  const _ExpenseDetails(this.group, this.expense);
  final GroupSnapshot group;
  final RecordRow expense;
  @override
  ConsumerState<_ExpenseDetails> createState() => _ExpenseDetailsState();
}

class _ExpenseDetailsState extends ConsumerState<_ExpenseDetails> {
  late var expense = widget.expense;
  late var allocations = ref
      .read(repositoryProvider)
      .allocations(expense['id'] as int);
  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final group = widget.group;
    return Scaffold(
      appBar: AppBar(
        title: Text(s('expenseDetails')),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: s('delete'),
            onPressed: () async {
              if (!await confirm(context, 'confirmDelete', 'delete') ||
                  !context.mounted) {
                return;
              }
              final ok = await commit(
                context,
                ref,
                () => ref
                    .read(repositoryProvider)
                    .deleteExpense(group.id, expense['id'] as int),
              );
              if (ok && context.mounted) Navigator.pop(context);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: FutureBuilder<List<RecordRow>>(
          future: allocations,
          builder: (context, state) {
            if (state.hasError) return Center(child: Text(s('error')));
            final rows = state.data;
            if (rows == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return pageList([
              Section(expense['title'] as String),
              Text(
                s.money(expense['amount'] as int),
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              ListTile(
                title: Text(s('payer')),
                trailing: Text(personName(s, group, expense['payer'] as int)),
              ),
              ListTile(
                title: Text(s('date')),
                trailing: Text(s.date(expense['created'] as int)),
              ),
              ListTile(
                title: Text(s('method')),
                trailing: Text(s(expense['method'] as String)),
              ),
              Section(s('participants')),
              for (final row in rows)
                Card(
                  child: ListTile(
                    title: Text(personName(s, group, row['member_id'] as int)),
                    trailing: Text(s.money(row['amount'] as int)),
                  ),
                ),
              FilledButton.icon(
                icon: const Icon(Icons.edit_outlined),
                label: Text(s('edit')),
                onPressed: () async {
                  await openExpenseEditor(context, group, expense, rows);
                  if (!context.mounted) return;
                  final repository = ref.read(repositoryProvider);
                  final entries = await repository.expenses(group.id);
                  if (!context.mounted) return;
                  setState(() {
                    expense = entries.firstWhere(
                      (entry) => entry['id'] == expense['id'],
                      orElse: () => expense,
                    );
                    allocations = repository.allocations(expense['id'] as int);
                  });
                },
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class ExpenseEditor extends ConsumerStatefulWidget {
  const ExpenseEditor(this.group, this.expense, this.allocations, {super.key});
  final GroupSnapshot group;
  final RecordRow? expense;
  final List<RecordRow>? allocations;
  @override
  ConsumerState<ExpenseEditor> createState() => _ExpenseEditorState();
}

class _ExpenseEditorState extends ConsumerState<ExpenseEditor> {
  late final title = TextEditingController(
    text: widget.expense?['title'] as String?,
  );
  late final amount = TextEditingController(
    text: groupMoneyDigits(widget.expense?['amount']?.toString() ?? '', ','),
  );
  late final original = {
    for (final row in widget.allocations ?? <RecordRow>[])
      row['member_id'] as int: row['input'] as int,
  };
  late final people = widget.group.members
      .where(
        (row) =>
            row['archived'] == 0 ||
            original.containsKey(row['id']) ||
            row['id'] == widget.expense?['payer'],
      )
      .toList();
  late final selected = widget.expense == null
      ? {for (final row in people) row['id'] as int}
      : original.keys.toSet();
  late int payer =
      widget.expense?['payer'] as int? ?? people.first['id'] as int;
  late int date = widget.expense?['created'] as int? ?? LedgerRepository.now();
  late SplitMethod method = SplitMethod.values.byName(
    widget.expense?['method'] as String? ?? 'equal',
  );
  final inputs = <(SplitMethod, int), TextEditingController>{};
  bool busy = false;

  TextEditingController input(int id) => inputs.putIfAbsent((method, id), () {
    final initial = widget.expense?['method'] == method.name
        ? original[id]
        : null;
    final value = initial == null
        ? ''
        : method == SplitMethod.percentages
        ? "${initial ~/ 100}.${(initial % 100).toString().padLeft(2, '0')}"
        : initial.toString();
    return TextEditingController(
      text: method == SplitMethod.amounts
          ? groupMoneyDigits(value, ',')
          : value,
    );
  });

  @override
  void dispose() {
    title.dispose();
    amount.dispose();
    for (final controller in inputs.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    setState(() => busy = true);
    final ok = await commit(context, ref, () async {
      final total = parseMoney(amount.text);
      if (total == null) throw const LedgerError('invalidAmount');
      final values = <int, int>{};
      for (final id in selected) {
        final text = method == SplitMethod.equal ? '1' : input(id).text;
        final value = switch (method) {
          SplitMethod.amounts => parseMoney(text),
          SplitMethod.percentages => parsePercentage(text),
          _ => int.tryParse(normalizeDigits(text.trim())),
        };
        if (value == null) {
          throw LedgerError(
            method == SplitMethod.amounts ? 'invalidAmount' : 'invalidWeight',
          );
        }
        values[id] = value;
      }
      await ref
          .read(repositoryProvider)
          .saveExpense(
            group: widget.group.id,
            id: widget.expense?['id'] as int?,
            title: title.text,
            amount: total,
            payer: payer,
            method: method,
            inputs: values,
            date: date,
          );
    });
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return Scaffold(
      appBar: AppBar(
        title: Text(s(widget.expense == null ? 'newExpense' : 'editExpense')),
      ),
      body: SafeArea(
        child: pageList([
          TextField(
            controller: title,
            maxLength: 120,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(labelText: s('title')),
          ),
          TextField(
            controller: amount,
            textDirection: TextDirection.ltr,
            inputFormatters: [MoneyInputFormatter(s.groupSeparator)],
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(labelText: s('amount')),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<int>(
            initialValue: payer,
            isExpanded: true,
            decoration: InputDecoration(labelText: s('payer')),
            items: [
              for (final row in people)
                DropdownMenuItem(
                  value: row['id'] as int,
                  child: Text(personName(s, widget.group, row['id'] as int)),
                ),
            ],
            onChanged: (value) => setState(() => payer = value!),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.calendar_month_outlined),
            label: Text(s.date(date)),
            onPressed: () async {
              final firstDate = DateTime(1900);
              final lastDate = DateTime(2200);
              final currentDate = DateTime.fromMillisecondsSinceEpoch(date);
              final picked = await showDatePicker(
                context: context,
                initialDate: currentDate.isBefore(firstDate)
                    ? firstDate
                    : currentDate.isAfter(lastDate)
                    ? lastDate
                    : currentDate,
                firstDate: firstDate,
                lastDate: lastDate,
                helpText: s('date'),
                calendarDelegate: s.isPersian
                    ? const PersianCalendarDelegate()
                    : const GregorianCalendarDelegate(),
              );
              if (picked != null && mounted) {
                setState(() => date = picked.millisecondsSinceEpoch);
              }
            },
          ),
          Section(s('participants')),
          DropdownButtonFormField<SplitMethod>(
            initialValue: method,
            isExpanded: true,
            decoration: InputDecoration(labelText: s('method')),
            items: [
              for (final value in SplitMethod.values)
                DropdownMenuItem(value: value, child: Text(s(value.name))),
            ],
            onChanged: (value) => setState(() => method = value!),
          ),
          const SizedBox(height: 10),
          for (final row in people) _participant(s, row['id'] as int),
          const SizedBox(height: 16),
          FilledButton(onPressed: busy ? null : save, child: Text(s('save'))),
        ]),
      ),
    );
  }

  Widget _participant(Strings s, int id) => Card(
    child: Column(
      children: [
        CheckboxListTile(
          title: Text(personName(s, widget.group, id)),
          value: selected.contains(id),
          onChanged: (enabled) {
            setState(() {
              if (enabled == true) {
                selected.add(id);
              } else {
                selected.remove(id);
              }
            });
          },
        ),
        if (selected.contains(id) && method != SplitMethod.equal)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: TextField(
              key: ValueKey((method, id)),
              controller: input(id),
              textDirection: TextDirection.ltr,
              inputFormatters: [
                if (method == SplitMethod.amounts)
                  MoneyInputFormatter(s.groupSeparator),
              ],
              keyboardType: TextInputType.numberWithOptions(
                decimal: method == SplitMethod.percentages,
              ),
              decoration: InputDecoration(
                labelText: s(switch (method) {
                  SplitMethod.amounts => 'amount',
                  SplitMethod.percentages => 'unitPercent',
                  _ => 'unitShares',
                }),
              ),
            ),
          ),
      ],
    ),
  );
}
