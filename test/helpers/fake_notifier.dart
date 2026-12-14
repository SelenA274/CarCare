import 'dart:async';

import 'package:car_care/features/reminders/application/reminder_notifier.dart';

/// A notification scheduled on [FakeReminderNotifier].
typedef ScheduledNotification = ({
  int id,
  DateTime fireAt,
  NotificationTexts texts,
  String? payload,
});

/// In-memory [ReminderNotifier]: records what would be scheduled on the
/// device.
class FakeReminderNotifier implements ReminderNotifier {
  FakeReminderNotifier({
    this.current = NotificationPermission.granted,
    this.afterRequest = NotificationPermission.granted,
    this.launchPayload,
  });

  NotificationPermission current;

  /// The permission after the system dialog.
  NotificationPermission afterRequest;
  String? launchPayload;
  bool explained = false;

  /// Whether exact alarms are allowed, and after the settings screen.
  bool exactAllowed = true;
  bool? exactAfterRequest;
  bool exactExplained = false;
  int exactRequestCalls = 0;

  /// Mode of each scheduled notification: true when exact.
  final Map<int, bool> exactById = {};

  final Map<int, ScheduledNotification> scheduled = {};
  final List<ScheduledNotification> shown = [];
  final List<int> cancelled = [];
  int scheduleCalls = 0;
  int requestCalls = 0;
  int settingsCalls = 0;
  int cancelAllCalls = 0;
  final StreamController<String> _taps = StreamController.broadcast();

  /// Simulates tapping a notification while the app runs.
  void tap(String payload) => _taps.add(payload);

  @override
  Future<void> initialize() async {}

  @override
  Stream<String> get taps => _taps.stream;

  @override
  Future<String?> takeLaunchPayload() async {
    final p = launchPayload;
    launchPayload = null;
    return p;
  }

  @override
  Future<NotificationPermission> permission() async => current;

  @override
  Future<NotificationPermission> requestPermission() async {
    requestCalls++;
    return current = afterRequest;
  }

  @override
  Future<void> openSettings() async => settingsCalls++;

  @override
  Future<bool> wasExplained() async => explained;

  @override
  Future<void> markExplained() async => explained = true;

  @override
  Future<bool> canScheduleExact() async => exactAllowed;

  @override
  Future<bool> requestExactPermission() async {
    exactRequestCalls++;
    return exactAllowed = exactAfterRequest ?? exactAllowed;
  }

  @override
  Future<bool> wasExactExplained() async => exactExplained;

  @override
  Future<void> markExactExplained() async => exactExplained = true;

  @override
  Future<Set<int>> pendingIds() async => scheduled.keys.toSet();

  @override
  Future<bool> schedule({
    required int id,
    required DateTime fireAt,
    required NotificationTexts texts,
    required NotificationChannelTexts channel,
    required bool exact,
    String? payload,
  }) async {
    scheduleCalls++;
    scheduled[id] = (id: id, fireAt: fireAt, texts: texts, payload: payload);
    // Like the device: exact only while allowed, approximate otherwise.
    return exactById[id] = exact && exactAllowed;
  }

  @override
  Future<void> showNow({
    required int id,
    required NotificationTexts texts,
    required NotificationChannelTexts channel,
    String? payload,
  }) async {
    shown.add((id: id, fireAt: DateTime.now(), texts: texts, payload: payload));
  }

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    scheduled.remove(id);
    exactById.remove(id);
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
    scheduled.clear();
    exactById.clear();
  }

  Future<void> dispose() => _taps.close();
}
