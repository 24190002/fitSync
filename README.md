# Air Ring

Personal Fitbit Air companion: Air Relay-style notification buzzes plus an Activity-rings dashboard fed from Health Connect. Black background, neon rings, Cupertino (SF-style) icons.

This source was written without a Flutter SDK or network, so it has never been compiled. Expect to fix a few small errors on the first build, mostly package API drift (see "Likely first-build fixes").

## Setup

1. Install Flutter and make sure `flutter doctor` passes for Android.
2. In an empty folder run: `flutter create --org com.example --project-name air_ring --platforms android .`
3. Replace the generated `pubspec.yaml` and `lib/` folder with the ones from this project (`flutter create` makes its own `lib/main.dart`; overwrite it).
4. Run `flutter pub get`.
5. Make the Android edits below.
6. Pair the Air in the Google Health app first, then connect your phone and run `flutter run`.

## Android edits

### `android/app/build.gradle` (or `build.gradle.kts`)

Set `minSdk` to 28 (Health Connect needs 26 or higher; the `health` package recommends 28).

### `android/app/src/main/kotlin/.../MainActivity.kt`

The `health` package needs a fragment activity to show the permission dialog:

```kotlin
package com.example.air_ring

import io.flutter.embedding.android.FlutterFragmentActivity

class MainActivity : FlutterFragmentActivity()
```

### `android/app/src/main/AndroidManifest.xml`

Inside `<manifest>` (outside `<application>`):

```xml
<uses-permission android:name="android.permission.health.READ_STEPS"/>
<uses-permission android:name="android.permission.health.READ_ACTIVE_CALORIES_BURNED"/>
<uses-permission android:name="android.permission.health.READ_EXERCISE"/>
<uses-permission android:name="android.permission.health.READ_HEART_RATE"/>
<uses-permission android:name="android.permission.health.READ_SLEEP"/>

<queries>
  <package android:name="com.google.android.apps.healthdata"/>
</queries>
```

Inside the main `<activity>` element, add the Health Connect rationale intent:

```xml
<intent-filter>
  <action android:name="androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE"/>
</intent-filter>
```

Also add this alias inside `<application>` (needed on Android 14+):

```xml
<activity-alias
    android:name="ViewPermissionUsageActivity"
    android:exported="true"
    android:targetActivity=".MainActivity"
    android:permission="android.permission.START_VIEW_PERMISSION_USAGE">
  <intent-filter>
    <action android:name="android.intent.action.VIEW_PERMISSION_USAGE"/>
    <category android:name="android.intent.category.HEALTH_PERMISSIONS"/>
  </intent-filter>
</activity-alias>
```

The `fitbit_air` and `notification_listener_service` packages declare their own Bluetooth and notification-listener entries; check the merged manifest if either misbehaves.

## What is real and what is not

- **Buzzes:** `FitbitAir.tap()` and `FitbitAir.isAirPaired()` from the open-source `fitbit_air` plugin, the same one Air Relay uses. "N pulses" is N taps 450 ms apart. Only Android arm64 has been tested by that plugin's author.
- **Rings:** Move (active kcal), Exercise (workout minutes) and Steps. Apple's Stand ring has no Fitbit equivalent, so Steps takes the third ring. Goals are constants in `services.dart` (`Goals`).
- **Data:** read from Health Connect, so rings only fill if Google Health is writing to it. Check Health Connect > App permissions on your phone; if Google Health isn't listed with write access, the rings will stay empty.
- **Relay reliability:** the notification stream runs inside the app process. If Android kills the app in the background, buzzes stop. Air Relay solves this with a foreground service; that is the first thing to add.

## Not built yet

- Incoming-call buzzes (needs phone-state permission and a receiver)
- Chats and keyword rules
- Installed-app picker (the app list is a fixed starter list in `services.dart`)
- Foreground service for background reliability
- Live signal-strength gauge for Find my Air (the plugin docs I found list haptics, live heart rate and device info, not signal strength)

## Likely first-build fixes

- `health` ^11: `configure()`, `requestAuthorization(types, permissions:)` and `getHealthDataFromTypes(startTime:, endTime:, types:)` are written from memory. If the analyzer complains, check the package changelog.
- `notification_listener_service`: stream and permission method names may differ slightly by version.
- `fitbit_air`: `tap()` is the only haptic call used. The plugin also ships `AirHapticDispatcher` for queued commands; swap it in once you've read its API.
