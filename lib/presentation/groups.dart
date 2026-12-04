import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../application/state.dart';
import '../data/repository.dart';
import '../localization/strings.dart';
import '../platform/gallery.dart';
import 'common.dart';
import 'expenses.dart';

class GroupsPage extends StatelessWidget {
  const GroupsPage({super.key});
  @override
  Widget build(BuildContext context) => LoadLedger((ledger) {
    final s = context.strings;
    return pageList([
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: FilledButton.icon(
          onPressed: () => editGroup(context),
          icon: const Icon(Icons.add),
          label: Text(s('newGroup')),
        ),
      ),
      const SizedBox(height: 16),
      if (ledger.groups.isEmpty)
        EmptyCard(s('emptyGroups'), Icons.groups_outlined),
      for (final group in ledger.groups) GroupTile(group),
    ]);
  });
}

class GroupTile extends StatelessWidget {
  const GroupTile(this.group, {super.key});
  final GroupSnapshot group;
  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final name = group.data['name'] as String;
    final description = group.data['description'] as String;
    return Card(
      child: ListTile(
        leading: GroupAvatar(
          icon: group.data['icon'] as int,
          photo: group.data['photo'] as String?,
        ),
        title: Text(name),
        subtitle: Text(
          description.isEmpty
              ? s.date(group.data['created'] as int)
              : description,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: BalanceAmount(group.personal),
        onTap: () => context.push('/groups/${group.id}'),
      ),
    );
  }
}

Future<void> editGroup(BuildContext context, [GroupSnapshot? group]) =>
    showDialog<void>(context: context, builder: (_) => _GroupEditor(group));

class _GroupEditor extends ConsumerStatefulWidget {
  const _GroupEditor(this.group);
  final GroupSnapshot? group;
  @override
  ConsumerState<_GroupEditor> createState() => _GroupEditorState();
}

class _GroupEditorState extends ConsumerState<_GroupEditor> {
  late final name = TextEditingController(
    text: widget.group?.data['name'] as String?,
  );
  late final description = TextEditingController(
    text: widget.group?.data['description'] as String?,
  );
  late int icon = widget.group?.data['icon'] as int? ?? 0;
  late String? photo = widget.group?.data['photo'] as String?;
  bool busy = false;

  Future<void> pickPhoto() async {
    setState(() => busy = true);
    try {
      final selected = await pickGalleryPhoto(maxBytes: 1000000);
      if (mounted && selected != null) setState(() => photo = selected);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    name.dispose();
    description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return AlertDialog(
      title: Text(s(widget.group == null ? 'newGroup' : 'editGroup')),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GroupAvatar(icon: icon, photo: photo, radius: 32),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              TextButton.icon(
                onPressed: busy ? null : pickPhoto,
                icon: const Icon(Icons.add_a_photo_outlined),
                label: Text(s('groupPhoto')),
              ),
              if (photo != null)
                TextButton(
                  onPressed: busy ? null : () => setState(() => photo = null),
                  child: Text(s('useGroupIcon')),
                ),
            ],
          ),
          TextField(
            controller: name,
            maxLength: 120,
            decoration: InputDecoration(labelText: s('name')),
          ),
          TextField(
            controller: description,
            maxLength: 500,
            decoration: InputDecoration(labelText: s('description')),
          ),
          DropdownButtonFormField<int>(
            initialValue: icon,
            isExpanded: true,
            decoration: InputDecoration(labelText: s('groupIcon')),
            items: [
              for (var i = 0; i < groupIcons.length; i++)
                DropdownMenuItem(
                  value: i,
                  child: Row(
                    children: [
                      Icon(groupIcons[i]),
                      const SizedBox(width: 8),
                      Text(s(groupKinds[i])),
                    ],
                  ),
                ),
            ],
            onChanged: (value) => setState(() => icon = value!),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: Text(s('cancel')),
        ),
        FilledButton(
          onPressed: busy
              ? null
              : () async {
                  setState(() => busy = true);
                  final ok = await commit(context, ref, () async {
                    await ref
                        .read(repositoryProvider)
                        .saveGroup(
                          widget.group?.id,
                          name.text,
                          description.text,
                          icon,
                          photo: photo,
                          updatePhoto: true,
                        );
                  });
                  if (!context.mounted) return;
                  if (ok) {
                    Navigator.pop(context);
                  } else {
                    setState(() => busy = false);
                  }
                },
          child: Text(s('save')),
        ),
      ],
    );
  }
}

