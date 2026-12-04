import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

class Strings {
  const Strings(this.locale);
  final Locale locale;

  static const defaultLanguage = 'fa';
  static const supported = [Locale('en'), Locale(defaultLanguage)];
  static const delegate = _StringsDelegate();

  static Strings of(BuildContext context) =>
      Localizations.of<Strings>(context, Strings)!;

  String call(String key) {
    final pair = _text[key];
    assert(pair != null, 'Missing translation: $key');
    return locale.languageCode == 'fa' ? pair!.$2 : pair!.$1;
  }

  String get groupSeparator => locale.languageCode == 'fa' ? '٬' : ',';

  String memberName(String name, {required bool removed}) =>
      removed ? "$name (${call('removedMember')})" : name;

  String clock(int minute) => DateFormat(
    'HH:mm',
    locale.languageCode,
  ).format(DateTime(2000, 1, 1, minute ~/ 60, minute % 60));

  String settlementPerson(String role, String name) => '$role · $name';

  String number(int amount) =>
      NumberFormat.decimalPattern(locale.languageCode).format(amount);
  String money(int amount) {
    final value = number(amount);
    final unit = call('toman');
    return '$value $unit';
  }

  String date(int timestamp) => DateFormat.yMMMd(
    locale.languageCode,
  ).format(DateTime.fromMillisecondsSinceEpoch(timestamp));

