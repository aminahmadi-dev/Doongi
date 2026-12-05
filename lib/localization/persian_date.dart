import 'package:intl/intl.dart';
import 'package:shamsi_date/shamsi_date.dart';

String persianDigits(String value) => value.replaceAllMapped(
  RegExp(r'[0-9]'),
  (digit) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(digit[0]!)],
);

String formatPersianDate(DateTime date, {bool compact = false}) {
  try {
    final jalali = Jalali.fromDateTime(date);
    return compact ? compactJalaliDate(jalali) : fullJalaliDate(jalali);
  } on DateException {
    // Retain a readable date for backups outside the conversion library's range.
    return DateFormat(compact ? 'yyyy/MM/dd' : 'y MMM d', 'fa').format(date);
  }
}

String fullJalaliDate(Jalali date) =>
    '${persianDigits('${date.day}')} ${date.formatter.mN} ${persianDigits('${date.year}')}';

String compactJalaliDate(Jalali date) => persianDigits(
  '${date.year.toString().padLeft(4, '0')}/'
  '${date.month.toString().padLeft(2, '0')}/'
  '${date.day.toString().padLeft(2, '0')}',
);
