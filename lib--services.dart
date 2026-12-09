import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fitbit_air/fitbit_air.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:notification_listener_service/notification_event.dart';
import 'package:notification_listener_service/notification_listener_service.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme.dart';

// ---------------------------------------------------------------- known apps

class KnownApp {
  const KnownApp(this.package, this.label, this.icon, this.color);
  final String package;
  final String label;
  final IconData icon;
  final Color color;
}

/// Main apps shown first in setup. "Show all apps" lists everything installed.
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
  KnownApp('com.instagram.android', 'Instagram', CupertinoIcons.camera_fill,
      Color(0xFFFF4FA3)),
  KnownApp('com.snapchat.android', 'Snapchat',
      CupertinoIcons.camera_viewfinder, Color(0xFFFFE600)),
];

KnownApp? knownAppFor(String pkg) {
  for (final a in knownApps) {
    if (a.package == pkg) return a;
  }
  return null;
}

class InstalledApp {
  const InstalledApp(this.package, this.label);
  final String package;
  final String label;
}

// --------------------------------------------------------------------- rules

class Rules {
  Rules({
    Map<String, int>? appPulses,
    Map<String, String>? labels,
    this.defaultPulses = 1,
    this.callsOn = true,
    this.screenOffOnly = false,
    this.quietOn = true,
    this.quietStart = 22 * 60 + 30,
    this.quietEnd = 7 * 60,
  })  : appPulses = appPulses ?? {},
        labels = labels ?? {};

  /// Stored in appPulses to mean "use the default vibration".
  static const useDefault = -1;

  /// package -> pulses (0 or absent = off, -1 = use default)
  final Map<String, int> appPulses;

  /// package -> display name, so apps can be named without a scan.
  final Map<String, String> labels;
  int defaultPulses;
  bool callsOn;
  bool screenOffOnly;
  bool quietOn;
  int quietStart; // minutes since midnight
  int quietEnd;

  bool isOn(String pkg) {
    final v = appPulses[pkg];
    return v != null && v != 0;
  }

  /// Raw setting (-1 = default) for the row subtitle.
  int rawFor(String pkg) => appPulses[pkg] ?? 0;

  int pulsesFor(String pkg) {
    final v = appPulses[pkg] ?? 0;
    return v == useDefault ? defaultPulses : v;
  }

  List<String> get enabledPackages =>
      appPulses.entries.where((e) => e.value != 0).map((e) => e.key).toList();

  int get enabledCount => enabledPackages.length;

  bool inQuiet(DateTime now) {
    if (!quietOn) return false;
    final m = now.hour * 60 + now.minute;
    return quietStart <= quietEnd
        ? (m >= quietStart && m < quietEnd)
        : (m >= quietStart || m < quietEnd);
  }

  Map<String, dynamic> toJson() => {
        'appPulses': appPulses,
        'labels': labels,
        'defaultPulses': defaultPulses,
        'callsOn': callsOn,
        'screenOffOnly': screenOffOnly,
        'quietOn': quietOn,
        'quietStart': quietStart,
        'quietEnd': quietEnd,
      };

  factory Rules.fromJson(Map<String, dynamic> j) => Rules(
        appPulses: (j['appPulses'] as Map? ?? {})
            .map((k, v) => MapEntry(k as String, (v as num).toInt())),
        labels: (j['labels'] as Map? ?? {})
            .map((k, v) => MapEntry(k as String, v as String)),
        defaultPulses: (j['defaultPulses'] as num?)?.toInt() ?? 1,
        callsOn: j['callsOn'] as bool? ?? true,
        screenOffOnly: j['screenOffOnly'] as bool? ?? false,
        quietOn: j['quietOn'] as bool? ?? true,
        quietStart: (j['quietStart'] as num?)?.toInt() ?? 22 * 60 + 30,
        quietEnd: (j['quietEnd'] as num?)?.toInt() ?? 7 * 60,
      );
}

// ----------------------------------------------------------------------- air

