import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../application/reminder_notifier.dart';

/// [ReminderNotifier] on the device's local notifications
/// (flutter_local_notifications, master PRD §11). Tested on Android
/// (OQ-11); on iOS the same calls are made but not verified.
///
/// Notifications are scheduled as exact alarms that fire while the device
/// is idle (`exactAllowWhileIdle`) when the user allowed exact alarms
/// ("Alarms & reminders", SCHEDULE_EXACT_ALARM). Otherwise they are
/// scheduled approximately (`inexactAllowWhileIdle`): measured on the test
/// device, Android then delivers 30 s to 4.5 min late and allows itself up
/// to an hour (G5, docs/features/REM-service-reminders.md §5.2).
class LocalReminderNotifier implements ReminderNotifier {
  LocalReminderNotifier({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final StreamController<String> _taps = StreamController.broadcast();
  bool _ready = false;
  String? _launchPayload;

  static const String _channelId = 'reminders';
  static const String _icon = 'ic_stat_reminder';

  /// Device keys: the permission was asked / explained (not user data).
  static const String _requestedKey = 'reminders.notificationPermissionAsked';
  static const String _explainedKey = 'reminders.notificationExplained';
  static const String _exactExplainedKey = 'reminders.exactAlarmsExplained';

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> initialize() async {
    try {
      await _initTimeZone();
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings(_icon),
          // Never asks at start (D6): asked in context.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload != null) _taps.add(payload);
        },
      );
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _launchPayload = launch?.notificationResponse?.payload;
      }
      _ready = true;
    } catch (e) {
      _log('notifications unavailable: ${e.runtimeType}');
    }
  }

  /// Notifications fire at 09:00 of the device's time zone (OQ-09).
  Future<void> _initTimeZone() async {
    tz_data.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      // Unknown zone name: a zone with the device's current offset.
      final offset = DateTime.now().timeZoneOffset;
      for (final location in tz.timeZoneDatabase.locations.values) {
        if (location.currentTimeZone.offset == offset) {
          tz.setLocalLocation(location);
          return;
        }
      }
    }
  }

  @override
  Stream<String> get taps => _taps.stream;

  @override
  Future<String?> takeLaunchPayload() async {
    final payload = _launchPayload;
    _launchPayload = null;
    return payload;
  }

  @override
  Future<NotificationPermission> permission() async {
    if (!_ready) return NotificationPermission.denied;
    final bool enabled;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      enabled = (await _ios?.checkPermissions())?.isEnabled ?? false;
    } else {
      enabled = await _android?.areNotificationsEnabled() ?? false;
    }
    if (enabled) return NotificationPermission.granted;
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getBool(_requestedKey) ?? false)
        ? NotificationPermission.denied
        : NotificationPermission.notRequested;
  }

  @override
  Future<NotificationPermission> requestPermission() async {
    if (!_ready) return NotificationPermission.denied;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_requestedKey, true);
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await _ios?.requestPermissions(alert: true, badge: true, sound: true);
    } else {
      await _android?.requestNotificationsPermission();
    }
    return permission();
  }

  @override
  Future<void> openSettings() async {
    try {
      await _plugin.openAppNotificationSettings();
    } catch (e) {
      _log('cannot open settings: ${e.runtimeType}');
    }
  }

  @override
  Future<bool> wasExplained() async =>
      (await SharedPreferences.getInstance()).getBool(_explainedKey) ?? false;

  @override
  Future<void> markExplained() async =>
      (await SharedPreferences.getInstance()).setBool(_explainedKey, true);

  @override
  Future<bool> canScheduleExact() async {
    if (!_ready || defaultTargetPlatform != TargetPlatform.android) {
      return _ready; // iOS has no such permission.
    }
    try {
      return await _android?.canScheduleExactNotifications() ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestExactPermission() async {
    if (!_ready || defaultTargetPlatform != TargetPlatform.android) {
      return canScheduleExact();
    }
    try {
      await _android?.requestExactAlarmsPermission();
    } catch (e) {
      _log('cannot request exact alarms: ${e.runtimeType}');
    }
    return canScheduleExact();
  }

  @override
  Future<bool> wasExactExplained() async =>
      (await SharedPreferences.getInstance()).getBool(_exactExplainedKey) ??
      false;

  @override
  Future<void> markExactExplained() async =>
      (await SharedPreferences.getInstance()).setBool(_exactExplainedKey, true);

  @override
  Future<Set<int>> pendingIds() async {
    if (!_ready) return {};
    final pending = await _plugin.pendingNotificationRequests();
    return {for (final p in pending) p.id};
  }

  /// Creates the Android channel, or renames it in the app's language
  /// (shown in the device's notification settings). Called before each
  /// notification is shown or scheduled: Android drops a notification
  /// whose channel does not exist ("No Channel found"), and
  /// `AndroidNotificationChannelAction.update` never creates one.
  /// Creating an existing channel keeps the user's own settings for it.
  Future<void> _ensureChannel(NotificationChannelTexts channel) async {
    await _android?.createNotificationChannel(
      AndroidNotificationChannel(
        _channelId,
        channel.name,
        description: channel.description,
        importance: Importance.high,
      ),
    );
  }

  NotificationDetails _details(NotificationChannelTexts channel) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          channel.name,
          channelDescription: channel.description,
          icon: _icon,
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          // Default action (createIfNotExists): when an alarm fires, the
          // plugin also creates the channel if it is missing.
        ),
        iOS: const DarwinNotificationDetails(),
      );

  @override
  Future<bool> schedule({
    required int id,
    required DateTime fireAt,
    required NotificationTexts texts,
    required NotificationChannelTexts channel,
    required bool exact,
    String? payload,
  }) async {
    if (!_ready) return false;
    await _ensureChannel(channel);
    Future<void> zoned(AndroidScheduleMode mode) => _plugin.zonedSchedule(
      id: id,
      // The wall-clock time in the device's zone (09:00 stays 09:00 across
      // daylight-saving changes).
      scheduledDate: tz.TZDateTime(
        tz.local,
        fireAt.year,
        fireAt.month,
        fireAt.day,
        fireAt.hour,
        fireAt.minute,
        fireAt.second,
      ),
      notificationDetails: _details(channel),
      androidScheduleMode: mode,
      title: texts.title,
      body: texts.body,
      payload: payload,
    );
    if (exact) {
      try {
        await zoned(AndroidScheduleMode.exactAllowWhileIdle);
        return true;
      } on PlatformException catch (e) {
        // Revoked since it was checked: approximate instead (fallback).
        if (e.code != 'exact_alarms_not_permitted') rethrow;
      }
    }
    await zoned(AndroidScheduleMode.inexactAllowWhileIdle);
    return false;
  }

  @override
  Future<void> showNow({
    required int id,
    required NotificationTexts texts,
    required NotificationChannelTexts channel,
    String? payload,
  }) async {
    if (!_ready) return;
    await _ensureChannel(channel);
    await _plugin.show(
      id: id,
      title: texts.title,
      body: texts.body,
      notificationDetails: _details(channel),
      payload: payload,
    );
  }

  @override
  Future<void> cancel(int id) async {
    if (_ready) await _plugin.cancel(id: id);
  }

  @override
  Future<void> cancelAll() async {
    if (_ready) await _plugin.cancelAll();
  }

  /// Debug builds only; never logs ids, dates or texts (NFR-05).
  static void _log(String message) {
    if (kDebugMode) debugPrint('[CarCare][notifications] $message');
  }
}
