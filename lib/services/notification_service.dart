import 'dart:convert';
import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../questions_model.dart';

class NotificationService {
  // Fixed notification IDs
  static const int _streakReminderMorningId  = 201;
  static const int _streakReminderEveningId  = 203;
  static const int _streakUrgencyId          = 204;
  static const int _flashSaleId              = 202;

  // SharedPreferences key set by background tap handler
  static const String flashSalePendingKey = 'flash_sale_pending';

  // ── Question of the day ────────────────────────────────────────────────
  // One notification per day containing a real question. The next
  // [_dailyQuestionDays] days are scheduled individually (each with its own
  // question) and re-scheduled on every app open, using IDs
  // 300 … 300 + _dailyQuestionDays - 1.
  static const int _dailyQuestionBaseId = 300;
  static const int _dailyQuestionDays = 14;
  static const String dailyQuestionChannel = 'daily_question_channel';

  static const String dailyQuestionEnabledKey = 'qotd_enabled';
  static const String dailyQuestionHourKey = 'qotd_hour';
  static const String dailyQuestionMinuteKey = 'qotd_minute';
  static const int dailyQuestionDefaultHour = 9;
  static const int dailyQuestionDefaultMinute = 0;

  // Set when the user taps a daily-question notification; consumed by the
  // home page, which then shows the question.
  static const String _qotdPendingTextKey = 'qotd_pending_text';
  static const String _qotdPendingCategoryKey = 'qotd_pending_category';

  // Which question goes out on which day ({"2026-12-03": {text, category,
  // at}}), and the last day the question was shown in the app. Lets the app
  // show today's question on the first open after the notification, even
  // if the tap event itself never reaches Flutter.
  static const String _qotdScheduleKey = 'qotd_schedule';
  static const String _qotdLastShownAtKey = 'qotd_last_shown_at';

  static String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Fires when a daily-question notification is tapped while the app is
  /// running (foreground or background). Cold starts go through
  /// SharedPreferences instead — see [consumeDailyQuestionPending].
  static final ValueNotifier<Question?> dailyQuestionTapped =
      ValueNotifier<Question?>(null);

  /// Call this once (e.g. in main or app bootstrap).
  /// `promptUser` false => do NOT show the system dialog here.
  static Future<void> init({bool promptUser = false}) async {
    await AwesomeNotifications().initialize(
      'resource://drawable/notification_icon',
      [
        NotificationChannel(
          channelKey: 'swipe_reset_channel',
          channelName: 'Swipe Reset',
          channelDescription: 'Notifications when swipe limit resets',
          importance: NotificationImportance.High,
          defaultColor: const Color.fromRGBO(242, 230, 211, 1),
          ledColor: Colors.white,
          playSound: true,
          enableVibration: true,
        ),
        NotificationChannel(
          channelKey: 'inactivity_channel',
          channelName: 'Inactivity Reminders',
          channelDescription: 'Alerts after periods of inactivity',
          importance: NotificationImportance.High,
          defaultColor: const Color.fromRGBO(242, 230, 211, 1),
          ledColor: Colors.white,
          playSound: true,
          enableVibration: true,
        ),
        NotificationChannel(
          channelKey: 'streak_reminder_channel',
          channelName: 'Streak Reminders',
          channelDescription: 'Daily reminders to keep your streak alive',
          importance: NotificationImportance.High,
          defaultColor: const Color(0xFFFF6B35),
          ledColor: Colors.orange,
          playSound: true,
          enableVibration: true,
        ),
        NotificationChannel(
          channelKey: dailyQuestionChannel,
          channelName: 'Question of the Day',
          channelDescription: 'One thought-provoking question every day',
          importance: NotificationImportance.High,
          defaultColor: const Color.fromRGBO(242, 230, 211, 1),
          ledColor: Colors.white,
          playSound: true,
          enableVibration: true,
        ),
        NotificationChannel(
          channelKey: 'flash_sale_channel',
          channelName: 'Flash Sales',
          channelDescription: 'Weekly flash sale offers for Premium',
          importance: NotificationImportance.High,
          defaultColor: const Color(0xFFFFD700),
          ledColor: Colors.yellow,
          playSound: true,
          enableVibration: true,
        ),
      ],
    );

    if (promptUser) {
      await ensurePermission(prompt: true);
    }
  }