/// Reads dynamic values safely: the Air package's return types are not
/// something this app controls, so every field read is guarded.
T? _safe<T>(dynamic Function() read) {
  try {
    final v = read();
    return v is T ? v : null;
  } catch (_) {
    return null;
  }
}

class AirService {
  bool _busy = false;
  bool _licensesDone = false;

  /// The Air package asks apps that ship it to register its licences.
  Future<void> registerLicenses() async {
    if (_licensesDone) return;
    _licensesDone = true;
    try {
      final dynamic f = FitbitAir.registerLicenses;
      final dynamic r = f();
      if (r is Future) await r;
    } catch (_) {}
  }

  Future<bool> isPaired() async {
    try {
      return await FitbitAir.isAirPaired();
    } catch (_) {
      return false;
    }
  }

  /// "N pulses" = N taps with a short gap. Drops the request if the band is
  /// already busy so bursts of notifications don't pile up.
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

  /// Battery percentage and charger flag, or null if the band didn't answer.
  Future<({int? percent, bool? charging})?> readBattery() async {
    if (_busy) return null;
    _busy = true;
    try {
      final dynamic b =
          await FitbitAir.readBattery().timeout(const Duration(seconds: 20));
      int? pct = _safe<num>(() => b.percent)?.round();
      if (pct == null && b is num) pct = b.round();
      bool? chg = _safe<bool>(() => b.isCharging);
      chg ??= _safe<bool>(() => b.charging);
      chg ??= _safe<bool>(() => b.onCharger);
      chg ??= _safe<bool>(() => b.isOnCharger);
      return (percent: pct, charging: chg);
    } catch (_) {
      return null;
    } finally {
      _busy = false;
    }
  }

  /// Rough signal strength in dBm (about -100 far .. -40 very close).
  Future<int?> readRssi() async {
    if (_busy) return null;
    _busy = true;
    try {
      final dynamic r = await FitbitAir.readSignalStrength()
          .timeout(const Duration(seconds: 12));
      if (r is num) return r.round();
      return _safe<num>(() => r.dbm)?.round() ??
          _safe<num>(() => r.rssi)?.round();
    } catch (_) {
      return null;
    } finally {
      _busy = false;
    }
  }
}

// ------------------------------------------------------------ android bridge

class SystemBridge {
  static const _m = MethodChannel('air_ring/system');
  static const _calls = EventChannel('air_ring/calls');
  final Map<String, Uint8List?> _icons = {};

