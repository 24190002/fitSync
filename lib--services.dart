import 'dart:async';
import 'dart:convert';

import 'package:fitbit_air/fitbit_air.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme.dart';

// ------------------------------------------------------------------ apps

class KnownApp {
  const KnownApp(this.package, this.label, this.icon, this.color);
  final String package;
  final String label;
  final IconData icon;
  final Color color;
}

/// The main apps, each with its own colour everywhere it appears.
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
  KnownApp('com.snapchat.android', 'Snapchat', CupertinoIcons.sparkles,
      Color(0xFFFFE600)),
  KnownApp('com.instagram.android', 'Instagram', CupertinoIcons.camera_fill,
      Color(0xFFFF4FA3)),
];

const phoneColor = Color(0xFFB8F34B);

const _fallbackColors = <Color>[
  Color(0xFFFF6B6B),
  Color(0xFF4DD0E1),
  Color(0xFFFFB74D),
  Color(0xFF81C784),
  Color(0xFFBA68C8),
  Color(0xFF64B5F6),
];

KnownApp? knownFor(String pkg) {
  for (final a in knownApps) {
    if (a.package == pkg) return a;
  }
  return null;
}

Color colorFor(String pkg) {
  if (pkg == 'call') return phoneColor;
  final k = knownFor(pkg);
  if (k != null) return k.color;
  var h = 0;
  for (final c in pkg.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return _fallbackColors[h % _fallbackColors.length];
}

IconData iconFor(String pkg) {
  if (pkg == 'call') return CupertinoIcons.phone_fill;
  return knownFor(pkg)?.icon ?? CupertinoIcons.app_badge_fill;
}

String patternName(int pulses) => switch (pulses) {
      1 => 'Single',
      2 => 'Heartbeat',
      3 => 'Triple',
      4 => 'Four pulses',
      _ => 'Long buzz',
    };

// ------------------------------------------------------------------ rules

class Rules {
  Rules({
    Map<String, int>? appPulses,
    Map<String, String>? appLabels,
    this.defaultPulses = 1,
    this.quietOn = true,
    this.quietStart = 22 * 60,
    this.quietEnd = 7 * 60,
    this.callsOn = true,
    this.callStyle = 'heartbeat',
    this.alertsOn = true,
  })  : appPulses = appPulses ?? {},
        appLabels = appLabels ?? {};

  final Map<String, int> appPulses;
  final Map<String, String> appLabels;
  int defaultPulses;
  bool quietOn;
  int quietStart;
  int quietEnd;
  bool callsOn;
  bool alertsOn;

  /// 'heartbeat' (two quick pulses, repeating) or 'steady'.
  String callStyle;

  Map<String, Object?> toJson() => {
        'appPulses': appPulses,
        'appLabels': appLabels,
        'defaultPulses': defaultPulses,
        'quietOn': quietOn,
        'quietStart': quietStart,
        'quietEnd': quietEnd,
        'callsOn': callsOn,
        'callStyle': callStyle,
        'alertsOn': alertsOn,
      };

  factory Rules.fromJson(Map<String, dynamic> j) => Rules(
        appPulses: (j['appPulses'] as Map?)
                ?.map((k, v) => MapEntry(k as String, (v as num).toInt())) ??
            {},
        appLabels: (j['appLabels'] as Map?)
                ?.map((k, v) => MapEntry(k as String, v as String)) ??
            {},
        defaultPulses: (j['defaultPulses'] as num?)?.toInt() ?? 1,
        quietOn: j['quietOn'] as bool? ?? true,
        quietStart: (j['quietStart'] as num?)?.toInt() ?? 22 * 60,
        quietEnd: (j['quietEnd'] as num?)?.toInt() ?? 7 * 60,
        callsOn: j['callsOn'] as bool? ?? true,
        callStyle: j['callStyle'] as String? ?? 'heartbeat',
        alertsOn: j['alertsOn'] as bool? ?? true,
      );

  int get enabledCount => appPulses.values.where((v) => v > 0).length;
}

class InstalledApp {
  InstalledApp(this.package, this.label);
  final String package;
  final String label;
}

class RecentBuzz {
  RecentBuzz(this.pkg, this.app, this.pulses, this.ok, this.call, this.at);
  final String pkg;
  final String app;
  final int pulses;
  final bool ok;
  final bool call;
  final DateTime at;
}

// ------------------------------------------------------------------ Air commands

/// One notification buzz. A single pulse keeps the wearer's strength; more
/// pulses share one secure session so they land close together.
Future<void> performBuzz(int pulses) async {
  if (pulses <= 1) {
    await FitbitAir.tap();
    return;
  }
  await FitbitAir.ring(
    pulses: pulses,
    gap: Duration(milliseconds: pulses == 2 ? 300 : 400),
    maximum: const Duration(seconds: 20),
  );
}

// ------------------------------------------------------------------ state

class AppState extends ChangeNotifier {
  static const _native = MethodChannel('air_ring/native');

  Rules rules = Rules();
  BandColor band = BandColor.mint;
  bool loaded = false;
  bool onboarded = false;

  bool relayOn = false;
  bool notificationAccess = false;
  bool bluetoothOk = false;
  bool postNotificationsOk = false;
  bool phoneOk = false;
  bool? airPaired;
  int buzzesToday = 0;
  List<RecentBuzz> recent = [];
  List<InstalledApp> installed = [];

  int? batteryPercent;
  bool? onCharger;
  bool batteryBusy = false;
  String? batteryError;

  bool ringing = false;
  Timer? _poll;
  SharedPreferences? _prefs;

  Color get accent => band.accent;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString('rules_v2');
    if (raw != null) {
      try {
        rules = Rules.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        rules = Rules();
      }
    }
    onboarded = _prefs!.getBool('onboarded') ?? false;
    final bandIndex = _prefs!.getInt('band') ?? 0;
    band = BandColor.values[bandIndex.clamp(0, BandColor.values.length - 1)];
    AirColors.accent = band.accent;
    loaded = true;
    notifyListeners();
    await refreshNative();
    unawaited(loadInstalled());
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => refreshNative());
    if (bluetoothOk) unawaited(checkAir());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  // ---- native status

  Future<void> refreshNative() async {
    try {
      final s = Map<String, Object?>.from(
          await _native.invokeMethod<Map>('status') ?? const {});
      notificationAccess = s['notificationAccess'] == true;
      relayOn = s['relayRunning'] == true;
      bluetoothOk = s['bluetooth'] == true;
      postNotificationsOk = s['postNotifications'] == true;
      phoneOk = s['phone'] == true;
      buzzesToday = (s['buzzesToday'] as int?) ?? 0;
      final list = jsonDecode((s['history'] as String?) ?? '[]') as List;
      recent = [
        for (final e in list)
          RecentBuzz(
            (e['pkg'] as String?) ?? '',
            (e['app'] as String?) ?? '',
            (e['pulses'] as num?)?.toInt() ?? 0,
            e['ok'] == true,
            e['call'] == true,
            DateTime.fromMillisecondsSinceEpoch((e['at'] as num).toInt()),
          ),
      ];
    } catch (_) {
      // Keep the last known values.
    }
    notifyListeners();
  }

  Future<void> loadInstalled() async {
    try {
      final list = await _native.invokeMethod<List>('installedApps') ?? const [];
      installed = [
        for (final e in list)
          InstalledApp(e['package'] as String, e['label'] as String),
      ];
      notifyListeners();
    } catch (_) {}
  }

  // ---- permissions

  Future<bool> requestPermission(String kind) async {
    try {
      final ok = await _native.invokeMethod<bool>('requestPermission', {'kind': kind});
      await refreshNative();
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openNotificationAccess() async {
    try {
      await _native.invokeMethod<void>('openNotificationAccess');
    } catch (_) {}
  }

  Future<bool> checkAir() async {
    try {
      airPaired = await FitbitAir.isAirPaired();
    } on FitbitAirException {
      airPaired = false;
    } catch (_) {
      airPaired = false;
    }
    notifyListeners();
    return airPaired == true;
  }

  // ---- relay

  Future<String?> setRelay(bool on) async {
    if (on) {
      if (!notificationAccess) return 'Allow notification access first.';
      if (!bluetoothOk) return 'Allow Bluetooth access first.';
      try {
        await _native.invokeMethod<bool>('startRelay');
      } catch (e) {
        return 'Could not start the relay.';
      }
    } else {
      try {
        await _native.invokeMethod<bool>('stopRelay');
      } catch (_) {}
    }
    await _prefs?.setBool('relay_on', on);
    relayOn = on;
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await refreshNative();
    return null;
  }

  // ---- rules

  Future<void> saveRules() async {
    await _prefs?.setString('rules_v2', jsonEncode(rules.toJson()));
    notifyListeners();
  }

  void setApp(String pkg, String label, int pulses) {
    rules.appPulses[pkg] = pulses;
    rules.appLabels[pkg] = label;
    saveRules();
  }

  Future<void> setBand(BandColor b) async {
    band = b;
    AirColors.accent = b.accent;
    await _prefs?.setInt('band', b.index);
    notifyListeners();
  }

  Future<void> finishOnboarding() async {
    onboarded = true;
    await _prefs?.setBool('onboarded', true);
    notifyListeners();
  }

  // ---- talking to the Air. With the relay running its worker owns the Air.

  Future<Object?> _worker(String method, [Map<String, Object?>? args]) =>
      _native.invokeMethod<Object?>('worker', {'method': method, 'args': args});

  /// Returns null on success, otherwise a short message.
  Future<String?> testBuzz([int? pulses]) async {
    final n = pulses ?? rules.defaultPulses;
    try {
      if (relayOn) {
        await _worker('buzz', {
          'pulses': n,
          'expiresAt': DateTime.now().add(const Duration(seconds: 30)).millisecondsSinceEpoch,
        });
      } else {
        await performBuzz(n);
      }
      return null;
    } on FitbitAirException catch (e) {
      return e.message;
    } on PlatformException catch (e) {
      return e.message ?? e.code;
    } catch (e) {
      return '$e';
    }
  }

  Future<void> readBattery() async {
    if (batteryBusy) return;
    batteryBusy = true;
    batteryError = null;
    notifyListeners();
    try {
      if (relayOn) {
        final r = Map<String, Object?>.from(
            await _worker('readBattery') as Map);
        batteryPercent = r['percent'] as int?;
        onCharger = r['onCharger'] as bool?;
      } else {
        final b = await FitbitAir.readBattery();
        batteryPercent = b.percent;
        onCharger = b.onCharger;
      }
    } on FitbitAirException catch (e) {
      batteryError = e.message;
    } on PlatformException catch (e) {
      batteryError = e.message ?? e.code;
    } catch (e) {
      batteryError = '$e';
    }
    batteryBusy = false;
    notifyListeners();
  }

  Future<void> findRing(bool start) async {
    try {
      if (start) {
        ringing = true;
        notifyListeners();
        if (relayOn) {
          await _worker('ring', {'gapMillis': 800, 'maxMillis': 30000});
        } else {
          await FitbitAir.ring(
            gap: const Duration(milliseconds: 800),
            maximum: const Duration(seconds: 30),
          );
        }
      } else {
        if (relayOn) {
          await _worker('stopRing');
        } else {
          await FitbitAir.stopRing();
        }
      }
    } catch (_) {
      // The ring ends on its own after 30 seconds.
    }
    if (!start || ringing) {
      ringing = false;
      notifyListeners();
    }
  }
}