  // ── Notification tap handler (runs in background isolate when app is killed)
  @pragma('vm:entry-point')
  static Future<void> onNotificationTapMethod(ReceivedAction receivedAction) async {
    if (receivedAction.channelKey == 'flash_sale_channel') {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(flashSalePendingKey, true);
    }
    if (receivedAction.channelKey == dailyQuestionChannel) {
      await _storeDailyQuestionAction(receivedAction);
    }
  }

  static Future<void> _storeDailyQuestionAction(ReceivedAction action) async {
    final text = action.payload?['text'];
    final category = action.payload?['category'];
    debugPrint('[QOTD] Notification tap received: $text');
    if (text == null || category == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_qotdPendingTextKey, text);
    await prefs.setString(_qotdPendingCategoryKey, category);
    dailyQuestionTapped.value = Question(text: text, category: category);
  }

static Future<bool> ensurePermission({
  bool prompt = false,
  bool openSettingsOnDeny = false,
}) async {
  // Check current status
  final allowed = await AwesomeNotifications().isNotificationAllowed();
  if (allowed) return true;

  if (prompt) {
    // Check if previously denied (iOS won't show dialog again)
    final status = await Permission.notification.status;
    
    // If permanently denied and we're not supposed to open settings, abort
    if (status.isPermanentlyDenied && !openSettingsOnDeny) {
      debugPrint('[NOTIFS] Permission previously denied, not opening settings');
      return false;
    }
    
    // If never asked, show system dialog
    if (status.isDenied) {
      try {
        await AwesomeNotifications().requestPermissionToSendNotifications();
      } catch (_) {}
      
      // Re-check
      final nowAllowed = await AwesomeNotifications().isNotificationAllowed();
      if (nowAllowed) return true;
    }
    
    if (openSettingsOnDeny) {
      await openAppSettings();
    }
  }

  return await AwesomeNotifications().isNotificationAllowed();
}

  static Future<void> scheduleCooldownNotification({
    required String id,
    required Duration delay,
  }) async {
    if (!await ensurePermission(prompt: false)) {
      debugPrint('[NOTIFS] Blocked scheduleCooldown (permission=false)');
      return;
    }

    final scheduledDate = DateTime.now().add(delay);

    await AwesomeNotifications().createNotification(
      content: NotificationContent(
        id: id.hashCode.abs(),
        channelKey: 'swipe_reset_channel',
        icon: 'resource://drawable/notification_icon',
        largeIcon: 'resource://drawable/app_logo',
        title: 'Swipes Refreshed!',
        body: 'Your swipes have been reset. You can continue swiping.',
        notificationLayout: NotificationLayout.Default,
      ),
      schedule: NotificationCalendar.fromDate(
        date: scheduledDate,
        allowWhileIdle: true,
        preciseAlarm: true,
      ),
    );

    // ignore: avoid_print
    print('Notification scheduled for: $scheduledDate');
  }

  static Future<void> scheduleInactivityNotification({ required String id }) async {
    if (!await ensurePermission(prompt: false)) {
      debugPrint('[NOTIFS] Blocked scheduleInactivity (permission=false)');
      return;
    }

    final scheduledDate = DateTime.now().add(const Duration(days: 3));

    await AwesomeNotifications().createNotification(
      content: NotificationContent(
        id: id.hashCode.abs(),
        channelKey: 'inactivity_channel',
        icon: 'resource://drawable/notification_icon',
        largeIcon: 'resource://drawable/app_logo',
        title: 'We miss you!',
        body: 'Work on yourself continuously to become the best version of yourself. Come back and continue your journey!',
        notificationLayout: NotificationLayout.Default,
      ),
      schedule: NotificationCalendar.fromDate(
        date: scheduledDate,
        allowWhileIdle: true,
        preciseAlarm: true,
      ),
    );
  }

