# Air Ring

Personal Fitbit Air companion. Buzzes the Air for the apps and calls you choose.

- Splash, first-run setup (Bluetooth, notification access, apps), then Home / Rules / Device.
- Home: relay switch, Air battery, today's buzzes, quiet hours, Find my Air, latest.
- Rules: apps (each with its own vibration), incoming calls, default vibration, quiet hours, screen-off only.
- Find my Air: live Bluetooth signal gauge plus a strong ring.
- Band colour: Obsidian, Fog, Lavender or Berry tints the whole app (picked by hand).
- Font: Sora (bundled in assets/fonts, SIL Open Font License).

## Build

Upload the flat-named files to the repo root (folder paths are written with `--`, for example
`lib--main.dart` becomes `lib/main.dart`). The GitHub Action in `.github/workflows/build.yml`
moves them into place, generates the Android scaffold and builds `app-debug.apk`.

This code has not been compiled by its author. Expect a few small first-build fixes.

## Known limits

- Relay runs only while the app process is alive (no foreground service yet).
- Calls ring until answered via the phone-state permission; call buzzes ignore the screen-off rule but respect quiet hours.
- Haptics use an unofficial Bluetooth interface (fitbit_air); a Fitbit Air firmware update could break them.
- Band colour is chosen manually; no way to read it from the band was found.
