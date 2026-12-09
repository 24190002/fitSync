import 'dart:async';
import 'dart:convert';

import 'package:fitbit_air/fitbit_air.dart';
import 'package:flutter/cupertino.dart';
import 'package:notification_listener_service/notification_event.dart';
import 'package:notification_listener_service/notification_listener_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'google_health.dart';

// ---------------------------------------------------------------- known apps

class KnownApp {
  const KnownApp(this.package, this.label, this.icon);
  final String package;
  final String label;
  final IconData icon;
}

/// Starter list. Swap for an installed-apps picker later.
const knownApps = <KnownApp>[
  KnownApp('com.google.android.calendar', 'Calendar', CupertinoIcons.calendar),
  KnownApp('com.google.android.apps.messaging', 'Messages',
      CupertinoIcons.chat_bubble_fill),
  KnownApp('com.whatsapp', 'WhatsApp', CupertinoIcons.chat_bubble_2_fill),
  KnownApp('org.thoughtcrime.securesms', 'Signal',
      CupertinoIcons.lock_shield_fill),
  KnownApp('org.telegram.messenger', 'Telegram', CupertinoIcons.paperplane_fill),
  KnownApp('com.google.android.gm', 'Gmail', CupertinoIcons.envelope_fill),
  KnownApp('com.Slack', 'Slack', CupertinoIcons.number),
  KnownApp('com.instagram.android', 'Instagram', CupertinoIcons.camera_fill),
];

String labelFor(String pkg) {
  for (final a in knownApps) {
    if (a.package == pkg) return a.label;
  }
  return pkg;
}

// --------------------------------------------------------------------- rules

class Rules {
  Rules({
    Map<String, int>? appPulses,
    this.defaultPulses = 1,
    this.quietOn = true,
    this.quietStart = 22 * 60,
    this.quietEnd = 7 * 60,
  }) : appPulses = appPulses ?? {};

  /// package -> pulses (0 or absent = off)
  final Map<String, int> appPulses;
  int defaultPulses;
  bool quietOn;
  int quietStart; // minutes since midnight
  int quietEnd;

  bool inQuiet(DateTime now) {
    if (!quietOn) return false;
    final m = now.hour * 60 + now.minute;
    return quietStart <= quietEnd
        ? (m >= quietStart && m < quietEnd)
        : (m >= quietStart || m < quietEnd);
  }

  int get enabledCount => appPulses.values.where((v) => v > 0).length;

  Map<String, dynamic> toJson() => {
        'appPulses': appPulses,
        'defaultPulses': defaultPulses,
        'quietOn': quietOn,
        'quietStart': quietStart,
        'quietEnd': quietEnd,
      };

  factory Rules.fromJson(Map<String, dynamic> j) => Rules(
        appPulses: (j['appPulses'] as Map? ?? {})
            .map((k, v) => MapEntry(k as String, v as int)),
        defaultPulses: j['defaultPulses'] as int? ?? 1,
        quietOn: j['quietOn'] as bool? ?? true,
        quietStart: j['quietStart'] as int? ?? 22 * 60,
        quietEnd: j['quietEnd'] as int? ?? 7 * 60,
      );
}

// ----------------------------------------------------------------------- air

class AirService {
  bool _busy = false;

  Future<bool> isPaired() async {
    try {
      return await FitbitAir.isAirPaired();
    } catch (_) {
      return false;
    }
  }

  /// "N pulses" = N taps with a short gap. Drops the request if one is
  /// already playing so bursts of notifications don't pile up on the band.
  Future<bool> buzz(int pulses) async {
    if (_busy) return false;
    _busy = true;
    try {
      for (var i = 0; i < pulses; i++) {
        await FitbitAir.tap();
        if (i < pulses - 1) {
          await Future<void>.delayed(const Duration(milliseconds: 450));
        }
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      _busy = false;
    }
  }
}

// -------------------------------------------------------------------- health

class DaySummary {
  const DaySummary({
    this.steps = 0,
    this.activeKcal = 0,
    this.exerciseMin = 0,
    this.heartRate,
    this.sleepMin = 0,
    this.errors = const [],
  });
  final int steps;
  final double activeKcal;
  final int exerciseMin;
  final int? heartRate;
  final int sleepMin;
  final List<String> errors;
}

class Goals {
  static const double moveKcal = 500;
  static const double exerciseMin = 30;
  static const double steps = 10000;
}

// --------------------------------------------------------------- app state

class RecentBuzz {
  RecentBuzz(this.app, this.title, this.pulses, this.at);
  final String app;
  final String title;
  final int pulses;
  final DateTime at;
}

class AppState extends ChangeNotifier {
  Rules rules = Rules();
  final air = AirService();
  final gh = GoogleHealthClient();