  static Future<void> showTestNotification() async {
    if (!await ensurePermission(prompt: false)) {
      debugPrint('[NOTIFS] Blocked showTestNotification (permission=false)');
      return;
    }

    await AwesomeNotifications().createNotification(
      content: NotificationContent(
        id: 999,
        channelKey: 'swipe_reset_channel',
        icon: 'resource://drawable/notification_icon',
        largeIcon: 'resource://drawable/app_logo',
        title: 'Test Notification',
        body: 'This is a test notification!',
        notificationLayout: NotificationLayout.Default,
      ),
    );
  }

  // ── Streak reminders ─────────────────────────────────────────────────────

  /// Schedules two fixed repeating daily reminders:
  ///   • 07:00 — morning motivation
  ///   • 22:00 — evening wind-down
  /// Safe to call on every app open — replaces the previous schedule.
  ///
  /// While Question of the day is enabled it replaces the 07:00 reminder, so
  /// users don't get an extra notification every day.
  static Future<void> scheduleFixedStreakReminders() async {
    if (!await ensurePermission(prompt: false)) return;

    if (await isDailyQuestionEnabled()) {
      await AwesomeNotifications().cancel(_streakReminderMorningId);
    } else {
      await _scheduleMorningStreakReminder();
    }
    await _scheduleEveningStreakReminder();
    debugPrint('[NOTIFS] Fixed streak reminders scheduled');
  }

  static Future<void> _scheduleMorningStreakReminder() async {
    await AwesomeNotifications().createNotification(
      content: NotificationContent(
        id: _streakReminderMorningId,
        channelKey: 'streak_reminder_channel',
        icon: 'resource://drawable/notification_icon',
        largeIcon: 'resource://drawable/app_logo',
        title: '🌅 Start your day the right way!',
        body: 'Keep your streak strong — open the app and swipe today.',
        notificationLayout: NotificationLayout.Default,
      ),
      schedule: NotificationCalendar(
        hour: 7, minute: 0, second: 0,
        repeats: true,
        allowWhileIdle: true,
        preciseAlarm: true,
      ),
    );
  }

  static Future<void> _scheduleEveningStreakReminder() async {
    await AwesomeNotifications().createNotification(
      content: NotificationContent(
        id: _streakReminderEveningId,
        channelKey: 'streak_reminder_channel',
        icon: 'resource://drawable/notification_icon',
        largeIcon: 'resource://drawable/app_logo',
        title: '🌙 Evening wind-down',
        body: 'Keep your streak going — take a moment to swipe before you rest.',
        notificationLayout: NotificationLayout.Default,
      ),
      schedule: NotificationCalendar(
        hour: 22, minute: 0, second: 0,
        repeats: true,
        allowWhileIdle: true,
        preciseAlarm: true,
      ),
    );
  }

  // ── Question of the day ───────────────────────────────────────────────────

