import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class HealthApiException implements Exception {
  HealthApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class GhSnapshot {
  GhSnapshot({
    this.steps,
    this.activeKcal,
    this.exerciseMin,
    this.heartRate,
    this.sleepMin,
    this.errors = const [],
  });
  final int? steps;
  final double? activeKcal;
  final int? exerciseMin;
  final int? heartRate;
  final int? sleepMin;
  final List<String> errors;
}

/// Talks to the Google Health API (v4) with a personal OAuth client.
class GoogleHealthClient {
  static const redirectPort = 8765;
  static const redirectUri = 'http://127.0.0.1:8765/';
  static const _base = 'https://health.googleapis.com/v4';
  static const _scopes = [
    'https://www.googleapis.com/auth/googlehealth.activity_and_fitness.readonly',
    'https://www.googleapis.com/auth/googlehealth.health_metrics_and_measurements.readonly',
    'https://www.googleapis.com/auth/googlehealth.sleep.readonly',
  ];

  String clientId = '';
  String clientSecret = '';
  String? refreshToken;
  String? _accessToken;
  HttpServer? _server;
  DateTime _accessExpiry = DateTime.fromMillisecondsSinceEpoch(0);

  bool get hasCredentials => clientId.isNotEmpty && clientSecret.isNotEmpty;
  bool get signedIn => refreshToken != null;

  // ------------------------------------------------------------- storage

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    clientId = p.getString('gh_client_id') ?? '';
    clientSecret = p.getString('gh_client_secret') ?? '';
    refreshToken = p.getString('gh_refresh_token');
  }

  Future<void> saveCredentials(String id, String secret) async {
    clientId = id;
    clientSecret = secret;
    final p = await SharedPreferences.getInstance();
    await p.setString('gh_client_id', id);
    await p.setString('gh_client_secret', secret);
  }

  Future<void> signOut() async {
    refreshToken = null;
    _accessToken = null;
    final p = await SharedPreferences.getInstance();
    await p.remove('gh_refresh_token');
  }

  Future<void> _saveRefresh() async {
    final p = await SharedPreferences.getInstance();
    if (refreshToken == null) {
      await p.remove('gh_refresh_token');
    } else {
      await p.setString('gh_refresh_token', refreshToken!);
    }
  }

  // ---------------------------------------------------------------- auth

  String _randomString(int n) {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final r = Random.secure();
    return List.generate(n, (_) => chars[r.nextInt(chars.length)]).join();
  }

  /// Opens the system browser for Google sign-in and catches the redirect on
  /// a loopback server inside the app.
  Future<void> signIn() async {
    if (!hasCredentials) {
      throw HealthApiException('Enter your client ID and client secret first.');
    }
    final state = _randomString(24);

    HttpServer server;
    try {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, redirectPort);
    } catch (e) {
      throw HealthApiException('Could not listen on port $redirectPort: $e');
    }
    _server = server;

    try {
      final codeFuture = () async {
        await for (final req in server) {
          final q = req.uri.queryParameters;
          if (!q.containsKey('code') && !q.containsKey('error')) {
            req.response.statusCode = 404;
            await req.response.close();
            continue;
          }
          final ok = q.containsKey('code');
          req.response.headers.contentType = ContentType.html;
          req.response.write(
            '<html><head><meta name="viewport" content="width=device-width,initial-scale=1"></head>'
            '<body style="font-family:sans-serif;background:#000;color:#fff;text-align:center;padding-top:20vh">'
            '<h2>${ok ? 'Signed in. Return to Air Ring.' : 'Sign-in failed.'}</h2></body></html>',
          );
          await req.response.close();
          if (q['state'] != state) {
            throw HealthApiException('Sign-in state mismatch.');
          }
          if (!ok) {
            throw HealthApiException('Google returned: ${q['error']}');
          }
          return q['code']!;
        }
        throw HealthApiException('Sign-in was cancelled.');
      }();

      final authUri = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
        'client_id': clientId,
        'redirect_uri': redirectUri,
        'response_type': 'code',
        'scope': _scopes.join(' '),
        'access_type': 'offline',
        'prompt': 'consent',
        'state': state,
      });
      final launched =
          await launchUrl(authUri, mode: LaunchMode.externalApplication);
      if (!launched) {
        throw HealthApiException('Could not open the browser.');
      }

      final code = await codeFuture.timeout(
        const Duration(minutes: 5),
        onTimeout: () => throw HealthApiException('Sign-in timed out.'),
      );

      await _exchangeCode(code);
    } finally {
      _server = null;
      await server.close(force: true);
    }
  }

  Future<void> _exchangeCode(String code) async {
    final res = await http.post(
      Uri.parse('https://oauth2.googleapis.com/token'),
      body: {
        'code': code,
        'client_id': clientId,
        'client_secret': clientSecret,
        'redirect_uri': redirectUri,
        'grant_type': 'authorization_code',
      },
    );
    final j = _decodeToken(res);
    _accessToken = j['access_token'] as String?;
    _accessExpiry = DateTime.now()
        .add(Duration(seconds: ((j['expires_in'] as num?) ?? 3600).toInt() - 60));
    final rt = j['refresh_token'] as String?;
    if (rt == null) {
      throw HealthApiException(
          'Google did not return a refresh token. Remove Air Ring from your Google account permissions and try again.');
    }
    refreshToken = rt;
    await _saveRefresh();
  }

  /// Fallback: finish sign-in from the address the browser ended up on
  /// (the "site can't be reached" page still shows it in the address bar).
  Future<void> completeWithUrl(String pasted) async {
    if (!hasCredentials) {
      throw HealthApiException('Enter your client ID and client secret first.');
    }
    final text = pasted.trim();
    final codeMatch = RegExp(r'[?&]code=([^&\s]+)').firstMatch(text);
    if (codeMatch == null) {
      final errMatch = RegExp(r'[?&]error=([^&\s]+)').firstMatch(text);
      throw HealthApiException(errMatch != null
          ? 'Google returned: ${Uri.decodeQueryComponent(errMatch.group(1)!)}'
          : 'That text has no sign-in code. Copy the full address from the browser address bar.');
    }
    await _exchangeCode(Uri.decodeQueryComponent(codeMatch.group(1)!));
    await cancelPending();
  }

  Future<void> cancelPending() async {
    await _server?.close(force: true);
    _server = null;
  }

  Map<String, dynamic> _decodeToken(http.Response res) {
    Map<String, dynamic> j = {};
    try {
      j = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    if (res.statusCode != 200) {
      final err = j['error_description'] ?? j['error'] ?? res.body;
      throw HealthApiException('Token error (${res.statusCode}): $err');
    }
    return j;
  }

  Future<String> _token() async {
    if (_accessToken != null && DateTime.now().isBefore(_accessExpiry)) {
      return _accessToken!;
    }
    if (refreshToken == null) {
      throw HealthApiException('Not signed in.');
    }
    final res = await http.post(
      Uri.parse('https://oauth2.googleapis.com/token'),
      body: {
        'client_id': clientId,
        'client_secret': clientSecret,
        'refresh_token': refreshToken!,
        'grant_type': 'refresh_token',
      },
    );
    if (res.statusCode != 200 && res.body.contains('invalid_grant')) {
      // Test-mode refresh tokens expire after 7 days.
      refreshToken = null;
      await _saveRefresh();
      throw HealthApiException(
          'Google sign-in expired (test mode lasts 7 days). Sign in again.');
    }
    final j = _decodeToken(res);
    _accessToken = j['access_token'] as String?;
    _accessExpiry = DateTime.now()
        .add(Duration(seconds: ((j['expires_in'] as num?) ?? 3600).toInt() - 60));
    return _accessToken!;
  }

  // ---------------------------------------------------------------- http

  Map<String, dynamic> _decode(http.Response res) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      var msg = res.body;
      try {
        final j = jsonDecode(res.body);
        msg = (j['error']['message'] ?? msg).toString();
      } catch (_) {}
      throw HealthApiException('HTTP ${res.statusCode}: $msg');
    }
    if (res.body.isEmpty) return {};
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> _post(
      String path, Map<String, dynamic> body) async {
    final t = await _token();
    final res = await http.post(
      Uri.parse('$_base/$path'),
      headers: {
        'Authorization': 'Bearer $t',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(body),
    );
    return _decode(res);
  }

  Future<Map<String, dynamic>> _get(
      String path, Map<String, String> query) async {
    final t = await _token();
    final uri = Uri.https('health.googleapis.com', '/v4/$path', query);
    final res = await http.get(uri, headers: {'Authorization': 'Bearer $t'});
    return _decode(res);
  }

  // ---------------------------------------------------------------- data

  Map<String, dynamic> _civil(DateTime d) => {
        'date': {'year': d.year, 'month': d.month, 'day': d.day},
      };

  Future<Map<String, dynamic>> _daily(String type, DateTime day) {
    final next = DateTime(day.year, day.month, day.day + 1);
    return _post('users/me/dataTypes/$type/dataPoints:dailyRollUp', {
      'range': {'start': _civil(day), 'end': _civil(next)},
      'windowSizeDays': 1,
    });
  }

  Map<String, dynamic>? _first(Map<String, dynamic> r) {
    final l = r['rollupDataPoints'];
    if (l is List && l.isNotEmpty && l.first is Map) {
      return Map<String, dynamic>.from(l.first as Map);
    }
    return null;
  }

  // int64 values arrive as strings in Google JSON.
  num? _num(dynamic v) {
    if (v is num) return v;
    if (v is String) return num.tryParse(v);
    return null;
  }

  Future<GhSnapshot> fetchToday() async {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final errors = <String>[];

    Future<T?> guard<T>(String label, Future<T?> Function() f) async {
      try {
        return await f();
      } catch (e) {
        errors.add('$label: $e');
        return null;
      }
    }

    final steps = await guard<int>('Steps', () async {
      final p = _first(await _daily('steps', day));
      return (_num(p?['steps']?['countSum']) ?? 0).toInt();
    });

    final kcal = await guard<double>('Move', () async {
      final p = _first(await _daily('active-energy-burned', day));
      return (_num(p?['activeEnergyBurned']?['kcalSum']) ?? 0).toDouble();
    });

    final exercise = await guard<int>('Exercise', () async {
      final p = _first(await _daily('active-minutes', day));
      final levels =
          p?['activeMinutes']?['activeMinutesRollupByActivityLevel'];
      var total = 0;
      if (levels is List) {
        for (final e in levels) {
          if (e is Map) {
            final name = '${e['activityLevel']}'.toUpperCase();
            if (name.contains('MODERATE') ||
                name.contains('VIGOROUS') ||
                name.contains('FAIRLY') ||
                name.contains('VERY')) {
              total += (_num(e['activeMinutesSum']) ?? 0).toInt();
            }
          }
        }
      }
      return total;
    });

    final hrLatest = await guard<int>('Heart rate', () async {
      final end = DateTime.now().toUtc();
      final start = end.subtract(const Duration(hours: 3));
      final r = await _post('users/me/dataTypes/heart-rate/dataPoints:rollUp', {
        'range': {
          'startTime': start.toIso8601String(),
          'endTime': end.toIso8601String(),
        },
        'windowSize': '300s',
      });
      final l = r['rollupDataPoints'];
      if (l is List) {
        for (final e in l.reversed) {
          if (e is Map) {
            final v = _num(e['heartRate']?['beatsPerMinuteAvg']);
            if (v != null) return v.round();
          }
        }
      }
      return null;
    });

    int? hr = hrLatest;
    if (hr == null) {
      hr = await guard<int>('Heart rate (daily)', () async {
        final p = _first(await _daily('heart-rate', day));
        final v = _num(p?['heartRate']?['beatsPerMinuteAvg']);
        return v?.round();
      });
    }

    final sleep = await guard<int>('Sleep', () async {
      final since = DateTime(day.year, day.month, day.day - 1, 12).toUtc();
      final r = await _get('users/me/dataTypes/sleep/dataPoints', {
        'filter': 'sleep.interval.end_time >= "${since.toIso8601String()}"',
        'pageSize': '25',
      });
      var total = 0;
      final l = r['dataPoints'];
      if (l is List) {
        for (final e in l) {
          if (e is Map) {
            total +=
                (_num(e['sleep']?['summary']?['minutesAsleep']) ?? 0).toInt();
          }
        }
      }
      return total;
    });

    return GhSnapshot(
      steps: steps,
      activeKcal: kcal,
      exerciseMin: exercise,
      heartRate: hr,
      sleepMin: sleep,
      errors: errors,
    );
  }
}
