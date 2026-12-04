import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../domain/ledger.dart';
import '../localization/strings.dart';
import '../platform/android_local.dart';

class Reminders {
  Reminders._();
  static final instance = Reminders._();
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _initialization;

  Future<void> _initialize() async {
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('doongi_notice'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  Future<bool> requestPermission() async {
    if (useAndroidLocal) {
      return await AndroidLocal.channel.invokeMethod<bool>(
            'requestNotifications',
          ) ??
          false;
    }
    await (_initialization ??= _initialize());
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      return await ios.requestPermissions(
            alert: true,
            badge: false,
            sound: true,
          ) ??
          false;
    }
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? true;
  }

  Future<void> sync(
    Strings strings, {
    required bool expense,
    required bool settlement,
    int expenseMinute = defaultReminderMinute,
    int settlementMinute = defaultReminderMinute,
  }) async {
    if (useAndroidLocal) {
      await AndroidLocal.channel.invokeMethod<void>('syncReminders', [
        if (expense)
          {
            'id': 1,
            'minute': expenseMinute,
            'title': strings('expenseReminder'),
            'body': strings('expenseNotice'),
            'channel': strings('notifications'),
          },
        if (settlement)
          {
            'id': 2,
            'minute': settlementMinute,
            'title': strings('settlementReminder'),
            'body': strings('settlementNotice'),
            'channel': strings('notifications'),
          },
      ]);
      return;
    }

    await (_initialization ??= _initialize());
    await _plugin.cancel(1);
    await _plugin.cancel(2);
    if (!expense && !settlement) return;
    final zone = await FlutterTimezone.getLocalTimezone();
    final location = tz.getLocation(zone.identifier);
    final now = tz.TZDateTime.now(location);
    tz.TZDateTime next(int minute) {
      final today = tz.TZDateTime(
        location,
        now.year,
        now.month,
        now.day,
        minute ~/ 60,
        minute % 60,
      );
      return today.isAfter(now)
          ? today
          : tz.TZDateTime(
              location,
              now.year,
              now.month,
              now.day + 1,
              minute ~/ 60,
              minute % 60,
            );
    }

    if (expense) {
      await _schedule(
        1,
        strings('expenseReminder'),
        strings('expenseNotice'),
        next(expenseMinute),
        strings('notifications'),
      );
    }
    if (settlement) {
      await _schedule(
        2,
        strings('settlementReminder'),
        strings('settlementNotice'),
        next(settlementMinute),
        strings('notifications'),
      );
    }
  }

  Future<void> _schedule(
    int id,
    String title,
    String body,
    tz.TZDateTime date,
    String channel,
  ) => _plugin.zonedSchedule(
    id,
    title,
    body,
    date,
    NotificationDetails(
      android: AndroidNotificationDetails('doongi_reminders', channel),
      iOS: const DarwinNotificationDetails(),
    ),
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    matchDateTimeComponents: DateTimeComponents.time,
  );
}
