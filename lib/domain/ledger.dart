enum SplitMethod { equal, amounts, percentages, shares }

const maxMoney = 1000000000000;
const freeGroupLimit = 2;
const freeMemberLimit = 5;
const defaultReminderMinute = 19 * 60;

int? parseMoney(String text) =>
    int.tryParse(normalizeDigits(text).replaceAll(RegExp(r'[,٬\s]'), ''));

Map<int, int> splitExpense(
  int total,
  SplitMethod method,
  Map<int, int> inputs,
) {
  if (total < 1 || total > maxMoney) throw const LedgerError('invalidAmount');
  if (inputs.isEmpty) throw const LedgerError('participantsRequired');
  if (method == SplitMethod.amounts) {
    if (inputs.values.any((v) => v < 0 || v > total) ||
        inputs.values.fold<int>(0, (a, b) => a + b) != total) {
      throw const LedgerError('amountMismatch');
    }
    return Map.of(inputs);
  }
  final weights = {
    for (final entry in inputs.entries)
      entry.key: method == SplitMethod.equal ? 1 : entry.value,
  };
  if (weights.values.any((w) => w <= 0 || w > 1000000)) {
    throw const LedgerError('invalidWeight');
  }
  final sum = weights.values.fold<int>(0, (a, b) => a + b);
  if (method == SplitMethod.percentages && sum != 10000) {
    throw const LedgerError('percentageMismatch');
  }
  final divisor = BigInt.from(sum);
  final result = <int, int>{};
  final remainders = <(int, BigInt)>[];
  for (final entry in weights.entries) {
    final product = BigInt.from(total) * BigInt.from(entry.value);
    result[entry.key] = (product ~/ divisor).toInt();
    remainders.add((entry.key, product % divisor));
  }
  remainders.sort((a, b) {
    final byRemainder = b.$2.compareTo(a.$2);
    return byRemainder == 0 ? a.$1.compareTo(b.$1) : byRemainder;
  });
  final outstanding = total - result.values.fold<int>(0, (a, b) => a + b);
  for (final item in remainders.take(outstanding)) {
    result.update(item.$1, (amount) => amount + 1);
  }
  return result;
}

class LedgerError implements Exception {
  const LedgerError(this.key);
  final String key;
}

typedef Transfer = ({int from, int to, int amount});

List<Transfer> suggestTransfers(Map<int, int> balances) {
  if (balances.values.fold<int>(0, (sum, amount) => sum + amount) != 0) {
    throw const LedgerError('unbalanced');
  }
  final pending = Map.of(balances);
  final transfers = <Transfer>[];
  while (pending.values.any((amount) => amount < 0)) {
    final entries = pending.entries.toList()
      ..sort((a, b) {
        final byAmount = a.value.compareTo(b.value);
        return byAmount == 0 ? a.key.compareTo(b.key) : byAmount;
      });
    final debtor = entries.first;
    final creditor = entries.last;
    final amount = -debtor.value < creditor.value
        ? -debtor.value
        : creditor.value;
    transfers.add((from: debtor.key, to: creditor.key, amount: amount));
    pending[debtor.key] = debtor.value + amount;
    pending[creditor.key] = creditor.value - amount;
  }
  return transfers;
}

String normalizeDigits(String text) {
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  return text.split('').map((char) {
    final index = persian.indexOf(char);
    if (index >= 0) return '$index';
    final arabicIndex = arabic.indexOf(char);
    return arabicIndex >= 0
        ? '$arabicIndex'
        : char == '٫'
        ? '.'
        : char;
  }).join();
}

int? parsePercentage(String text) {
  final value = normalizeDigits(text.trim());
  if (!RegExp(r'^\d{1,3}(\.\d{1,2})?$').hasMatch(value)) return null;
  final parts = value.split('.');
  final basisPoints =
      int.parse(parts.first) * 100 +
      (parts.length == 2 ? int.parse(parts.last.padRight(2, '0')) : 0);
  return basisPoints <= 10000 ? basisPoints : null;
}