class GroupPage extends ConsumerWidget {
  const GroupPage(this.id, {super.key});
  final int id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.strings;
    return LoadLedger((ledger) {
      final group = ledger.groups.where((item) => item.id == id).firstOrNull;
      if (group == null) return Center(child: Text(s('recordMissing')));
      String name(int id) => personName(s, group, id);
      return DefaultTabController(
        length: 4,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
              child: ListTile(
                leading: GroupAvatar(
                  icon: group.data['icon'] as int,
                  photo: group.data['photo'] as String?,
                ),
                title: Text(
                  group.data['name'] as String,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                subtitle: Text(group.data['description'] as String),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      onPressed: () => editGroup(context, group),
                      tooltip: s('editGroup'),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      tooltip: s('deleteGroup'),
                      color: Theme.of(context).colorScheme.error,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final confirmed = await _confirmGroupDeletion(
                          context,
                          group.data['name'] as String,
                        );
                        if (!confirmed || !context.mounted) return;
                        final container = ProviderScope.containerOf(
                          context,
                          listen: false,
                        );
                        try {
                          await container
                              .read(repositoryProvider)
                              .deleteGroup(id);
                          container.invalidate(ledgerProvider);
                          if (context.mounted) context.go('/groups');
                        } catch (error) {
                          if (context.mounted) showError(context, error);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
            TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                for (final key in [
                  'expenses',
                  'members',
                  'balances',
                  'history',
                ])
                  Tab(text: s(key)),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  pageList([
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FilledButton.icon(
                        onPressed: group.activeMembers.isEmpty
                            ? null
                            : () => openExpenseEditor(context, group),
                        icon: const Icon(Icons.add),
                        label: Text(s('newExpense')),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (group.activeMembers.isEmpty)
                      EmptyCard(s('noMembersForExpense'), Icons.person_add_alt),
                    if (group.expenses.isEmpty &&
                        group.activeMembers.isNotEmpty)
                      EmptyCard(
                        s('emptyExpenses'),
                        Icons.receipt_long_outlined,
                      ),
                    for (final row in group.expenses)
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.receipt_long_outlined),
                          title: Text(row['title'] as String),
                          subtitle: Text(
                            "${name(row['payer'] as int)} · ${s.date(row['created'] as int)}",
                          ),
                          trailing: Text(s.money(row['amount'] as int)),
                          onTap: () => openExpenseDetails(context, group, row),
                        ),
                      ),
                  ]),
                  pageList([
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () => _editMember(context, group),
                          icon: const Icon(Icons.person_add_alt),
                          label: Text(s('addMember')),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.error,
                            foregroundColor: Theme.of(
                              context,
                            ).colorScheme.onError,
                          ),
                          onPressed: group.activeMembers.isEmpty
                              ? null
                              : () => showDialog<void>(
                                  context: context,
                                  builder: (_) => _RemoveMembers(group),
                                ),
                          icon: const Icon(Icons.person_remove_outlined),
                          label: Text(s('removeMembers')),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (group.activeMembers.isEmpty)
                      EmptyCard(s('noActiveMembers'), Icons.groups_outlined),
                    for (final row in group.activeMembers)
                      Card(
                        child: ListTile(
                          leading: PhotoAvatar(
                            icon: row['self'] == 1
                                ? Icons.account_circle_outlined
                                : Icons.person_outline,
                            photo: row['photo'] as String?,
                          ),
                          title: Text(name(row['id'] as int)),
                          subtitle: row['self'] == 1 ? Text(s('you')) : null,
                          onTap: () =>
                              _editMember(context, group, row['id'] as int),
                        ),
                      ),
                  ]),
                  pageList([
                    Section(s('balances')),
                    for (final balance in group.balances.entries)
                      Card(
                        child: ListTile(
                          title: Text(name(balance.key)),
                          subtitle: Text(
                            s(
                              balance.value > 0
                                  ? 'creditor'
                                  : balance.value < 0
                                  ? 'debtor'
                                  : 'settledBalance',
                            ),
                          ),
                          trailing: BalanceAmount(balance.value),
                          leading: Icon(
                            balance.value > 0
                                ? Icons.south_west
                                : balance.value < 0
                                ? Icons.north_east
                                : Icons.check,
                            color: balanceColor(context, balance.value),
                          ),
                        ),
                      ),
                    Section(s('pending')),
                    if (group.suggestions.isEmpty)
                      EmptyCard(
                        s('emptySettlements'),
                        Icons.check_circle_outline,
                      ),
                    for (final transfer in group.suggestions)
                      _SettlementCard(
                        sender: name(transfer.from),
                        recipient: name(transfer.to),
                        amount: transfer.amount,
                        action: FilledButton.tonal(
                          onPressed: () async {
                            if (!await confirm(
                                  context,
                                  'confirmSettlement',
                                  'recordSettlement',
                                ) ||
                                !context.mounted) {
                              return;
                            }
                            await commit(
                              context,
                              ref,
                              () => ref
                                  .read(repositoryProvider)
                                  .settle(group.id, transfer),
                            );
                          },
                          child: Text(s('settleAction')),
                        ),
                      ),
                  ]),
                  pageList([
                    if (group.settlements.isEmpty)
                      EmptyCard(s('emptyHistory'), Icons.history),
                    for (final payment in group.settlements)
                      _SettlementCard(
                        sender: name(payment['sender'] as int),
                        recipient: name(payment['recipient'] as int),
                        amount: payment['amount'] as int,
                        date: s.date(payment['created'] as int),
                        action: IconButton(
                          tooltip: s('delete'),
                          color: Theme.of(context).colorScheme.error,
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            if (!await confirm(
                                  context,
                                  'confirmDelete',
                                  'delete',
                                ) ||
                                !context.mounted) {
                              return;
                            }
                            await commit(
                              context,
                              ref,
                              () => ref
                                  .read(repositoryProvider)
                                  .deleteSettlement(
                                    group.id,
                                    payment['id'] as int,
                                  ),
                            );
                          },
                        ),
                      ),
                  ]),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

Future<bool> _confirmGroupDeletion(
  BuildContext context,
  String groupName,
) async {
  final s = context.strings;
  var acknowledged = false;
  return await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setState) {
            final colors = Theme.of(context).colorScheme;
            return AlertDialog(
              title: Text(s('deleteGroup')),
              icon: Icon(Icons.warning_amber_rounded, color: colors.error),
              scrollable: true,
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Text(
                    groupName,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(s('deleteGroupWarning')),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(s('acknowledgeGroupDeletion')),
                    value: acknowledged,
                    onChanged: (value) =>
                        setState(() => acknowledged = value == true),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(s('cancel')),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.error,
                    foregroundColor: colors.onError,
                  ),
                  onPressed: acknowledged
                      ? () => Navigator.pop(context, true)
                      : null,
                  child: Text(s('confirmGroupDeletion')),
                ),
              ],
            );
          },
        ),
      ) ??
      false;
}