  Future<bool> isScreenOn() async {
    try {
      return await _m.invokeMethod<bool>('isScreenOn') ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<List<InstalledApp>> installedApps() async {
    try {
      final raw = await _m.invokeListMethod<Map<dynamic, dynamic>>('getApps');
      final out = <InstalledApp>[];
      for (final m in raw ?? <Map<dynamic, dynamic>>[]) {
        out.add(InstalledApp(m['package'] as String, m['label'] as String));
      }
      out.sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
      return out;
    } catch (_) {
      return [];
    }
  }

  Future<Uint8List?> icon(String pkg) async {
    if (_icons.containsKey(pkg)) return _icons[pkg];
    Uint8List? bytes;
    try {
      bytes = await _m.invokeMethod<Uint8List>('getIcon', {'package': pkg});
    } catch (_) {}
    _icons[pkg] = bytes;
    return bytes;
  }

  /// "ringing", "offhook" or "idle".
  Stream<String> callStates() =>
      _calls.receiveBroadcastStream().map((e) => e.toString());
}

// --------------------------------------------------------------- app state

class BuzzEntry {
  BuzzEntry({
    required this.pkg,
    required this.app,
    required this.title,
    required this.pulses,
    required this.at,
    this.quiet = false,
    this.note = '',
  });
  final String pkg;
  final String app;
  final String title;
  final int pulses;
  final DateTime at;

  /// True when the rules kept this one quiet (nothing was sent to the band).
  final bool quiet;
  final String note;

  Map<String, dynamic> toJson() => {
        'pkg': pkg,
        'app': app,
        'title': title,
        'pulses': pulses,
        'at': at.millisecondsSinceEpoch,
        'quiet': quiet,
        'note': note,
      };

  factory BuzzEntry.fromJson(Map<String, dynamic> j) => BuzzEntry(
        pkg: j['pkg'] as String? ?? '',
        app: j['app'] as String? ?? '',
        title: j['title'] as String? ?? '',
        pulses: (j['pulses'] as num?)?.toInt() ?? 1,
        at: DateTime.fromMillisecondsSinceEpoch((j['at'] as num).toInt()),
        quiet: j['quiet'] as bool? ?? false,
        note: j['note'] as String? ?? '',
      );
}

class AppState extends ChangeNotifier {
  Rules rules = Rules();
  final air = AirService();
  final sys = SystemBridge();

  bool ready = false;
  bool onboarded = false;
  BandColor band = BandColor.obsidian;

  bool airChecked = false;
  bool airPaired = false;
  bool bleGranted = false;
  bool notifAccess = false;
  bool postGranted = false;
  bool phoneGranted = false;
  bool relayOn = false;

  int? batteryPct;
  bool? charging;

  List<InstalledApp> apps = [];
  bool appsLoading = false;

  final List<BuzzEntry> history = [];

  StreamSubscription<ServiceNotificationEvent>? _sub;
  StreamSubscription<String>? _callSub;
  bool _ringing = false;
  final Map<String, DateTime> _lastBuzz = {};

  static const _kRules = 'rules_v2';
  static const _kRelay = 'relay_on';
  static const _kBand = 'band_v1';
  static const _kOnboarded = 'onboarded_v1';
  static const _kHistory = 'history_v1';

  // ------------------------------------------------------------- lifecycle

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();

    final raw = prefs.getString(_kRules);
    if (raw != null) {
      try {
        rules = Rules.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {}
    } else {
      // First run: a sensible starter set (same four as the setup screen).
      rules.appPulses['com.google.android.calendar'] = 2;
      for (final p in [
        'com.google.android.apps.messaging',
        'com.whatsapp',
        'org.thoughtcrime.securesms',
      ]) {
        rules.appPulses[p] = Rules.useDefault;
      }
    }

    final bi = prefs.getInt(_kBand) ?? 0;
    band = BandColor.values[bi.clamp(0, BandColor.values.length - 1)];
    AirTheme.band = band;
    onboarded = prefs.getBool(_kOnboarded) ?? false;

    final h = prefs.getString(_kHistory);
    if (h != null) {
      try {
        for (final e in jsonDecode(h) as List<dynamic>) {
          history.add(BuzzEntry.fromJson(e as Map<String, dynamic>));
        }
      } catch (_) {}
    }

    await air.registerLicenses();
    await refreshPermissions();
    ready = true;
    notifyListeners();

    if (onboarded && (prefs.getBool(_kRelay) ?? false)) {
      await setRelay(true);
    }
    if (onboarded) {
      // Fire and forget: reading the band can take a few seconds.
      unawaited(refreshAir());
    }
  }

  Future<void> completeOnboarding() async {
    onboarded = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kOnboarded, true);
    await saveRules();
    await setRelay(true);
    unawaited(refreshAir());
    notifyListeners();
  }

  Future<void> setBand(BandColor b) async {
    band = b;
    AirTheme.band = b;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kBand, b.index);
    notifyListeners();
  }

  // ----------------------------------------------------------- permissions

  Future<void> refreshPermissions() async {
    try {
      bleGranted = await Permission.bluetoothConnect.isGranted;
      postGranted = await Permission.notification.isGranted;
      phoneGranted = await Permission.phone.isGranted;
    } catch (_) {}
    try {
      notifAccess = await NotificationListenerService.isPermissionGranted();
    } catch (_) {}
    notifyListeners();
  }

