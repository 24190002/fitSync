import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'google_health.dart';
import 'services.dart';
import 'theme.dart';

class DeviceScreen extends StatefulWidget {
  const DeviceScreen({super.key, required this.state});
  final AppState state;

  @override
  State<DeviceScreen> createState() => _DeviceScreenState();
}

class _DeviceScreenState extends State<DeviceScreen> {
  bool ringing = false;
  final idCtl = TextEditingController();
  final secretCtl = TextEditingController();
  final urlCtl = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_fill);
    _fill();
  }

  void _fill() {
    final gh = widget.state.gh;
    if (idCtl.text.isEmpty && gh.clientId.isNotEmpty) idCtl.text = gh.clientId;
    if (secretCtl.text.isEmpty && gh.clientSecret.isNotEmpty) {
      secretCtl.text = gh.clientSecret;
    }
  }

  @override
  void dispose() {
    widget.state.removeListener(_fill);
    idCtl.dispose();
    secretCtl.dispose();
    urlCtl.dispose();
    super.dispose();
  }

  Future<void> _ring() async {
    setState(() => ringing = true);
    // Strong repeated taps so you can hear it buzz against a hard surface.
    for (var i = 0; i < 12 && ringing && mounted; i++) {
      await widget.state.air.buzz(2);
      await Future<void>.delayed(const Duration(milliseconds: 1500));
    }
    if (mounted) setState(() => ringing = false);
  }

  InputDecoration _field(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: AirColors.surface2,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 8, 4, 12),
            child: Text('Device',
                style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
          ),
          AirCard(
            child: Column(
              children: [
                _row(
                  CupertinoIcons.dot_radiowaves_left_right,
                  AirColors.steps,
                  'Fitbit Air',
                  s.airPaired
                      ? 'Paired in Google Health'
                      : 'Not found. Pair it in Google Health first.',
                  trailing: IconButton(
                    icon: const Icon(CupertinoIcons.refresh,
                        color: AirColors.textDim),
                    onPressed: s.refreshAir,
                  ),
                ),
                const Divider(color: AirColors.surface2),
                _row(
                  CupertinoIcons.bell_fill,
                  AirColors.exercise,
                  'Notification access',
                  s.notifAccess ? 'Granted' : 'Needed to read notifications',
                  trailing: s.notifAccess
                      ? const Icon(CupertinoIcons.checkmark_circle_fill,
                          color: AirColors.exercise)
                      : TextButton(
                          onPressed: s.requestNotificationAccess,
                          child: const Text('Allow'),
                        ),
                ),
                const Divider(color: AirColors.surface2),
                _row(
                  CupertinoIcons.heart_fill,
                  AirColors.heart,
                  'Google Health',
                  s.healthReady ? 'Signed in' : 'Not signed in',
                  trailing: s.healthReady
                      ? const Icon(CupertinoIcons.checkmark_circle_fill,
                          color: AirColors.exercise)
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AirCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Google Health sign-in',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                const Text(
                  'Paste the OAuth client ID and secret from your Google Cloud project. Register this redirect URI on the client:',
                  style: TextStyle(color: AirColors.textDim, fontSize: 13),
                ),
                const SizedBox(height: 6),
                const SelectableText(
                  GoogleHealthClient.redirectUri,
                  style: TextStyle(
                      color: AirColors.steps, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: idCtl,
                  decoration: _field('Client ID'),
                  autocorrect: false,
                  enableSuggestions: false,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: secretCtl,
                  decoration: _field('Client secret'),
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: s.ghBusy
                            ? null
                            : () async {
                                await s.saveGhCredentials(
                                    idCtl.text, secretCtl.text);
                                await s.signInGoogle();
                              },
                        style: FilledButton.styleFrom(
                          backgroundColor: AirColors.steps,
                          foregroundColor: Colors.black,
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        child: Text(s.ghBusy
                            ? 'Working...'
                            : (s.healthReady ? 'Step 1: open Google again' : 'Step 1: open Google sign-in')),
                      ),
                    ),
                    if (s.healthReady) ...[
                      const SizedBox(width: 10),
                      OutlinedButton(
                        onPressed: s.signOutGoogle,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          foregroundColor: AirColors.heart,
                          side: const BorderSide(color: AirColors.heart),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        child: const Text('Sign out'),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Step 2: after you approve, the browser lands on google.com. Tap the address bar, select all, copy, paste it here and tap Finish. Do it within a few minutes.',
                  style: TextStyle(color: AirColors.textDim, fontSize: 13),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: urlCtl,
                  decoration: _field('Pasted browser address'),
                  autocorrect: false,
                  enableSuggestions: false,
                  maxLines: 2,
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () async {
                    final text = urlCtl.text;
                    await s.saveGhCredentials(idCtl.text, secretCtl.text);
                    await s.finishWithUrl(text);
                    urlCtl.clear();
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AirColors.exercise,
                    side: const BorderSide(color: AirColors.exercise),
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Finish sign-in'),
                ),
                if (s.healthError != null) ...[
                  const SizedBox(height: 10),
                  SelectableText(s.healthError!,
                      style: const TextStyle(
                          color: AirColors.heart, fontSize: 12)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          AirCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Find my Air',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                const Text(
                  'Strong vibrations for about 30 seconds. The Air has no speaker, so listen near hard surfaces.',
                  style: TextStyle(color: AirColors.textDim, fontSize: 13),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: ringing ? null : _ring,
                  icon: const Icon(CupertinoIcons.dot_radiowaves_right),
                  label: Text(ringing ? 'Ringing...' : 'Ring my Air'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AirColors.steps,
                    foregroundColor: Colors.black,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                if (ringing)
                  TextButton(
                    onPressed: () => setState(() => ringing = false),
                    child: const Text('I found it'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Haptics use an undocumented Bluetooth interface, so a Fitbit Air firmware update could break them.',
            style: TextStyle(color: AirColors.textDim, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _row(IconData icon, Color color, String title, String sub,
          {Widget? trailing}) =>
      Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(sub,
                    style: const TextStyle(
                        color: AirColors.textDim, fontSize: 12)),
              ],
            ),
          ),
          if (trailing != null) trailing,
        ],
      );
}