  static Future<bool> isDailyQuestionEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(dailyQuestionEnabledKey) ?? true;
  }

  static Future<TimeOfDay> getDailyQuestionTime() async {
    final prefs = await SharedPreferences.getInstance();
    return TimeOfDay(
      hour: prefs.getInt(dailyQuestionHourKey) ?? dailyQuestionDefaultHour,
      minute: prefs.getInt(dailyQuestionMinuteKey) ?? dailyQuestionDefaultMinute,
    );
  }

  /// Saves the user's choice and re-schedules everything accordingly.
  static Future<void> setDailyQuestionSettings({
    required bool enabled,
    required TimeOfDay time,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(dailyQuestionEnabledKey, enabled);
    await prefs.setInt(dailyQuestionHourKey, time.hour);
    await prefs.setInt(dailyQuestionMinuteKey, time.minute);
    await scheduleFixedStreakReminders();
    await scheduleDailyQuestions();
  }

  // ── Which question is "the" question of the day ────────────────────────
  //
  // A fresh AI-generated question per calendar day, the same for everyone.
  // Generated and stored server-side by the `getDailyQuestions` Cloud
  // Function (functions/index.js, Firestore collection dailyQuestions).

  static const String _qotdRemoteCacheKey = 'qotd_remote_cache';

  /// Fetches the questions of the day for today + the next 13 days.
  /// Falls back to the last successful response when offline.
  static Future<Map<String, Question>> _fetchDailyQuestions(DateTime now) async {
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic> raw = {};
    try {
      final result = await FirebaseFunctions.instance
          .httpsCallable('getDailyQuestions',
              options: HttpsCallableOptions(timeout: const Duration(seconds: 45)))
          .call<Map<String, dynamic>>({'from': _dayKey(now), 'days': _dailyQuestionDays});
      for (final item in (result.data['questions'] as List<dynamic>? ?? [])) {
        final m = Map<String, dynamic>.from(item as Map);
        raw[m['date'] as String] = {'text': m['text'], 'category': m['category']};
      }
      await prefs.setString(_qotdRemoteCacheKey, jsonEncode(raw));
      debugPrint('[QOTD] Fetched ${raw.length} daily question(s)');
    } catch (e) {
      debugPrint('[QOTD] Fetch failed, using cache: $e');
      try {
        raw = jsonDecode(prefs.getString(_qotdRemoteCacheKey) ?? '{}') as Map<String, dynamic>;
      } catch (_) {}
    }
    return raw.map((date, v) {
      final m = Map<String, dynamic>.from(v as Map);
      return MapEntry(date, Question(text: m['text'] as String, category: m['category'] as String));
    });
  }

  /// Schedules one notification per day for the next [_dailyQuestionDays]
  /// days. Safe to call repeatedly (runs on every app open).
  ///
  /// Once today's notification has gone out, today is never scheduled again
  /// — changing the time afterwards only affects tomorrow onwards. One
  /// question of the day per day.
  static Future<void> scheduleDailyQuestions() async {
    if (!await isDailyQuestionEnabled() || !await ensurePermission(prompt: false)) {
      await cancelDailyQuestions();
      return;
    }
    final time = await getDailyQuestionTime();
    final now = DateTime.now();
    final todayKey = _dayKey(now);

    // Keep today's entry if it has already been delivered; drop older days.
    final prefs = await SharedPreferences.getInstance();
    final schedule = <String, dynamic>{};
    var deliveredToday = false;
    try {
      final old = jsonDecode(prefs.getString(_qotdScheduleKey) ?? '{}') as Map<String, dynamic>;
      final todayEntry = old[todayKey];
      if (todayEntry is Map && (todayEntry['at'] as int? ?? 1 << 62) <= now.millisecondsSinceEpoch) {
        schedule[todayKey] = todayEntry;
        deliveredToday = true;
      }
    } catch (_) {}

    // Fetch first, then replace the schedule — so a slow or failed network
    // call never leaves the user with nothing scheduled.
    final questions = await _fetchDailyQuestions(now);
    await cancelDailyQuestions();

    for (var day = 0; day < _dailyQuestionDays; day++) {
      if (day == 0 && deliveredToday) continue; // already sent today
      final date = DateTime(now.year, now.month, now.day + day, time.hour, time.minute);
      if (!date.isAfter(now)) continue;

      final question = questions[_dayKey(date)];
      if (question == null) continue; // not generated yet — retried next app open
      schedule[_dayKey(date)] = {
        'text': question.text,
        'category': question.category,
        'at': date.millisecondsSinceEpoch,
      };

      await AwesomeNotifications().createNotification(
        content: NotificationContent(
          id: _dailyQuestionBaseId + day,
          channelKey: dailyQuestionChannel,
          icon: 'resource://drawable/notification_icon',
          largeIcon: 'resource://drawable/app_logo',
          title: 'Question of the day',
          body: question.text,
          payload: {'text': question.text, 'category': question.category},
          notificationLayout: NotificationLayout.BigText,
        ),
        schedule: NotificationCalendar.fromDate(
          date: date,
          allowWhileIdle: true,
          preciseAlarm: false, // a few minutes' drift is fine for this
        ),
      );
    }
    await prefs.setString(_qotdScheduleKey, jsonEncode(schedule));
    debugPrint('[NOTIFS] Daily questions scheduled at '
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}'
        '${deliveredToday ? ' (today already sent — starting tomorrow)' : ''}');
  }

  /// Cancels upcoming daily questions. Uses cancelSchedule (not cancel) so a
  /// question that was already delivered stays in Notification Center and
  /// can still be tapped — this runs on every app open.
  /// Records that today's question has been shown in the app, so the
  /// first-open fallback doesn't show it again today.
  static Future<void> markDailyQuestionShown() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_qotdLastShownAtKey, DateTime.now().millisecondsSinceEpoch);
  }

  /// True if today's question of the day has already been delivered.
  static Future<bool> wasDailyQuestionDeliveredToday() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final schedule = jsonDecode(prefs.getString(_qotdScheduleKey) ?? '{}')
          as Map<String, dynamic>;
      final entry = schedule[_dayKey(DateTime.now())];
      return entry is Map &&
          (entry['at'] as int? ?? 1 << 62) <= DateTime.now().millisecondsSinceEpoch;
    } catch (_) {
      return false;
    }
  }

  static Future<void> cancelDailyQuestions() async {
    for (var day = 0; day < _dailyQuestionDays; day++) {
      await AwesomeNotifications().cancelSchedule(_dailyQuestionBaseId + day);
    }
  }

  /// Returns the question from a tapped daily-question notification (cold
  /// start), and clears it. Null if there is none.
  static Future<Question?> consumeDailyQuestionPending() async {
    // Cold start: if the app was launched by tapping the notification, the
    // tap may arrive before the Dart listener is ready. Ask the plugin
    // directly for the action that launched the app.
    try {
      // Time-boxed: if the plugin never answers, the check must not hang
      // (which would block every later attempt to show the question).
      final initial = await AwesomeNotifications()
          .getInitialNotificationAction(removeFromActionEvents: true)
          .timeout(const Duration(seconds: 2), onTimeout: () => null);
      debugPrint('[QOTD] Launch action: ${initial?.channelKey ?? 'none'}');
      if (initial != null && initial.channelKey == dailyQuestionChannel) {
        await _storeDailyQuestionAction(initial);
      }
    } catch (e) {
      debugPrint('[QOTD] getInitialNotificationAction failed: $e');
    }

    final prefs = await SharedPreferences.getInstance();
    final text = prefs.getString(_qotdPendingTextKey);
    final category = prefs.getString(_qotdPendingCategoryKey);
    await prefs.remove(_qotdPendingTextKey);
    await prefs.remove(_qotdPendingCategoryKey);
    dailyQuestionTapped.value = null;

    final now = DateTime.now();
    final today = _dayKey(now);
    final lastShownAt = prefs.getInt(_qotdLastShownAtKey) ?? 0;
    debugPrint('[QOTD] Check: tapped=${text != null}, '
        'lastShownAt=${DateTime.fromMillisecondsSinceEpoch(lastShownAt)}, today=$today');

    // 1. The user tapped the notification — show exactly that question.
    if (text != null && category != null) {
      return Question(text: text, category: category);
    }

    // 2. Fallback: first app open after today's notification went out
    //    (covers taps whose event got lost, and opening the app directly).
    if (!await isDailyQuestionEnabled()) return null;
    try {
      final schedule = jsonDecode(prefs.getString(_qotdScheduleKey) ?? '{}')
          as Map<String, dynamic>;
      final entry = schedule[today];
      debugPrint('[QOTD] Today\'s scheduled entry: $entry');
      final at = entry is Map ? (entry['at'] as int? ?? 0) : 0;
      // Delivered already, and not shown in the app since it was delivered.
      if (entry is Map &&
          at <= now.millisecondsSinceEpoch &&
          at > lastShownAt &&
          entry['text'] is String &&
          entry['category'] is String) {
        debugPrint('[QOTD] Showing today\'s question (first open after delivery)');
        return Question(text: entry['text'], category: entry['category']);
      }
    } catch (e) {
      debugPrint('[QOTD] Could not read schedule: $e');
    }
    return null;
  }

  static Future<void> cancelFixedStreakReminders() async {
    await AwesomeNotifications().cancel(_streakReminderMorningId);
    await AwesomeNotifications().cancel(_streakReminderEveningId);
    debugPrint('[NOTIFS] Fixed streak reminders cancelled');
  }

  /// Schedules a one-shot "last chance" notification 22 hours after
  /// [lastSwipeTime] — 2 hours before the user's personal 24 h mark.
  ///
  /// Only call this when the user has no streak protection:
  /// non-premium users, or premium users with 0 freezes remaining.
  /// If the fire-time is already in the past the call is a no-op.
  static Future<void> scheduleStreakUrgencyNotification({
    required DateTime lastSwipeTime,
  }) async {
    if (!await ensurePermission(prompt: false)) return;

    final fireAt = lastSwipeTime.add(const Duration(hours: 22));
    if (fireAt.isBefore(DateTime.now())) {
      debugPrint('[NOTIFS] Urgency notification skipped — fire time in the past');
      return;
    }

    await AwesomeNotifications().createNotification(
      content: NotificationContent(
        id: _streakUrgencyId,
        channelKey: 'streak_reminder_channel',
        icon: 'resource://drawable/notification_icon',
        largeIcon: 'resource://drawable/app_logo',
        title: '⚠️ Your streak is about to end!',
        body: 'You have 2 hours left — open the app and swipe to save your streak.',
        notificationLayout: NotificationLayout.Default,
      ),
      schedule: NotificationCalendar.fromDate(
        date: fireAt,
        allowWhileIdle: true,
        preciseAlarm: true,
        repeats: false,
      ),
    );
    debugPrint('[NOTIFS] Urgency notification scheduled for $fireAt');
  }

  static Future<void> cancelStreakUrgencyNotification() async {
    await AwesomeNotifications().cancel(_streakUrgencyId);
    debugPrint('[NOTIFS] Urgency notification cancelled');
  }

  // ── Flash sale (every Friday at 18:00) ────────────────────────────────────

  /// Schedules a weekly flash-sale notification on Fridays at 6 pm.
  /// Safe to call on every app open — replaces the previous schedule if any.
  static Future<void> scheduleFlashSaleNotification() async {
    if (!await ensurePermission(prompt: false)) return;

    await AwesomeNotifications().createNotification(
      content: NotificationContent(
        id: _flashSaleId,
        channelKey: 'flash_sale_channel',
        icon: 'resource://drawable/notification_icon',
        largeIcon: 'resource://drawable/app_logo',
        title: '⚡ Flash Sale — Limited Time!',
        body: 'Get Premium at a special price today only. Tap to claim your deal!',
        notificationLayout: NotificationLayout.Default,
      ),
      schedule: NotificationCalendar(
        weekday: 6, // Dart/awesome_notifications: Mon=2 … Fri=6 … Sun=1
        hour: 18,
        minute: 0,
        second: 0,
        repeats: true,
        allowWhileIdle: true,
        preciseAlarm: true,
      ),
    );
    debugPrint('[NOTIFS] Flash sale notification scheduled (weekly Fri 18:00)');
  }

  static Future<void> cancelFlashSaleNotification() async {
    await AwesomeNotifications().cancel(_flashSaleId);
    debugPrint('[NOTIFS] Flash sale notification cancelled');
  }

  /// Returns true and clears the pending flag if a flash-sale tap was recorded
  /// (e.g. by [onNotificationTapMethod] in a background isolate).
  static Future<bool> consumeFlashSalePending() async {
    final prefs = await SharedPreferences.getInstance();
    final pending = prefs.getBool(flashSalePendingKey) ?? false;
    if (pending) await prefs.remove(flashSalePendingKey);
    return pending;
  }

  // ─────────────────────────────────────────────────────────────────────────

  static Future<void> cancelCooldownNotification(String id) async {
    await AwesomeNotifications().cancel(id.hashCode.abs());
  }

  static Future<bool> areNotificationsEnabled() async {
    return AwesomeNotifications().isNotificationAllowed();
  }

  static Future<void> debugPrintScheduled() async {
    final list = await AwesomeNotifications().listScheduledNotifications();
    // ignore: avoid_print
    print('Scheduled notifications: ${list.map((n) => n.content?.id).toList()}');
  }
}

final notificationServiceProvider = Provider<NotificationService>((ref) => NotificationService());