  Future<void> requestBluetooth() async {
    try {
      await [Permission.bluetoothConnect, Permission.bluetoothScan].request();
      if (await Permission.bluetoothConnect.isPermanentlyDenied) {
        await openAppSettings();
      }
    } catch (_) {}
    await refreshPermissions();
    await checkAir();
  }

  Future<void> requestNotificationAccess() async {
    try {
      await NotificationListenerService.requestPermission();
    } catch (_) {}
    await refreshPermissions();
  }

  Future<void> requestPostNotifications() async {
    try {
      await Permission.notification.request();
      if (await Permission.notification.isPermanentlyDenied) {
        await openAppSettings();
      }
    } catch (_) {}
    await refreshPermissions();
  }

  Future<void> requestPhone() async {
    try {
      await Permission.phone.request();
      if (await Permission.phone.isPermanentlyDenied) {
        await openAppSettings();
      }
    } catch (_) {}
    await refreshPermissions();
    if (relayOn) _syncCalls();
  }

  // ------------------------------------------------------------------- air

  /// Pairing check only (fast).
  Future<void> checkAir() async {
    airPaired = await air.isPaired();
    airChecked = true;
    notifyListeners();
  }

  /// Pairing plus a battery read (slower, talks to the band).
  Future<void> refreshAir() async {
    await checkAir();
    if (!airPaired) return;
    final b = await air.readBattery();
    if (b != null) {
      batteryPct = b.percent ?? batteryPct;
      charging = b.charging ?? charging;
      notifyListeners();
    }
  }

  // ----------------------------------------------------------- apps / rules

  Future<void> loadApps({bool force = false}) async {
    if (appsLoading) return;
    if (apps.isNotEmpty && !force) return;
    appsLoading = true;
    notifyListeners();
    apps = await sys.installedApps();
    appsLoading = false;
    notifyListeners();
  }

  bool isInstalled(String pkg) => apps.any((a) => a.package == pkg);

  String labelFor(String pkg) {
    final k = knownAppFor(pkg);
    if (k != null) return k.label;
    final l = rules.labels[pkg];
    if (l != null) return l;
    for (final a in apps) {
      if (a.package == pkg) return a.label;
    }
    return pkg;
  }

