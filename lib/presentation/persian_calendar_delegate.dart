import 'package:material_ui/material_ui.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../domain/ledger.dart';
import '../localization/persian_date.dart';

class PersianCalendarDelegate extends CalendarDelegate<DateTime> {
  const PersianCalendarDelegate();

  @override
  DateTime now() => dateOnly(DateTime.now());

  @override
  DateTime dateOnly(DateTime date) {
    final gregorian = _PickerDate.gregorianOf(date);
    return _PickerDate(DateUtils.dateOnly(gregorian));
  }

  @override
  int monthDelta(DateTime startDate, DateTime endDate) =>
      (endDate.year - startDate.year) * 12 + endDate.month - startDate.month;

  @override
  DateTime addMonthsToMonthDate(DateTime monthDate, int monthsToAdd) =>
      _PickerDate.fromJalali(
        Jalali(monthDate.year, monthDate.month).addMonths(monthsToAdd),
      );

  @override
  DateTime addDaysToDate(DateTime date, int days) =>
      _PickerDate.fromJalali(_PickerDate.jalaliOf(date).addDays(days));

  @override
  int firstDayOffset(
    int year,
    int month,
    MaterialLocalizations localizations,
  ) => (getMonth(year, month).weekday - localizations.firstDayOfWeekIndex) % 7;

  @override
  int getDaysInMonth(int year, int month) => Jalali(year, month).monthLength;

  @override
  DateTime getMonth(int year, int month) => getDay(year, month, 1);

  @override
  DateTime getDay(int year, int month, int day) =>
      _PickerDate.fromJalali(Jalali(year, month, day));

  @override
  String formatMonthYear(DateTime date, MaterialLocalizations localizations) {
    final jalali = _PickerDate.jalaliOf(date);
    return '${jalali.formatter.mN} ${formatYear(jalali.year, localizations)}';
  }

  @override
  String formatYear(int year, MaterialLocalizations localizations) =>
      persianDigits('$year');

  @override
  String formatMediumDate(DateTime date, MaterialLocalizations localizations) =>
      formatFullDate(date, localizations);

  @override
  String formatShortMonthDay(
    DateTime date,
    MaterialLocalizations localizations,
  ) {
    final jalali = _PickerDate.jalaliOf(date);
    return '${persianDigits('${jalali.day}')} ${jalali.formatter.mN}';
  }

  @override
  String formatShortDate(DateTime date, MaterialLocalizations localizations) =>
      fullJalaliDate(_PickerDate.jalaliOf(date));

  @override
  String formatFullDate(DateTime date, MaterialLocalizations localizations) {
    final jalali = _PickerDate.jalaliOf(date);
    return '${jalali.formatter.wN}، ${fullJalaliDate(jalali)}';
  }

  @override
  String formatCompactDate(
    DateTime date,
    MaterialLocalizations localizations,
  ) => compactJalaliDate(_PickerDate.jalaliOf(date));

  @override
  DateTime? parseCompactDate(
    String? input,
    MaterialLocalizations localizations,
  ) {
    final date = RegExp(
      r'^(\d{4})/(\d{1,2})/(\d{1,2})$',
    ).firstMatch(normalizeDigits(input?.trim() ?? ''));
    if (date == null) return null;
    try {
      return getDay(
        int.parse(date[1]!),
        int.parse(date[2]!),
        int.parse(date[3]!),
      );
    } on DateException {
      return null;
    }
  }

  @override
  String dateHelpText(MaterialLocalizations localizations) => '۱۴۰۵/۰۱/۰۱';
}

/// Material uses the date fields to lay out its calendar grid. The underlying
/// instant is still a regular DateTime so expense storage and ordering agree.
class _PickerDate implements DateTime {
  _PickerDate(this.gregorian) : jalali = Jalali.fromDateTime(gregorian);
  _PickerDate.fromJalali(this.jalali) : gregorian = jalali.toDateTime();

  final DateTime gregorian;
  final Jalali jalali;

  static DateTime gregorianOf(DateTime date) =>
      date is _PickerDate ? date.gregorian : date;

  static Jalali jalaliOf(DateTime date) =>
      date is _PickerDate ? date.jalali : Jalali.fromDateTime(date);

  @override
  int get year => jalali.year;
  @override
  int get month => jalali.month;
  @override
  int get day => jalali.day;
  @override
  int get weekday => gregorian.weekday;
  @override
  int get hour => gregorian.hour;
  @override
  int get minute => gregorian.minute;
  @override
  int get second => gregorian.second;
  @override
  int get millisecond => gregorian.millisecond;
  @override
  int get microsecond => gregorian.microsecond;
  @override
  int get millisecondsSinceEpoch => gregorian.millisecondsSinceEpoch;
  @override
  int get microsecondsSinceEpoch => gregorian.microsecondsSinceEpoch;
  @override
  bool get isUtc => gregorian.isUtc;
  @override
  String get timeZoneName => gregorian.timeZoneName;
  @override
  Duration get timeZoneOffset => gregorian.timeZoneOffset;

  @override
  DateTime toLocal() => _PickerDate(gregorian.toLocal());
  @override
  DateTime toUtc() => _PickerDate(gregorian.toUtc());
  @override
  DateTime add(Duration duration) => _PickerDate(gregorian.add(duration));
  @override
  DateTime subtract(Duration duration) =>
      _PickerDate(gregorian.subtract(duration));
  @override
  Duration difference(DateTime other) =>
      gregorian.difference(gregorianOf(other));
  @override
  int compareTo(DateTime other) => gregorian.compareTo(gregorianOf(other));
  @override
  bool isBefore(DateTime other) => gregorian.isBefore(gregorianOf(other));
  @override
  bool isAfter(DateTime other) => gregorian.isAfter(gregorianOf(other));
  @override
  bool isAtSameMomentAs(DateTime other) =>
      gregorian.isAtSameMomentAs(gregorianOf(other));
  @override
  String toIso8601String() => gregorian.toIso8601String();
  @override
  String toString() => gregorian.toString();
  @override
  bool operator ==(Object other) =>
      other is _PickerDate && other.gregorian == gregorian;
  @override
  int get hashCode => gregorian.hashCode;
}
