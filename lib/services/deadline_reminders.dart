import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:lifemaxxing/services/data_service.dart';
import 'package:lifemaxxing/services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

/// Deadline reminders for tasks and assignments (FR11).
///
/// Rather than hooking every place that saves an item (Plan screen, Magic box,
/// sample data, Undo...), this watches the tasks and assignments collections
/// while a user is signed in and keeps the scheduled notifications in step:
///  * open item with a due date: "Due today" at 9:00 AM on the due date;
///    assignments also get "Due tomorrow" at 9:00 AM the day before
///  * completed, deleted or re-dated items: their old notifications are
///    cancelled; Undo of a delete restores the doc, so they come back
///  * times already in the past are never scheduled
class DeadlineReminders {
  DeadlineReminders._();
  static final instance = DeadlineReminders._();

  static const _kEnabled = 'reminders.deadlines.enabled';
  static const _payloadPrefix = 'deadline|';
  static const _hour = 9; // 9:00 AM
  static const _max = 60; // stay far below Android's 500-alarm limit

  final _svc = NotificationService.instance;
  StreamSubscription<User?>? _authSub;
  final _subs = <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];
  final _docs = <String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>{};
  Timer? _debounce;
  Future<void> _running = Future.value();

  /// Call once after NotificationService.init().
  void start() {
    _authSub ??= FirebaseAuth.instance.authStateChanges().listen(_onAuth);
  }

  void _onAuth(User? user) {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _docs.clear();
    if (user == null) {
      // Signed out: don't leave another account's deadlines on the device.
      _queueSync();
      return;
    }
    for (final c in ['tasks', 'assignments']) {
      _subs.add(DataService(c).streamAll().listen(
        (snap) {
          _docs[c] = snap.docs;
          _queueSync();
        },
        onError: (Object e) => debugPrint('Deadline reminders ($c): $e'),
      ));
    }
  }

  Future<bool> enabled() async =>
      (await SharedPreferences.getInstance()).getBool(_kEnabled) ?? true;

  Future<void> setEnabled(bool on) async {
    await (await SharedPreferences.getInstance()).setBool(_kEnabled, on);
    _queueSync(now: true);
  }

  /// Collapses bursts of changes (e.g. loading sample data) into one sync,
  /// and never runs two syncs at the same time.
  void _queueSync({bool now = false}) {
    _debounce?.cancel();
    _debounce = Timer(Duration(milliseconds: now ? 0 : 600), () {
      _running = _running.then((_) => _sync()).catchError(
          (Object e) => debugPrint('Deadline sync failed: $e'));
    });
  }

  Future<void> _sync() async {
    if (!_svc.isReady) return;
    final wanted = <int, _Planned>{};
    final signedIn = FirebaseAuth.instance.currentUser != null;
    if (signedIn && await enabled()) {
      for (final p in _plan()) {
        wanted[p.id] = p;
      }
    }

    final pending = await _svc.pending();
    // Cancel deadline notifications that are no longer wanted.
    for (final p in pending.values) {
      final isDeadline = p.payload?.startsWith(_payloadPrefix) ?? false;
      if (isDeadline && !wanted.containsKey(p.id)) await _svc.cancel(p.id);
    }
    // Schedule new or changed ones. The payload holds the time, so an item
    // that is unchanged is left alone.
    for (final w in wanted.values) {
      final existing = pending[w.id];
      if (existing != null &&
          existing.payload == w.payload &&
          existing.title == w.title &&
          existing.body == w.body) {
        continue;
      }
      await _svc.scheduleDeadline(
          id: w.id, at: w.at, title: w.title, body: w.body, payload: w.payload);
    }
  }

  /// Works out every future deadline notification from the current docs.
  List<_Planned> _plan() {
    final now = tz.TZDateTime.now(tz.local);
    final out = <_Planned>[];
    for (final entry in _docs.entries) {
      final isTask = entry.key == 'tasks';
      for (final d in entry.value) {
        final m = d.data();
        final ts = m['dueDate'];
        if (m['done'] == true || ts is! Timestamp) continue;
        final title = ((m['title'] ?? '') as String).trim();
        if (title.isEmpty) continue;
        final subject = ((m['subject'] ?? '') as String).trim();
        final due = ts.toDate();
        final kindLabel = isTask
            ? 'Task'
            : (subject.isEmpty ? 'Assignment' : 'Assignment for $subject');

        void add(String kind, int dayOffset, String heading) {
          final at = tz.TZDateTime(
              tz.local, due.year, due.month, due.day + dayOffset, _hour);
          if (!at.isAfter(now)) return; // never in the past
          out.add(_Planned(
            id: stableId('${entry.key}/${d.id}/$kind'),
            at: at,
            title: '$heading: $title',
            body: '$kindLabel. Tap to open LifeMaxxing.',
            payload: '$_payloadPrefix${entry.key}/${d.id}/$kind|'
                '${at.toIso8601String()}',
          ));
        }

        add('due', 0, 'Due today');
        if (!isTask) add('before', -1, 'Due tomorrow');
      }
    }
    out.sort((a, b) => a.at.compareTo(b.at));
    return out.take(_max).toList();
  }

  /// Stable 31-bit notification id from a Firestore path (FNV-1a hash).
  /// Kept above 1000 so it never clashes with the daily check-in ids.
  @visibleForTesting
  static int stableId(String key) {
    var h = 0x811c9dc5;
    for (final c in key.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return 1000 + (h % 0x7FFFF000);
  }
}

class _Planned {
  final int id;
  final tz.TZDateTime at;
  final String title;
  final String body;
  final String payload;
  _Planned({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
    required this.payload,
  });
}