  static const _text = <String, (String, String)>{
    'app': ("Doongi", "دونگی"),
    'forLeila': (
      "I made this app just for my love, Leila. Nobody else gets to use it. My heart made the rules!",
      "این نرم‌افزار فقط برای استفادهٔ شخصیِ عشقم لیلا ساخته شده و بقیه حق استفاده ندارن. این قانون رو خودِ قلبم تصویب کرده!",
    ),
    'deleteGroup': ("Delete group", "حذف گروه"),
    'deleteGroupWarning': (
      "This permanently deletes this group, its members, expenses, balances and settlement history from this device.",
      "این گروه و اعضا، هزینه‌ها، مانده‌حساب‌ها و تاریخچهٔ تسویهٔ آن برای همیشه از این دستگاه حذف می‌شوند.",
    ),
    'acknowledgeGroupDeletion': (
      "I understand this deletion cannot be undone.",
      "می‌دانم که این حذف قابل بازگشت نیست.",
    ),
    'confirmGroupDeletion': ("Delete permanently", "حذف برای همیشه"),
    'expenseReminderDetail': (
      "A daily prompt to log any shared expenses you paid.",
      "هر روز یادآوری می‌کند هزینه‌های مشترکی را که پرداخت کرده‌اید ثبت کنید.",
    ),
    'settlementReminderDetail': (
      "A daily prompt to review who owes whom and record any payments you made.",
      "هر روز یادآوری می‌کند طلب‌ها و بدهی‌ها را بررسی کنید و پرداخت‌های انجام‌شده را ثبت کنید.",
    ),
    'expenseReminderTime': ("Expense reminder time", "ساعت یادآوری ثبت هزینه"),
    'settlementReminderTime': (
      "Settlement reminder time",
      "ساعت یادآوری تسویه",
    ),
    'exportJson': ("Share JSON report", "اشتراک‌گذاری گزارش JSON"),
    'selectReportGroups': ("Groups in this report", "گروه‌های گزارش"),
    'selectReportGroupsNote': (
      "Choose one or more groups to include in the preview and exports.",
      "یک یا چند گروه را انتخاب کنید تا فقط اطلاعات همان گروه‌ها در پیش‌نمایش و فایل خروجی بیاید.",
    ),
    'selectAllGroups': ("Select all groups", "انتخاب همهٔ گروه‌ها"),
    'settlementSender': ("Payer", "پرداخت‌کننده"),
    'settlementRecipient': ("Recipient", "دریافت‌کننده"),
    'settleAction': ("Tap to settle", "برای تسویه کلیک کنید"),
    'savedMembers': ("Member history", "تاریخچهٔ اعضا"),
    'savedMembersNote': (
      "Tap a name to use it in this group. Use the photo and remove buttons to manage the saved entry.",
      "برای استفاده در این گروه روی نام بزنید. با دکمه‌های کنار نام، عکس را انتخاب کنید یا فرد را از تاریخچه بردارید.",
    ),
    'noSavedMembers': (
      "Members you add will appear here.",
      "اعضایی که اضافه کنید اینجا نمایش داده می‌شوند.",
    ),
    'memberPhoto': ("Choose member photo", "انتخاب عکس عضو"),
    'memberAlreadyInGroup': (
      "Already in this group",
      "این فرد عضو همین گروه است",
    ),
    'deleteSavedMember': ("Remove from member history", "حذف از تاریخچهٔ اعضا"),
    'guideMemberHistory': (
      "Reuse a saved member",
      "از عضو ذخیره‌شده دوباره استفاده کنید",
    ),
    'guideMemberHistoryBody': (
      "In Add member, open Member history. Pick a name for a new group or give that person a photo. Removing a saved name keeps the member and their balances in existing groups.",
      "از «افزودن عضو» وارد «تاریخچهٔ اعضا» شوید. برای استفاده در گروه بعدی روی نام بزنید یا با دکمهٔ دوربین برای فرد عکس بگذارید. حذف از تاریخچه، عضویت و ماندهٔ گروه‌های قبلی را حفظ می‌کند.",
    ),
    'guideSettlementHistory': (
      "Review a past settlement",
      "تسویه‌های قبلی را بررسی کنید",
    ),
    'guideSettlementHistoryBody': (
      "Open Settlement history inside the group. Each entry shows the payer, recipient, date and amount. Tap delete if you need to remove an incorrect settlement.",
      "در گروه به تب «تاریخچهٔ تسویه» بروید. هر ردیف پرداخت‌کننده، دریافت‌کننده، مبلغ و تاریخ را نشان می‌دهد. برای برداشتن یک تسویهٔ اشتباهی، دکمهٔ حذف همان ردیف را بزنید.",
    ),
    'guideReminders': (
      "Choose reminder times",
      "ساعت یادآوری‌ها را تنظیم کنید",
    ),
    'guideRemindersBody': (
      "In Settings, turn on expense logging or settlement review. Tap the corresponding time below the switches to choose when it repeats daily.",
      "در تنظیمات، یادآوری ثبت هزینه یا مرور تسویه را روشن کنید. زیر کلیدها، ساعت مربوط به هر کدام را بزنید و زمان روزانهٔ دلخواه را انتخاب کنید.",
    ),
    'guideBackup': (
      "Back up and restore",
      "از داده‌ها پشتیبان بگیرید و بازیابی کنید",
    ),
    'guideBackupBody': (
      "Use Full JSON backup in Settings to save groups, members and preferences. Restore uses this full backup and replaces the data on this device.",
      "برای ذخیرهٔ همهٔ گروه‌ها، اعضا و تنظیمات، از گزینهٔ «پشتیبان کامل JSON» استفاده کنید. بازیابی از همین فایل انجام می‌شود و داده‌های روی دستگاه را جایگزین می‌کند.",
    ),
    'removedMember': ("Removed member", "کاربر حذف شده"),
    'removeMembers': ("Remove members", "حذف اعضا"),
    'confirmRemoveMembers': ("Remove selected", "حذف افراد انتخاب‌شده"),
    'removeMembersNote': (
      "Select the members to remove. Their balances and settlement history will be kept.",
      "افراد را انتخاب کنید. طلب، بدهی و تاریخچهٔ تسویهٔ آن‌ها حفظ می‌شود.",
    ),
    'noActiveMembers': ("No active members", "عضو فعالی در این گروه نیست"),
    'noMembersForExpense': (
      "Add a member before recording an expense.",
      "برای ثبت هزینهٔ جدید، ابتدا یک عضو اضافه کنید.",
    ),
    'groupPhoto': ("Choose group photo", "انتخاب عکس گروه"),
    'useGroupIcon': ("Use default icon", "استفاده از آیکون پیش‌فرض"),
    'creditor': ("Owed money", "طلبکار"),
    'debtor': ("Owes money", "بدهکار"),
    'settledBalance': ("Settled", "تسویه‌شده"),
    'freeGroupLimit': (
      "A third group requires the annual plan.",
      "ساخت گروه سوم به طرح سالانه نیاز دارد.",
    ),
    'freeMemberLimit': (
      "A sixth active member requires the annual plan.",
      "افزودن عضو فعال ششم به طرح سالانه نیاز دارد.",
    ),
    'annualPlan': ("Annual plan", "طرح سالانه"),
    'annualFree': (
      "Free access covers two groups and five active members per group, including you when you are a member.",
      "نسخهٔ رایگان تا دو گروه و پنج عضو فعال در هر گروه را پوشش می‌دهد. اگر عضو گروه باشید، خودتان هم شمرده می‌شوید.",
    ),
    'annualTerm': (
      "The annual plan unlocks more groups and members for 12 months. Renewal is manual.",
      "طرح سالانه ایجاد گروه و عضو بیشتر را برای ۱۲ ماه فعال می‌کند. تمدید به‌صورت دستی است.",
    ),
    'annualExpiration': (
      "After expiry, existing groups, expenses, settlements and exports remain accessible.",
      "بعد از پایان اعتبار، گروه‌های موجود، ثبت هزینه، تسویه و خروجی داده‌ها در دسترس می‌مانند.",
    ),
    'annualUnavailable': (
      "Annual plan purchases are unavailable in this version.",
      "خرید طرح سالانه در این نسخه در دسترس نیست.",
    ),
    'annualValidUntil': ("Active until", "فعال تا"),
    'usageGuide': ("How to use Doongi", "راهنمای استفاده از دونگی"),
    'guideGroup': ("Create a group", "گروه بسازید"),
    'guideGroupBody': (
      "On Home or Groups, tap New group. Enter a name and choose a photo or a default icon.",
      "در خانه یا تب گروه‌ها «گروه جدید» را بزنید. نام را وارد کنید و عکس یا آیکون پیش‌فرض را انتخاب کنید.",
    ),
    'guideMembers': ("Manage members", "اعضا را مدیریت کنید"),
    'guideMembersBody': (
      "Open Members. Add people, or remove selected members. Their balances and settlement history stay in the group.",
      "در تب «اعضا» افراد را اضافه کنید. با «حذف اعضا» می‌توانید چند نفر را انتخاب کنید. مانده و تاریخچهٔ قبلی حفظ می‌شود.",
    ),
    'guideExpense': ("Record an expense", "هزینه ثبت کنید"),
    'guideExpenseBody': (
      "Tap New expense. Enter the amount in tomans and choose the payer and how to split it.",
      "«هزینهٔ جدید» را بزنید. مبلغ به تومان، پرداخت‌کننده و روش تقسیم را مشخص کنید.",
    ),
    'guideSettle': ("Settle balances", "حساب‌ها را تسویه کنید"),
    'guideSettleBody': (
      "Open Balances and find Suggested settlements. Read the payer in red and the recipient in green. After the transfer, tap the settlement button and confirm.",
      "در تب «مانده‌حساب‌ها»، بخش «تسویه‌های پیشنهادی» را پیدا کنید. پرداخت‌کننده با قرمز و دریافت‌کننده با سبز مشخص است. بعد از انتقال مبلغ، دکمهٔ تسویه را بزنید و تأیید کنید.",
    ),
    'guideExport': (
      "Export selected groups",
      "از گروه‌های انتخابی گزارش بگیرید",
    ),
    'guideExportBody': (
      "Open Group reports in Settings. Check the groups you want, review their expenses, then choose CSV or JSON.",
      "در تنظیمات «گزارش گروه‌ها» را باز کنید. کنار گروه‌های دلخواه تیک بزنید، پیش‌نمایش هزینه‌ها را ببینید و بعد CSV یا JSON را انتخاب کنید.",
    ),
    'guideExampleGroup': ("Weekend trip", "سفر آخر هفته"),
    'guideExampleName': ("Sara", "سارا"),
    'guideExampleExpense': ("Lunch", "ناهار"),
    'exportReport': (
      "Group reports (CSV and JSON)",
      "گزارش گروه‌ها (CSV و JSON)",
    ),
    'exportCsv': ("Share CSV file", "اشتراک‌گذاری فایل CSV"),
    'exportPreviewLimited': (
      "The preview shows the latest 25 expenses in the selected groups. The export includes all matching records.",
      "پیش‌نمایش ۲۵ هزینهٔ آخر گروه‌های انتخابی را نشان می‌دهد. فایل خروجی همهٔ رکوردهای مربوط را دارد.",
    ),
    'csvDate': ("Date (Gregorian)", "تاریخ میلادی"),
    'csvTime': ("Time", "ساعت"),
    'csvGroup': ("Group", "گروه"),
    'csvExpense': ("Expense", "شرح هزینه"),
    'csvAmount': ("Amount (toman)", "مبلغ (تومان)"),
    'csvMethod': ("Split method", "روش تقسیم"),
    'ledgerLoadError': (
      "Could not open your saved data. Please try again.",
      "باز کردن داده‌های ذخیره‌شده ممکن نشد. دوباره تلاش کنید.",
    ),
    'home': ("Home", "خانه"),
    'groups': ("Groups", "گروه‌ها"),
    'activity': ("Activity", "فعالیت‌ها"),
    'reports': ("Reports", "گزارش‌ها"),
    'settings': ("Settings", "تنظیمات"),
    'tagline': (
      "Shared expenses, clear balances.",
      "هزینه‌های مشترک، حساب‌های روشن.",
    ),
    'overview': ("Your balance overview", "نمای کلی حساب شما"),
    'owed': ("You owe", "بدهی شما"),
    'receivable': ("You’re owed", "طلب شما"),
    'recent': ("Recent expenses", "هزینه‌های اخیر"),
    'active': ("Your groups", "گروه‌های شما"),
    'pending': ("Suggested settlements", "تسویه‌های پیشنهادی"),
    'newGroup': ("New group", "گروه جدید"),
    'editGroup': ("Edit group", "ویرایش گروه"),
    'name': ("Name", "نام"),
    'description': ("Description (optional)", "توضیحات (اختیاری)"),
    'groupIcon': ("Group icon", "نماد گروه"),
    'emptyGroups': (
      "Create a group to start splitting expenses.",
      "برای تقسیم هزینه‌ها، یک گروه بسازید.",
    ),
    'emptyExpenses': (
      "No expenses recorded yet.",
      "هنوز هزینه‌ای ثبت نشده است.",
    ),
    'emptySettlements': ("Everyone is settled up.", "حساب همه تسویه است."),
    'save': ("Save", "ذخیره"),
    'cancel': ("Cancel", "انصراف"),
    'addMember': ("Add member", "افزودن عضو"),
    'member': ("Member", "عضو"),
    'members': ("Members", "اعضا"),
    'restoreMember': ("Restore member", "بازگرداندن عضو"),
    'archive': ("Remove from active members", "حذف از اعضای فعال"),
    'archived': ("Removed", "حذف‌شده"),
    'you': ("You", "شما"),
    'expenses': ("Expenses", "هزینه‌ها"),
    'balances': ("Balances", "مانده‌حساب‌ها"),
    'history': ("Settlement history", "تاریخچهٔ تسویه"),
    'emptyHistory': ("No settlements recorded.", "هنوز تسویه‌ای ثبت نشده است."),
    'newExpense': ("Add expense", "افزودن هزینه"),
    'editExpense': ("Edit expense", "ویرایش هزینه"),
    'expenseDetails': ("Expense details", "جزئیات هزینه"),
    'title': ("Expense title", "عنوان هزینه"),
    'amount': ("Amount in toman", "مبلغ به تومان"),
    'payer': ("Paid by", "پرداخت‌کننده"),
    'participants': ("Participants", "افراد سهیم"),
    'method': ("Split method", "روش تقسیم"),
    'equal': ("Equal", "مساوی"),
    'amounts': ("Exact amounts", "مبلغ مشخص"),
    'percentages': ("Percentages", "درصدی"),
    'shares': ("Shares", "سهمی"),
    'date': ("Date", "تاریخ"),
    'edit': ("Edit", "ویرایش"),
    'delete': ("Delete", "حذف"),
    'confirmDelete': (
      "Delete this entry? Balances will be recalculated.",
      "این مورد حذف شود؟ مانده‌حساب‌ها دوباره محاسبه می‌شوند.",
    ),
    'recordSettlement': ("Record settlement", "ثبت تسویه"),
    'confirmSettlement': (
      "Record this payment as completed?",
      "این پرداخت به‌عنوان تسویه ثبت شود؟",
    ),
    'toman': ("toman", "تومان"),
    'profile': ("Local profile", "پروفایل محلی"),
    'welcome': ("Set up your profile", "پروفایل خود را بسازید"),
    'skip': ("Skip for now", "فعلاً رد شود"),
    'profileNote': (
      "This profile stays on this device. The phone number is unverified.",
      "این پروفایل روی همین دستگاه ذخیره می‌شود. شمارهٔ تلفن تأیید نشده است.",
    ),
    'phone': ("Mobile number (optional)", "شمارهٔ همراه (اختیاری)"),
    'photo': ("Choose photo", "انتخاب عکس"),
    'removePhoto': ("Remove photo", "حذف عکس"),
    'language': ("Language", "زبان"),
    'english': ("English", "انگلیسی"),
    'persian': ("Persian", "فارسی"),
    'device': ("Device default", "پیش‌فرض دستگاه"),
    'theme': ("Appearance", "ظاهر"),
    'light': ("Light (white)", "روشن (سفید)"),
    'dark': ("Dark (black)", "تیره (مشکی)"),
    'data': ("Backup and export", "پشتیبان‌گیری و خروجی"),
    'backup': ("Full JSON backup", "پشتیبان کامل JSON"),
    'restore': ("Restore JSON backup", "بازیابی نسخهٔ پشتیبان JSON"),
    'csv': ("Share expense CSV", "اشتراک‌گذاری CSV هزینه‌ها"),
    'restoreWarning': (
      "Restore replaces all local data, including your profile and settings.",
      "با بازیابی، همهٔ داده‌های محلی، از جمله پروفایل و تنظیمات، جایگزین می‌شوند.",
    ),
    'backupNote': (
      "A backup contains your profile and financial history. Share it only with people you trust.",
      "نسخهٔ پشتیبان شامل پروفایل و سابقهٔ مالی شماست. آن را فقط با افراد مورد اعتماد به اشتراک بگذارید.",
    ),
    'restored': ("Backup restored.", "نسخهٔ پشتیبان بازیابی شد."),
    'reportsTitle': ("Spending by group", "هزینه‌ها به تفکیک گروه"),
    'total': ("Total spending", "مجموع هزینه‌ها"),
    'notifications': ("Reminders", "یادآوری‌ها"),
    'expenseReminder': ("Daily expense reminder", "یادآوری روزانهٔ هزینه‌ها"),
    'settlementReminder': ("Daily settlement review", "مرور روزانهٔ تسویه‌ها"),
    'iosReminderNote': (
      "Each reminder repeats daily at its own local time.",
      "هر یادآوری هر روز در ساعت محلی خودش تکرار می‌شود.",
    ),
    'reminderNote': (
      "Each reminder repeats daily at its own local time. Android may deliver it later to save battery.",
      "هر یادآوری هر روز در ساعت محلی خودش تکرار می‌شود. اندروید ممکن است برای صرفه‌جویی در باتری اعلان را با تأخیر نمایش دهد.",
    ),
    'expenseNotice': (
      "Take a moment to record any new shared expenses.",
      "اگر هزینهٔ مشترک تازه‌ای دارید، آن را ثبت کنید.",
    ),
    'settlementNotice': (
      "Review your group balances and any pending payments.",
      "مانده‌حساب گروه‌ها و پرداخت‌های در انتظار را مرور کنید.",
    ),
    'permission': (
      "Allow notifications in your device settings to receive reminders.",
      "برای دریافت یادآوری، اعلان‌ها را در تنظیمات دستگاه فعال کنید.",
    ),
    'premium': ("Doongi Plus", "دونگی پلاس"),
    'premiumNote': (
      "Core expense tracking is free. Plus depends on the store build and product availability.",
      "ثبت و تقسیم هزینه‌ها رایگان است. دسترسی به پلاس به نسخهٔ فروشگاه و فعال بودن محصول بستگی دارد.",
    ),
    'purchase': ("Buy Plus", "خرید پلاس"),
    'restorePurchase': ("Restore purchase", "بازیابی خرید"),
    'storeUnavailable': (
      "Purchases are unavailable in this build.",
      "خرید در این نسخه در دسترس نیست.",
    ),
    'premiumActive': ("Plus is active.", "پلاس فعال است."),
    'premiumFeature': (
      "Spending breakdown by member",
      "ریز سهم هزینه به تفکیک عضو",
    ),
    'purchasePending': (
      "The store is processing your purchase.",
      "فروشگاه در حال پردازش خرید است.",
    ),
    'error': (
      "Something went wrong. Please try again.",
      "مشکلی پیش آمد. دوباره تلاش کنید.",
    ),
    'retry': ("Try again", "تلاش دوباره"),
    'invalidName': (
      "Enter a name or title of 1–120 characters.",
      "نام یا عنوانی بین ۱ تا ۱۲۰ نویسه وارد کنید.",
    ),
    'invalidAmount': (
      "Enter a valid whole amount in toman.",
      "مبلغ صحیح و معتبری به تومان وارد کنید.",
    ),
    'invalidPhone': (
      "Enter a valid phone number.",
      "شمارهٔ همراه معتبری وارد کنید.",
    ),
    'participantsRequired': (
      "Select at least one participant.",
      "دست‌کم یک نفر را انتخاب کنید.",
    ),
    'amountMismatch': (
      "The amounts must add up to the expense total.",
      "جمع سهم‌ها باید با مبلغ کل برابر باشد.",
    ),
    'invalidWeight': (
      "Enter a positive value for each participant.",
      "برای هر نفر عددی بزرگ‌تر از صفر وارد کنید.",
    ),
    'percentageMismatch': (
      "Percentages must add up to 100%.",
      "جمع درصدها باید ۱۰۰٪ شود.",
    ),
    'unbalanced': (
      "This group has inconsistent balances.",
      "مانده‌حساب‌های این گروه با هم سازگار نیستند.",
    ),
    'recordMissing': (
      "This item no longer exists.",
      "این مورد دیگر وجود ندارد.",
    ),
    'memberUnavailable': (
      "A selected member is unavailable.",
      "یکی از اعضای انتخاب‌شده در دسترس نیست.",
    ),
    'settlementChanged': (
      "Balances changed. Review the new suggestion.",
      "مانده‌حساب‌ها تغییر کرد. پیشنهاد تازه را بررسی کنید.",
    ),
    'invalidBackup': (
      "This backup could not be restored.",
      "بازیابی این نسخهٔ پشتیبان ممکن نبود.",
    ),
    'photoTooLarge': ("Choose a smaller photo.", "عکس کوچک‌تری انتخاب کنید."),
    'unitPercent': ("Percent (up to two decimals)", "درصد (تا دو رقم اعشار)"),
    'unitShares': ("Number of shares", "تعداد سهم"),
    'personal': ("Personal balance", "مانده‌حساب شخصی"),
    'trip': ("Trip", "سفر"),
    'house': ("Household", "خانه"),
    'friends': ("Friends", "دوستان"),
    'family': ("Family", "خانواده"),
    'meal': ("Meal", "غذا"),
    'event': ("Event", "رویداد"),
  };
}

class _StringsDelegate extends LocalizationsDelegate<Strings> {
  const _StringsDelegate();
  @override
  bool isSupported(Locale locale) =>
      Strings.supported.any((e) => e.languageCode == locale.languageCode);
  @override
  Future<Strings> load(Locale locale) => SynchronousFuture(Strings(locale));
  @override
  bool shouldReload(_StringsDelegate old) => false;
}

extension Translations on BuildContext {
  Strings get strings => Strings.of(this);
}