class _SettlementCard extends StatelessWidget {
  const _SettlementCard({
    required this.sender,
    required this.recipient,
    required this.amount,
    required this.action,
    this.date,
  });
  final String sender, recipient;
  final int amount;
  final Widget action;
  final String? date;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          spacing: 9,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final role in [
              (s('settlementSender'), sender, -1, Icons.north_east),
              (s('settlementRecipient'), recipient, 1, Icons.south_west),
            ])
              Row(
                spacing: 8,
                children: [
                  Icon(
                    role.$4,
                    size: 19,
                    color: balanceColor(context, role.$3),
                  ),
                  Expanded(
                    child: Text(
                      s.settlementPerson(role.$1, role.$2),
                      style: TextStyle(
                        color: balanceColor(context, role.$3),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            const Divider(height: 1),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  spacing: 3,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.money(amount),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (date != null)
                      Text(
                        date!,
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                  ],
                ),
                action,
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RemoveMembers extends ConsumerStatefulWidget {
  const _RemoveMembers(this.group);
  final GroupSnapshot group;

  @override
  ConsumerState<_RemoveMembers> createState() => _RemoveMembersState();
}

class _RemoveMembersState extends ConsumerState<_RemoveMembers> {
  final selected = <int>{};
  bool busy = false;

  Future<void> remove() async {
    setState(() => busy = true);
    final repository = ref.read(repositoryProvider);
    final saved = await commit(
      context,
      ref,
      () => repository.removeMembers(widget.group.id, selected),
    );
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(s('removeMembers')),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s('removeMembersNote')),
          for (final member in widget.group.activeMembers)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(personName(s, widget.group, member['id'] as int)),
              value: selected.contains(member['id']),
              onChanged: busy
                  ? null
                  : (checked) {
                      final id = member['id'] as int;
                      setState(() {
                        if (checked == true) {
                          selected.add(id);
                        } else {
                          selected.remove(id);
                        }
                      });
                    },
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: Text(s('cancel')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: colors.error,
            foregroundColor: colors.onError,
          ),
          onPressed: busy || selected.isEmpty ? null : remove,
          child: Text(s('confirmRemoveMembers')),
        ),
      ],
    );
  }
}

Future<void> _editMember(
  BuildContext context,
  GroupSnapshot group, [
  int? member,
]) => showDialog<void>(
  context: context,
  builder: (_) => _MemberEditor(group, member),
);

class _MemberEditor extends ConsumerStatefulWidget {
  const _MemberEditor(this.group, this.id);
  final GroupSnapshot group;
  final int? id;
  @override
  ConsumerState<_MemberEditor> createState() => _MemberEditorState();
}

