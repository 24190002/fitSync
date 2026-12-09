import 'dart:async';
import 'dart:convert';

import 'package:fitbit_air/fitbit_air.dart';
import 'package:flutter/cupertino.dart';
import 'package:health/health.dart';
import 'package:notification_listener_service/notification_event.dart';
import 'package:notification_listener_service/notification_listener_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ---------------------------------------------------------------- known apps

class KnownApp {
  const KnownApp(this.package, this.label, this.icon, this.color);
  final String package;
  final String label;
  final IconData icon;

  /// Each app keeps its own colour everywhere it appears.
  final Color color;
}

/// Starter list. Swap for an installed-apps picker later.
const knownApps = <KnownApp>[
  KnownApp('com.google.android.calendar', 'Calendar', CupertinoIcons.calendar,
      Color(0xFFFF9F0A)),
  KnownApp('com.google.android.apps.messaging', 'Messages',
      CupertinoIcons.chat_bubble_fill, Color(0xFF2DD4BF)),
  KnownApp('com.whatsapp', 'WhatsApp', CupertinoIcons.chat_bubble_2_fill,
      Color(0xFF25D366)),
  KnownApp('org.thoughtcrime.securesms', 'Signal',
      CupertinoIcons.lock_shield_fill, Color(0xFF3A76F0)),
  KnownApp('org.telegram.messenger', 'Telegram', CupertinoIcons.paperplane_fill,
      Color(0xFFB388FF)),
  KnownApp('com.google.android.gm', 'Gmail', CupertinoIcons.envelope_fill,
      Color(0xFFEA4335)),
  KnownApp('com.Slack', 'Slack', CupertinoIcons.number, Color(0xFFFFD60A)),
  KnownApp('com.instagram.android', 'Instagram', CupertinoIcons.camera_fill,
      Color(0xFFFF4FA3)),
];

String labelFor(String pkg) {
  for (final a in knownApps) {
    if (a.package == pkg) return a.label;
  }
  return pkg;
}

const _fallbackColors = <Color>[
  Color(0xFFFF6B6B),
  Color(0xFF4DD0E1),
  Color(0xFFFFB74D),
  Color(0xFF81C784),
  Color(0xFFBA68C8),
  Color(0xFF64B5F6),
];

Color colorFor(String pkg) {
  for (final a in knownApps) {
    if (a.package == pkg) return a.color;
  }
  var h = 0;
  for (final c in pkg.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return _fallbackColors[h % _fallbackColors.length];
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
  });
  final int steps;
  final double activeKcal;
  final int exerciseMin;
  final int? heartRate;
  final int sleepMin;
}

class Goals {
  static const double moveKcal = 500;
  static const double exerciseMin = 30;
  static const double steps = 10000;
}

class HealthService {
  final _health = Health();
  bool _configured = false;

  static const _types = <HealthDataType>[
    HealthDataType.STEPS,
    HealthDataType.ACTIVE_ENERGY_BURNED,
    HealthDataType.WORKOUT,
    HealthDataType.HEART_RATE,
    HealthDataType.SLEEP_ASLEEP,
  ];

  Future<void> _configure() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  Future<bool> requestAccess() async {
    await _configure();
    return await _health.requestAuthorization(
      _types,
      permissions: _types.map((_) => HealthDataAccess.READ).toList(),
    );
  }

  Future<DaySummary> today() async {
    await _configure();
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day);

    final steps = await _health.getTotalStepsInInterval(midnight, now) ?? 0;

    final points = await _health.getHealthDataFromTypes(
      startTime: midnight,
      endTime: now,
      types: const [
        HealthDataType.ACTIVE_ENERGY_BURNED,
        HealthDataType.WORKOUT,
        HealthDataType.HEART_RATE,
      ],
    );

    double kcal = 0;
    var exMin = 0;
    DateTime? lastHrTime;
    int? hr;
    for (final p in points) {
      final v = p.value;
      switch (p.type) {
        case HealthDataType.ACTIVE_ENERGY_BURNED:
          if (v is NumericHealthValue) kcal += v.numericValue.toDouble();
        case HealthDataType.WORKOUT:
          exMin += p.dateTo.difference(p.dateFrom).inMinutes;
        case HealthDataType.HEART_RATE:
          if (v is NumericHealthValue &&
              (lastHrTime == null || p.dateTo.isAfter(lastHrTime))) {
            lastHrTime = p.dateTo;
            hr = v.numericValue.round();
          }
        default:
          break;
      }
    }

    // Last night: from 18:00 yesterday until now.
    final sleepStart = midnight.subtract(const Duration(hours: 6));
    final sleepPoints = await _health.getHealthDataFromTypes(
      startTime: sleepStart,
      endTime: now,
      types: const [HealthDataType.SLEEP_ASLEEP],
    );
    var sleepMin = 0;
    for (final p in sleepPoints) {
      sleepMin += p.dateTo.difference(p.dateFrom).inMinutes;
    }

    return DaySummary(
      steps: steps,
      activeKcal: kcal,
      exerciseMin: exMin,
      heartRate: hr,
      sleepMin: sleepMin,
    );
  }
}

// --------------------------------------------------------------- app state

class RecentBuzz {
  RecentBuzz(this.app, this.title, this.pulses, this.at, this.color);
  final String app;
  final String title;
  final int pulses;
  final DateTime at;
  final Color color;
}

class AppState extends ChangeNotifier {
  Rules rules = Rules();
  final air = AirService();
  final healthSvc = HealthService();

  DaySummary summary = const DaySummary();
  bool healthReady = false;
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
      // First run: a sensible starter set.
      for (final p in [
        'com.google.android.calendar',
        'com.google.android.apps.messaging',
        'com.whatsapp',
        'org.thoughtcrime.securesms',
      ]) {
        rules.appPulses[p] = p.contains('calendar') ? 2 : 1;
      }
    }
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
    try {
      summary = await healthSvc.today();
      healthReady = true;
      healthError = null;
    } catch (e) {
      healthError = e.toString();
    }
    notifyListeners();
  }

  Future<void> connectHealth() async {
    try {
      final ok = await healthSvc.requestAccess();
      if (!ok) {
        healthError = 'Health Connect permission was not granted.';
        notifyListeners();
        return;
      }
      await refreshHealth();
    } catch (e) {
      healthError = e.toString();
      notifyListeners();
    }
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
    recent.insert(
        0,
        RecentBuzz(labelFor(pkg), e.title ?? '', pulses, DateTime.now(),
            colorFor(pkg)));
    if (recent.length > 20) recent.removeLast();
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
