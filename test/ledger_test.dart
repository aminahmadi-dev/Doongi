import 'package:flutter_test/flutter_test.dart';

import 'package:doongi/domain/ledger.dart';

void main() {
  test('equal split preserves totals and resolves ties by member ID', () {
    expect(splitExpense(10, SplitMethod.equal, {4: 1, 2: 1, 8: 1}), {
      2: 4,
      4: 3,
      8: 3,
    });
    expect(splitExpense(1, SplitMethod.equal, {5: 1, 3: 1}), {3: 1, 5: 0});
  });
  test(
    'manual amounts must match exactly and may include an explicit zero',
    () {
      expect(splitExpense(300, SplitMethod.amounts, {1: 0, 2: 125, 3: 175}), {
        1: 0,
        2: 125,
        3: 175,
      });
      expect(
        () => splitExpense(300, SplitMethod.amounts, {1: 301, 2: -1}),
        throwsA(isA<LedgerError>()),
      );
      expect(
        () => splitExpense(300, SplitMethod.amounts, {1: 299}),
        throwsA(isA<LedgerError>()),
      );
    },
  );
  test('percentage basis points accept Persian and Arabic digits', () {
    expect(parsePercentage('۳۳٫۳۳'), 3333);
    expect(parsePercentage('٦٦٫٦٧'), 6667);
    expect(parsePercentage('۱۰۰٫۰۱'), isNull);
    expect(parsePercentage('1.001'), isNull);
    expect(splitExpense(100, SplitMethod.percentages, {1: 3333, 2: 6667}), {
      1: 33,
      2: 67,
    });
    expect(
      () => splitExpense(10, SplitMethod.percentages, {1: 9999}),
      throwsA(isA<LedgerError>()),
    );
  });
  test('share weights preserve precision with large amounts', () {
    expect(
      splitExpense(maxMoney, SplitMethod.shares, {1: 1000000, 2: 500000}),
      {1: 666666666667, 2: 333333333333},
    );
    expect(
      () => splitExpense(9, SplitMethod.shares, {1: 0, 2: 1}),
      throwsA(isA<LedgerError>()),
    );
  });
  test('excluded participants receive no allocation', () {
    expect(splitExpense(11, SplitMethod.equal, {2: 1, 5: 1}), {2: 6, 5: 5});
    expect(
      () => splitExpense(5, SplitMethod.equal, {}),
      throwsA(isA<LedgerError>()),
    );
    expect(
      () => splitExpense(0, SplitMethod.equal, {1: 1}),
      throwsA(isA<LedgerError>()),
    );
  });
  test(
    'suggestions settle all balances without routing through zero-balance members',
    () {
      final balances = {1: -55, 2: 20, 3: 35, 4: 0, 5: -8, 6: 8};
      final transfers = suggestTransfers(balances);
      expect(transfers.length, lessThan(balances.length));
      for (final transfer in transfers) {
        expect(transfer.amount, greaterThan(0));
        expect(transfer.from, isNot(4));
        expect(transfer.to, isNot(4));
        balances.update(transfer.from, (amount) => amount + transfer.amount);
        balances.update(transfer.to, (amount) => amount - transfer.amount);
      }
      expect(balances.values, everyElement(0));
      expect(suggestTransfers(balances), isEmpty);
      expect(
        () => suggestTransfers({1: -5, 2: 4}),
        throwsA(isA<LedgerError>()),
      );
    },
  );
}
