import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:timezone/timezone.dart';

typedef Reminder = ({String borrower, String title, String due});

/// Tells the user about a loan on the day when it is due.
class Reminders {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Linux cannot show a message at a later time.
  static bool get isSupported => !Platform.isLinux;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'loans',
      'Loans',
      channelDescription: 'Items that you lent and that are due',
    ),
    iOS: DarwinNotificationDetails(),
    macOS: DarwinNotificationDetails(),
    windows: WindowsNotificationDetails(),
  );

  Future<void> _prepare() async {
    if (_ready) return;
    zones.initializeTimeZones();
    const apple = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: apple,
        macOS: apple,
        windows: WindowsInitializationSettings(
          appName: 'Kabinett',
          appUserModelId: 'StivenGjekaj.Kabinett',
          guid: '7d1a7b52-0a0b-4c53-9a54-1f1b5a3f2c60',
        ),
      ),
    );
    _ready = true;
  }

  /// Asks the user for permission. Gives false if the user says no.
  Future<bool> askPermission() async {
    if (!isSupported) return false;
    await _prepare();
    if (Platform.isAndroid) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          false;
    }
    if (Platform.isIOS) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, sound: true) ??
          false;
    }
    if (Platform.isMacOS) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                MacOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, sound: true) ??
          false;
    }
    return true;
  }

  Future<void> replaceAll(List<Reminder> loans) async {
    if (!isSupported) return;
    await _prepare();
    await _plugin.cancelAll();
    final now = DateTime.now();
    for (final (i, loan) in loans.indexed) {
      final day = DateTime.tryParse(loan.due);
      if (day == null) continue;
      final at = DateTime(day.year, day.month, day.day, 10);
      if (!at.isAfter(now)) continue;
      await _plugin.zonedSchedule(
        id: i + 1,
        title: '${loan.title} is due today',
        body: 'You lent it to ${loan.borrower}.',
        scheduledDate: TZDateTime.from(at, UTC),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