  DaySummary summary = const DaySummary();
  bool ghBusy = false;
  bool get healthReady => gh.signedIn;
  bool airPaired = false;
  bool notifAccess = false;
  bool relayOn = false;
  String? healthError;
  int buzzesToday = 0;
  final List<RecentBuzz> recent = [];
  StreamSubscription<ServiceNotificationEvent>? _sub;

  static const _kRules = 'rules_v1';
  static const _kRelay = 'relay_on';

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kRules);
    if (raw != null) {
      rules = Rules.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } else {
      // First run: sensible defaults like the Air Relay screenshots.
      for (final p in [
        'com.google.android.calendar',
        'com.google.android.apps.messaging',
        'com.whatsapp',
        'org.thoughtcrime.securesms',
      ]) {
        rules.appPulses[p] = p.contains('calendar') ? 2 : 1;
      }
    }
    await gh.load();
    airPaired = await air.isPaired();
    try {
      notifAccess = await NotificationListenerService.isPermissionGranted();
    } catch (_) {}
    notifyListeners();

    if (prefs.getBool(_kRelay) ?? false) {
      await setRelay(true);
    }
    await refreshHealth();
  }

  Future<void> saveRules() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kRules, jsonEncode(rules.toJson()));
    notifyListeners();
  }

  Future<void> refreshHealth() async {
    if (!gh.signedIn) {
      notifyListeners();
      return;
    }
    ghBusy = true;
    notifyListeners();
    try {
      final r = await gh.fetchToday();
      summary = DaySummary(
        steps: r.steps ?? 0,
        activeKcal: r.activeKcal ?? 0,
        exerciseMin: r.exerciseMin ?? 0,
        heartRate: r.heartRate,
        sleepMin: r.sleepMin ?? 0,
        errors: r.errors,
      );
      healthError = null;
    } catch (e) {
      healthError = e.toString();
    }
    ghBusy = false;
    notifyListeners();
  }

  Future<void> saveGhCredentials(String id, String secret) async {
    await gh.saveCredentials(id.trim(), secret.trim());
    notifyListeners();
  }

  Future<void> signInGoogle() async {
    final before = gh.refreshToken;
    ghBusy = true;
    healthError = null;
    notifyListeners();
    try {
      await gh.signIn();
    } catch (e) {
      if (gh.refreshToken != null && gh.refreshToken != before) {
        // Finished by pasting the browser address; that path refreshes data.
        ghBusy = false;
        notifyListeners();
        return;
      }
      healthError = e.toString();
      ghBusy = false;
      notifyListeners();
      return;
    }
    ghBusy = false;
    await refreshHealth();
  }

  Future<void> finishWithUrl(String url) async {
    ghBusy = true;
    healthError = null;
    notifyListeners();
    try {
      await gh.completeWithUrl(url);
    } catch (e) {
      healthError = e.toString();
      ghBusy = false;
      notifyListeners();
      return;
    }
    ghBusy = false;
    await refreshHealth();
  }

  Future<void> signOutGoogle() async {
    await gh.signOut();
    summary = const DaySummary();
    healthError = null;
    notifyListeners();
  }

  Future<void> refreshAir() async {
    airPaired = await air.isPaired();
    notifyListeners();
  }

  Future<void> requestNotificationAccess() async {
    try {
      await NotificationListenerService.requestPermission();
      notifAccess = await NotificationListenerService.isPermissionGranted();
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setRelay(bool on) async {
    final prefs = await SharedPreferences.getInstance();
    if (on) {
      if (!notifAccess) await requestNotificationAccess();
      if (!notifAccess) {
        relayOn = false;
        await prefs.setBool(_kRelay, false);
        notifyListeners();
        return;
      }
      await _sub?.cancel();
      _sub = NotificationListenerService.notificationsStream
          .listen(_onNotification);
      relayOn = true;
    } else {
      await _sub?.cancel();
      _sub = null;
      relayOn = false;
    }
    await prefs.setBool(_kRelay, relayOn);
    notifyListeners();
  }

  Future<void> _onNotification(ServiceNotificationEvent e) async {
    if (e.hasRemoved == true) return;
    final pkg = e.packageName ?? '';
    final pulses = rules.appPulses[pkg] ?? 0;
    if (pulses <= 0) return;
    if (rules.inQuiet(DateTime.now())) return;
    final sent = await air.buzz(pulses);
    if (!sent) return;
    buzzesToday++;
    recent.insert(0, RecentBuzz(labelFor(pkg), e.title ?? '', pulses, DateTime.now()));
    if (recent.length > 20) recent.removeLast();
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
