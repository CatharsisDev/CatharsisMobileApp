import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../provider/theme_provider.dart';
import '../../services/notification_service.dart';

/// Settings → Question of the day: turn the daily notification on/off,
/// choose when it arrives, and pick 12-hour (US) or 24-hour time display.
/// Changes are re-scheduled immediately.
class DailyQuestionSettingsPage extends ConsumerStatefulWidget {
  const DailyQuestionSettingsPage({super.key});

  /// SharedPreferences key for the clock format. Unset = follow the device.
  static const String use24hKey = 'qotd_use_24h';

  @override
  ConsumerState<DailyQuestionSettingsPage> createState() =>
      _DailyQuestionSettingsPageState();
}

class _DailyQuestionSettingsPageState
    extends ConsumerState<DailyQuestionSettingsPage> {
  bool? _enabled;
  bool? _use24hSaved; // null until the user picks; then overrides the device
  TimeOfDay _time = const TimeOfDay(
    hour: NotificationService.dailyQuestionDefaultHour,
    minute: NotificationService.dailyQuestionDefaultMinute,
  );
  bool _saving = false;
  bool _sentToday = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = await NotificationService.isDailyQuestionEnabled();
    final time = await NotificationService.getDailyQuestionTime();
    final sentToday = await NotificationService.wasDailyQuestionDeliveredToday();
    if (!mounted) return;
    setState(() {
      _sentToday = sentToday;
      _enabled = enabled;
      _time = time;
      _use24hSaved = prefs.getBool(DailyQuestionSettingsPage.use24hKey);
    });
  }

  bool get _use24h =>
      _use24hSaved ?? MediaQuery.alwaysUse24HourFormatOf(context);

  Future<void> _setUse24h(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(DailyQuestionSettingsPage.use24hKey, value);
    if (mounted) setState(() => _use24hSaved = value);
  }

  Future<void> _save({required bool enabled, required TimeOfDay time}) async {
    if (enabled) {
      final allowed = await NotificationService.ensurePermission(
        prompt: true,
        openSettingsOnDeny: false,
      );
      if (!allowed && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Notifications are turned off for Catharsis. '
              'Enable them in your phone settings to get the daily question.',
            ),
          ),
        );
      }
    }

    setState(() {
      _enabled = enabled;
      _time = time;
      _saving = true;
    });
    await NotificationService.setDailyQuestionSettings(
      enabled: enabled,
      time: time,
    );
    if (mounted) setState(() => _saving = false);
  }

  /// "09:00" (24-hour) or "9:00 AM" (12-hour).
  String _format(TimeOfDay t) {
    final mm = t.minute.toString().padLeft(2, '0');
    if (_use24h) return '${t.hour.toString().padLeft(2, '0')}:$mm';
    final h12 = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    return '$h12:$mm ${t.period == DayPeriod.am ? 'AM' : 'PM'}';
  }

  /// Theme-matched time picker (wheel style) in a bottom sheet.
  Future<void> _pickTime() async {
    final theme = Theme.of(context);
    final customTheme = theme.extension<CustomThemeExtension>();
    final fontColor =
        customTheme?.fontColor ?? theme.textTheme.bodyMedium?.color ?? Colors.black87;
    final bgColor =
        customTheme?.preferenceModalBackgroundColor ?? theme.scaffoldBackgroundColor;
    final accent = customTheme?.preferenceButtonColor ?? theme.colorScheme.primary;

    var selected = DateTime(2000, 1, 1, _time.hour, _time.minute);

    final picked = await showModalBottomSheet<TimeOfDay>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).padding.bottom + 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Row(
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        fontFamily: 'Runtime',
                        fontSize: 16,
                        color: fontColor.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      'Notification time',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Runtime',
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: fontColor,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(sheetContext).pop(
                        TimeOfDay(hour: selected.hour, minute: selected.minute)),
                    child: Text(
                      'Done',
                      style: TextStyle(
                        fontFamily: 'Runtime',
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 216,
              child: CupertinoTheme(
                data: CupertinoThemeData(
                  brightness: theme.brightness,
                  textTheme: CupertinoTextThemeData(
                    dateTimePickerTextStyle: TextStyle(
                      fontFamily: 'Runtime',
                      fontSize: 22,
                      color: fontColor,
                    ),
                  ),
                ),
                child: CupertinoDatePicker(
                  mode: CupertinoDatePickerMode.time,
                  use24hFormat: _use24h,
                  initialDateTime: selected,
                  onDateTimeChanged: (value) => selected = value,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (picked != null) await _save(enabled: true, time: picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final customTheme = theme.extension<CustomThemeExtension>();
    final textColor =
        customTheme?.fontColor ?? theme.textTheme.bodyMedium?.color ?? Colors.black87;
    final accent = customTheme?.preferenceButtonColor ?? theme.colorScheme.primary;
    final enabled = _enabled;

    Widget themedSwitch(bool value, ValueChanged<bool>? onChanged) => Switch.adaptive(
          value: value,
          onChanged: onChanged,
          activeTrackColor: accent,
          thumbColor: const WidgetStatePropertyAll(Colors.white),
        );

    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              image: (customTheme?.showBackgroundTexture ?? false) &&
                      (customTheme?.backgroundImagePath != null)
                  ? DecorationImage(
                      image: AssetImage(customTheme!.backgroundImagePath!),
                      fit: BoxFit.cover,
                      opacity: 0.3,
                    )
                  : null,
            ),
          ),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(Icons.arrow_back_ios,
                            color: theme.iconTheme.color, size: 22),
                        onPressed: () => Navigator.pop(context),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          'Question of the day',
                          style: TextStyle(
                            fontFamily: 'Runtime',
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: theme.textTheme.titleLarge?.color,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    'Get one thought-provoking question every day. '
                    'Tap the notification to reflect on it or share it.',
                    style: TextStyle(
                      fontFamily: 'Runtime',
                      fontSize: 15,
                      height: 1.5,
                      color: textColor.withValues(alpha: 0.75),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                if (enabled == null)
                  Center(child: CircularProgressIndicator(color: accent))
                else ...[
                  _tile(
                    theme: theme,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text('Daily question', style: _labelStyle(textColor)),
                        ),
                        themedSwitch(
                          enabled,
                          _saving ? null : (v) => _save(enabled: v, time: _time),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Opacity(
                    opacity: enabled ? 1 : 0.4,
                    child: InkWell(
                      onTap: enabled && !_saving ? _pickTime : null,
                      borderRadius: BorderRadius.circular(12),
                      child: _tile(
                        theme: theme,
                        child: Row(
                          children: [
                            Expanded(
                              child: Text('Time', style: _labelStyle(textColor)),
                            ),
                            Text(
                              _format(_time),
                              style: _labelStyle(textColor)
                                  .copyWith(fontWeight: FontWeight.normal),
                            ),
                            const SizedBox(width: 8),
                            Icon(Icons.arrow_forward_ios,
                                size: 16, color: textColor.withValues(alpha: 0.5)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (enabled && _sentToday)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
                      child: Text(
                        "Today's question has already been sent. "
                        'A new time applies from tomorrow.',
                        style: TextStyle(
                          fontFamily: 'Runtime',
                          fontSize: 13,
                          color: textColor.withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  _tile(
                    theme: theme,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text('24-hour clock', style: _labelStyle(textColor)),
                        ),
                        themedSwitch(_use24h, (v) => _setUse24h(v)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  TextStyle _labelStyle(Color color) => TextStyle(
        fontFamily: 'Runtime',
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: color,
      );

  Widget _tile({required ThemeData theme, required Widget child}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
      constraints: const BoxConstraints(minHeight: 56),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}