class _MemberEditorState extends ConsumerState<_MemberEditor> {
  late final row = widget.id == null ? null : widget.group.person(widget.id!);
  late final name = TextEditingController(
    text: row?['name'] == '\u2022' ? '' : row?['name'] as String?,
  );
  late String? photo = row?['photo'] as String?;
  int? savedId;
  bool photoChanged = false;
  bool busy = false;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> pickPhoto() async {
    setState(() => busy = true);
    try {
      final picked = await pickGalleryPhoto(maxBytes: 1000000);
      if (mounted && picked != null) {
        setState(() {
          photo = picked;
          photoChanged = true;
        });
      }
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> chooseMember() async {
    final chosen = await showDialog<RecordRow>(
      context: context,
      builder: (_) => _SavedMembersDialog(widget.group),
    );
    if (!mounted || chosen == null) return;
    setState(() {
      savedId = chosen['id'] as int;
      name.text = chosen['name'] as String;
      photo = chosen['photo'] as String?;
      photoChanged = false;
    });
  }

  Future<void> save() async {
    setState(() => busy = true);
    final repository = ref.read(repositoryProvider);
    final ok = await commit(
      context,
      ref,
      () => repository.saveMember(
        widget.group.id,
        widget.id,
        name.text,
        savedId: savedId,
        photo: photo,
        updatePhoto: photoChanged,
      ),
    );
    if (!mounted) return;
    if (ok) {
      ref.invalidate(savedMembersProvider);
      Navigator.pop(context);
    } else {
      setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return AlertDialog(
      title: Text(s(widget.id == null ? 'addMember' : 'member')),
      scrollable: true,
      content: Column(
        spacing: 10,
        mainAxisSize: MainAxisSize.min,
        children: [
          PhotoAvatar(icon: Icons.person_outline, photo: photo, radius: 28),
          if (widget.id == null)
            OutlinedButton.icon(
              onPressed: busy ? null : chooseMember,
              icon: const Icon(Icons.contacts_outlined),
              label: Text(s('savedMembers')),
            ),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              TextButton(
                onPressed: busy ? null : pickPhoto,
                child: Text(s('memberPhoto')),
              ),
              if (photo != null)
                TextButton(
                  onPressed: busy
                      ? null
                      : () => setState(() {
                          photo = null;
                          photoChanged = true;
                        }),
                  child: Text(s('removePhoto')),
                ),
            ],
          ),
          TextField(
            controller: name,
            autofocus: widget.id == null,
            maxLength: 120,
            onChanged: (_) => savedId = null,
            decoration: InputDecoration(labelText: s('name')),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: Text(s('cancel')),
        ),
        FilledButton(onPressed: busy ? null : save, child: Text(s('save'))),
      ],
    );
  }
}

class _SavedMembersDialog extends ConsumerStatefulWidget {
  const _SavedMembersDialog(this.group);
  final GroupSnapshot group;

  @override
  ConsumerState<_SavedMembersDialog> createState() =>
      _SavedMembersDialogState();
}

class _SavedMembersDialogState extends ConsumerState<_SavedMembersDialog> {
  bool busy = false;

  Future<void> change(Future<void> Function(LedgerRepository) action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action(ref.read(repositoryProvider));
      if (!mounted) return;
      ref.invalidate(savedMembersProvider);
      ref.invalidate(ledgerProvider);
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
    final active = widget.group.activeMembers
        .map((row) => row['saved_id'])
        .toSet();
    return AlertDialog(
      title: Text(s('savedMembers')),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: ref
            .watch(savedMembersProvider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Text(s('error')),
              data: (rows) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s('savedMembersNote')),
                  if (rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(s('noSavedMembers')),
                    ),
                  for (final row in rows)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: PhotoAvatar(
                        icon: Icons.person_outline,
                        photo: row['photo'] as String?,
                      ),
                      title: Text(row['name'] as String),
                      subtitle: active.contains(row['id'])
                          ? Text(s('memberAlreadyInGroup'))
                          : null,
                      onTap: busy || active.contains(row['id'])
                          ? null
                          : () => Navigator.pop(context, row),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: s('memberPhoto'),
                            onPressed: busy
                                ? null
                                : () => change((repository) async {
                                    final photo = await pickGalleryPhoto(
                                      maxBytes: 1000000,
                                    );
                                    if (photo != null) {
                                      await repository.setSavedMemberPhoto(
                                        row['id'] as int,
                                        photo,
                                      );
                                    }
                                  }),
                            icon: const Icon(Icons.add_a_photo_outlined),
                          ),
                          IconButton(
                            tooltip: s('deleteSavedMember'),
                            color: colors.error,
                            onPressed: busy
                                ? null
                                : () => change(
                                    (repository) => repository
                                        .deleteSavedMember(row['id'] as int),
                                  ),
                            icon: const Icon(Icons.person_remove_outlined),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: Text(s('cancel')),
        ),
      ],
    );
  }
}
