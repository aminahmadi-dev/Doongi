import 'package:flutter/services.dart';

final _digit = RegExp(r'[0-9۰-۹٠-٩]');
final _moneyInput = RegExp(r'^[0-9۰-۹٠-٩,٬\s]*$');

String groupMoneyDigits(String digits, String separator) {
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(separator);
    grouped.write(digits[i]);
  }
  return grouped.toString();
}

class MoneyInputFormatter extends TextInputFormatter {
  const MoneyInputFormatter(this.separator);
  final String separator;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (!newValue.composing.isCollapsed) return newValue;
    if (!_moneyInput.hasMatch(newValue.text)) return oldValue;
    final digits = _digit
        .allMatches(newValue.text)
        .map((match) => match[0]!)
        .join();
    final formatted = groupMoneyDigits(digits, separator);
    final inputOffset = newValue.selection.end
        .clamp(0, newValue.text.length)
        .toInt();
    final digitsBefore = _digit
        .allMatches(newValue.text.substring(0, inputOffset))
        .length;
    var offset = 0;
    var seen = 0;
    while (offset < formatted.length && seen < digitsBefore) {
      if (_digit.hasMatch(formatted[offset])) seen++;
      offset++;
    }
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