  Future<void> saveRules() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kRules, jsonEncode(rules.toJson()));
    notifyListeners();
  }

  void _remember(String pkg, String? label) {
    if (label != null && label.isNotEmpty) rules.labels[pkg] = label;
  }

  Future<void> setAppEnabled(String pkg, String label, bool on) async {
    if (on) {
      rules.appPulses[pkg] = rules.rawFor(pkg) == 0 ? Rules.useDefault : rules.rawFor(pkg);
      _remember(pkg, label);
    } else {
      rules.appPulses[pkg] = 0;
    }
    await saveRules();
  }

  Future<void> setManyEnabled(List<InstalledApp> list, bool on) async {
    for (final a in list) {
      if (on) {
        if (rules.rawFor(a.package) == 0) {
          rules.appPulses[a.package] = Rules.useDefault;
        }
        _remember(a.package, a.label);
      } else {
        rules.appPulses[a.package] = 0;
      }
    }
    await saveRules();
  }

  /// n = -1 for "default vibration".
  Future<void> setAppPulses(String pkg, String label, int n) async {
    rules.appPulses[pkg] = n;
    _remember(pkg, label);
    await saveRules();
  }

  // ----------------------------------------------------------------- relay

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
      _syncCalls();
    } else {
      await _sub?.cancel();
      _sub = null;
      await _callSub?.cancel();
      _callSub = null;
      _ringing = false;
      relayOn = false;
    }
    await prefs.setBool(_kRelay, relayOn);
    notifyListeners();
  }

  /// Start or stop call detection to match the rule and the permission.
  void _syncCalls() {
    if (relayOn && rules.callsOn && phoneGranted) {
      if (_callSub != null) return;
      _callSub = sys.callStates().listen(
            _onCallState,
            onError: (Object _) {},
          );
    } else {
      _callSub?.cancel();
      _callSub = null;
      _ringing = false;
    }
  }

  Future<void> setCallsOn(bool on) async {
    if (on && !phoneGranted) await requestPhone();
    rules.callsOn = on;
    await saveRules();
    _syncCalls();
  }

  void _onCallState(String s) {
    if (s == 'ringing') {
      unawaited(_ring());
    } else {
      _ringing = false;
    }
  }

  /// Calls keep buzzing until the phone stops ringing (answered, declined or
  /// missed), with a safety limit of 45 seconds.
  Future<void> _ring() async {
    if (_ringing || !rules.callsOn) return;
    _ringing = true;
    final now = DateTime.now();
    if (rules.inQuiet(now)) {
      _log(BuzzEntry(
        pkg: 'call',
        app: 'Phone',
        title: 'Incoming call',
        pulses: 2,
        at: now,
        quiet: true,
        note: 'Quiet hours',
      ));
      _ringing = false;
      return;
    }
    final until = now.add(const Duration(seconds: 45));
    var logged = false;
    while (_ringing && DateTime.now().isBefore(until)) {
      final ok = await air.buzz(2);
      if (ok && !logged) {
        logged = true;
        _log(BuzzEntry(
          pkg: 'call',
          app: 'Phone',
          title: 'Rang until answered',
          pulses: 2,
          at: DateTime.now(),
        ));
      }
      await Future<void>.delayed(const Duration(milliseconds: 1800));
    }
    _ringing = false;
  }

  Future<void> _onNotification(ServiceNotificationEvent e) async {
    if (e.hasRemoved == true) return;
    final pkg = e.packageName ?? '';
    if (!rules.isOn(pkg)) return;

    final now = DateTime.now();
    final last = _lastBuzz[pkg];
    if (last != null && now.difference(last).inSeconds < 2) return;

    final label = labelFor(pkg);
    final pulses = rules.pulsesFor(pkg);

    if (rules.inQuiet(now)) {
      _log(BuzzEntry(
          pkg: pkg,
          app: label,
          title: e.title ?? '',
          pulses: pulses,
          at: now,
          quiet: true,
          note: 'Quiet hours'));
      return;
    }
    if (rules.screenOffOnly && await sys.isScreenOn()) {
      _log(BuzzEntry(
          pkg: pkg,
          app: label,
          title: e.title ?? '',
          pulses: pulses,
          at: now,
          quiet: true,
          note: 'Screen on'));
      return;
    }

    final sent = await air.buzz(pulses);
    if (!sent) return;
    _lastBuzz[pkg] = now;
    _log(BuzzEntry(
        pkg: pkg, app: label, title: e.title ?? '', pulses: pulses, at: now));
  }

  void _log(BuzzEntry e) {
    history.insert(0, e);
    if (history.length > 200) history.removeRange(200, history.length);
    notifyListeners();
    unawaited(_saveHistory());
  }

  Future<void> _saveHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          _kHistory, jsonEncode(history.map((e) => e.toJson()).toList()));
    } catch (_) {}
  }

  // ------------------------------------------------------------ statistics

  bool _today(DateTime t) {
    final n = DateTime.now();
    return t.year == n.year && t.month == n.month && t.day == n.day;
  }

  int get buzzesToday => history.where((e) => !e.quiet && _today(e.at)).length;
  int get quietToday => history.where((e) => e.quiet && _today(e.at)).length;

  List<int> get hourly {
    final b = List<int>.filled(24, 0);
    for (final e in history) {
      if (!e.quiet && _today(e.at)) b[e.at.hour]++;
    }
    return b;
  }

  /// Names of up to [n] enabled apps, e.g. "Calendar, Messages".
  String enabledSummary({int n = 2}) {
    final pk = rules.enabledPackages;
    if (pk.isEmpty) return 'None selected';
    final names = pk.take(n).map(labelFor).join(', ');
    final more = pk.length - n;
    return more > 0 ? '$names and $more more' : names;
  }

  @override
  void dispose() {
    _sub?.cancel();
    _callSub?.cancel();
    super.dispose();
  }
}
