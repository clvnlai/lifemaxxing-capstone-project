import 'package:flutter/material.dart';
import 'package:lifemaxxing/screens/health_widgets.dart';
import 'package:lifemaxxing/services/deadline_reminders.dart';
import 'package:lifemaxxing/services/notification_service.dart';

/// "Reminders" block on the Profile screen (FR11): daily check-in switch,
/// reminder time, deadline reminders switch and a test button. Settings are
/// saved on the device.
class RemindersSection extends StatefulWidget {
  const RemindersSection({super.key});

  @override
  State<RemindersSection> createState() => _RemindersSectionState();
}

class _RemindersSectionState extends State<RemindersSection> {
  final _svc = NotificationService.instance;
  final _deadlinesSvc = DeadlineReminders.instance;
  bool _loaded = false;
  bool _daily = true;
  bool _deadlines = true;
  TimeOfDay _time = NotificationService.defaultTime;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final daily = await _svc.dailyEnabled();
    final time = await _svc.dailyTime();
    final deadlines = await _deadlinesSvc.enabled();
    if (!mounted) return;
    setState(() {
      _daily = daily;
      _deadlines = deadlines;
      _time = time;
      _loaded = true;
    });
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(m)));
  }

  /// Asks for permission if needed; tells the user when it is blocked.
  Future<bool> _ensurePermission() async {
    final ok = await _svc.requestPermission();
    if (!ok) {
      _snack('Notifications are off for LifeMaxxing. '
          'Turn them on in Android Settings > Apps.');
    }
    return ok;
  }

  Future<void> _toggleDaily(bool on) async {
    if (on) await _ensurePermission();
    if (!mounted) return;
    setState(() => _daily = on);
    await _svc.setDaily(enabled: on, time: _time);
    if (!mounted) return;
    _snack(on
        ? 'Daily reminder set for ${_time.format(context)}'
        : 'Daily reminder off');
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: _time,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx).colorScheme.copyWith(primary: hInk),
        ),
        child: child!,
      ),
    );
    if (t == null || !mounted) return;
    setState(() => _time = t);
    await _svc.setDaily(enabled: _daily, time: t);
    if (_daily && mounted) {
      _snack('Daily reminder set for ${t.format(context)}');
    }
  }

  Future<void> _toggleDeadlines(bool on) async {
    if (on) await _ensurePermission();
    if (!mounted) return;
    setState(() => _deadlines = on);
    await _deadlinesSvc.setEnabled(on);
    _snack(on ? 'Deadline reminders on' : 'Deadline reminders off');
  }

  Future<void> _test() async {
    if (!await _ensurePermission()) return;
    await _svc.showTest();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text('Reminders',
              style: TextStyle(
                  color: hMuted, fontSize: 13, fontWeight: FontWeight.w600)),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.notifications_none),
          title: const Text('Daily check-in reminder'),
          subtitle: const Text('A short nudge to log your day'),
          value: _daily,
          activeThumbColor: Colors.white,
          activeTrackColor: hInk,
          onChanged: _loaded ? _toggleDaily : null,
        ),
        ListTile(
          leading: const Icon(Icons.schedule),
          title: const Text('Reminder time'),
          enabled: _loaded && _daily,
          trailing: Text(_time.format(context),
              style: TextStyle(
                  color: _daily ? hInk : hMuted,
                  fontWeight: FontWeight.w600)),
          onTap: _pickTime,
        ),
        SwitchListTile(
          secondary: const Icon(Icons.event_note_outlined),
          title: const Text('Deadline reminders'),
          subtitle: const Text('9:00 AM on the due date. Assignments also '
              'get one the day before.'),
          value: _deadlines,
          activeThumbColor: Colors.white,
          activeTrackColor: hInk,
          onChanged: _loaded ? _toggleDeadlines : null,
        ),
        ListTile(
          leading: const Icon(Icons.send_outlined),
          title: const Text('Send test notification'),
          subtitle: const Text('Shows one now'),
          onTap: _test,
        ),
      ],
    );
  }
}
