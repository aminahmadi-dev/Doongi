import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/state.dart';
import '../domain/ledger.dart';
import '../localization/strings.dart';

const groupIcons = [
  Icons.flight_takeoff,
  Icons.home_outlined,
  Icons.groups_outlined,
  Icons.family_restroom,
  Icons.restaurant,
  Icons.event_outlined,
];
const groupKinds = ['trip', 'house', 'friends', 'family', 'meal', 'event'];

String personName(Strings s, GroupSnapshot group, int id) {
  final row = group.person(id);
  if (row == null) return s('recordMissing');
  final name = row['self'] == 1 && row['name'] == '\u2022'
      ? s('you')
      : row['name'] as String;
  return s.memberName(name, removed: row['archived'] == 1);
}

Color balanceColor(BuildContext context, int balance) {
  final theme = Theme.of(context);
  final dark = theme.brightness == Brightness.dark;
  if (balance > 0) {
    return dark ? const Color(0xff75e5a6) : const Color(0xff147547);
  }
  if (balance < 0) {
    return dark ? const Color(0xffffa6ac) : const Color(0xffad2535);
  }
  return theme.colorScheme.onSurfaceVariant;
}

class BalanceAmount extends StatelessWidget {
  const BalanceAmount(this.amount, {super.key});
  final int amount;

  @override
  Widget build(BuildContext context) => Text(
    context.strings.money(amount),
    style: TextStyle(
      color: balanceColor(context, amount),
      fontWeight: FontWeight.w700,
    ),
  );
}

class GroupAvatar extends StatelessWidget {
  const GroupAvatar({required this.icon, this.photo, this.radius, super.key});
  final int icon;
  final String? photo;
  final double? radius;

  @override
  Widget build(BuildContext context) =>
      PhotoAvatar(icon: groupIcons[icon], photo: photo, radius: radius);
}

class PhotoAvatar extends StatelessWidget {
  const PhotoAvatar({required this.icon, this.photo, this.radius, super.key});
  final IconData icon;
  final String? photo;
  final double? radius;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: radius,
    child: photo == null
        ? Icon(icon)
        : ClipOval(
            child: SizedBox.expand(
              child: Image.memory(
                base64Decode(photo!),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Icon(icon),
              ),
            ),
          ),
  );
}

void showError(BuildContext context, Object error) {
  final key = error is LedgerError ? error.key : 'error';
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(context.strings(key))));
}

Future<bool> commit(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function() action,
) async {
  try {
    await action();
    ref.invalidate(ledgerProvider);
    return true;
  } catch (error) {
    if (context.mounted) showError(context, error);
    return false;
  }
}

Future<bool> confirm(
  BuildContext context,
  String message,
  String action,
) async {
  final s = context.strings;
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(s(action)),
          content: Text(s(message)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(s('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(s(action)),
            ),
          ],
        ),
      ) ??
      false;
}

Widget pageList(List<Widget> children) => Align(
  alignment: Alignment.topCenter,
  child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 760),
    child: ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 104),
      children: children,
    ),
  ),
);

class Section extends StatelessWidget {
  const Section(this.title, {super.key});
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(top: 24, bottom: 10, start: 2),
    child: Text(
      title,
      style: Theme.of(
        context,
      ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    ),
  );
}

class EmptyCard extends StatelessWidget {
  const EmptyCard(this.text, this.icon, {super.key});
  final String text;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Row(
        children: [
          Icon(icon),
          const SizedBox(width: 14),
          Expanded(child: Text(text)),
        ],
      ),
    ),
  );
}

class LoadLedger extends ConsumerWidget {
  const LoadLedger(this.builder, {super.key});
  final Widget Function(LedgerSnapshot) builder;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(ledgerProvider)
      .when(
        data: builder,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  context.strings('ledgerLoadError'),
                  textAlign: TextAlign.center,
                ),
                if (error is PlatformException && error.code.startsWith('DB-'))
                  Text(error.code, textDirection: TextDirection.ltr),
                if (error is MissingPluginException)
                  const Text('DB-channel', textDirection: TextDirection.ltr),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => ref.invalidate(repositoryProvider),
                  icon: const Icon(Icons.refresh),
                  label: Text(context.strings('retry')),
                ),
              ],
            ),
          ),
        ),
      );
}
