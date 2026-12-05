import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../localization/strings.dart';
import '../platform/android_local.dart';

class Reminders {
  Reminders._();
  static final instance = Reminders._();
  static const _settlementId = 2;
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
    required bool enabled,
    required int minute,
  }) async {
    final title = strings('settlementReminder');
    final body = strings('settlementNotice');
    final channel = strings('notifications');
    if (useAndroidLocal) {
      await AndroidLocal.channel.invokeMethod<void>('syncReminders', [
        if (enabled)
          {
            'id': _settlementId,
            'minute': minute,
            'title': title,
            'body': body,
            'channel': channel,
          },
      ]);
      return;
    }

    await (_initialization ??= _initialize());
    if (!enabled) {
      await _plugin.cancel(_settlementId);
      return;
    }
    final zone = await FlutterTimezone.getLocalTimezone();
    final location = tz.getLocation(zone.identifier);
    final now = tz.TZDateTime.now(location);
    final hour = minute ~/ 60;
    final minuteOfHour = minute % 60;
    final today = tz.TZDateTime(
      location,
      now.year,
      now.month,
      now.day,
      hour,
      minuteOfHour,
    );
    final next = today.isAfter(now)
        ? today
        : tz.TZDateTime(
            location,
            now.year,
            now.month,
            now.day + 1,
            hour,
            minuteOfHour,
          );
    await _plugin.zonedSchedule(
      _settlementId,
      title,
      body,
      next,
      NotificationDetails(
        android: AndroidNotificationDetails('doongi_reminders', channel),
        iOS: const DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> cancelLegacyExpense() async {
    if (useAndroidLocal || !(Platform.isAndroid || Platform.isIOS)) return;
    await (_initialization ??= _initialize());
    await _plugin.cancel(1);
  }
}
