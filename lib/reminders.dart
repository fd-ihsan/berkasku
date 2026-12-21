import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'security.dart';
import 'storage.dart';

/// Pengingat masa berlaku: notifikasi jam 08.00 pada 30, 7, 1 hari sebelum
/// dan pada hari berakhirnya. Semua dijadwalkan di HP, tanpa internet.
class Reminders {
  Reminders(this.store, this.sec);

  final Store store;
  final Security sec;
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  static const List<int> _daysBefore = [30, 7, 1, 0];
  static const String _channel = 'expiry';

  bool _ready = false;
  Timer? _debounce;

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channel,
      'Masa berlaku berkas',
      channelDescription: 'Pengingat sebelum SIM, STNK, dan berkas lain berakhir',
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_stat_notify',
      visibility: NotificationVisibility.private,
    ),
  );

  Future<void> init() async {
    try {
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.UTC);
      await _plugin.initialize(
        const InitializationSettings(android: AndroidInitializationSettings('ic_stat_notify')),
      );
      _ready = true;
    } catch (_) {
      _ready = false;
    }
    store.addListener(scheduleSoon);
    sec.addListener(scheduleSoon);
    scheduleSoon();
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Minta izin notifikasi (Android 13+). True jika diizinkan.
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    try {
      return (await _android?.requestNotificationsPermission()) ?? false;
    } catch (_) {
      return false;
    }
  }

  void scheduleSoon() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), reschedule);
  }

  int _id(String docId, int k) {
    var h = 0;
    for (final c in docId.codeUnits) {
      h = (h * 31 + c) & 0xFFFFFF;
    }
    return h * 8 + k;
  }

  Future<void> reschedule() async {
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
      if (!sec.remindersOn) return;
      final now = DateTime.now();
      final many = store.profiles.length > 1;
      for (final d in store.docs) {
        final e = d.expiry;
        if (e == null) continue;
        final day = DateTime(e.year, e.month, e.day, 8);
        final who = many
            ? ' (${store.profiles.firstWhere((p) => p.id == d.profileId, orElse: () => store.profiles.first).name})'
            : '';
        for (var k = 0; k < _daysBefore.length; k++) {
          final when = day.subtract(Duration(days: _daysBefore[k]));
          if (!when.isAfter(now)) continue;
          final n = _daysBefore[k];
          await _plugin.zonedSchedule(
            _id(d.id, k),
            n == 0 ? 'Berkas berakhir hari ini' : 'Masa berlaku segera habis',
            n == 0 ? '${d.title}$who berakhir hari ini.' : '${d.title}$who berakhir $n hari lagi.',
            tz.TZDateTime.from(when, tz.UTC),
            _details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
        }
      }
    } catch (_) {}
  }

  Future<void> showTest() async {
    if (!_ready) return;
    await _plugin.show(
      1,
      'Tes pengingat',
      'Pengingat masa berlaku berfungsi.',
      _details,
    );
  }
}
