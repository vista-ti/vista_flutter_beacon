# Vista Flutter Beacon

[![pub package](https://img.shields.io/pub/v/vista_flutter_beacon.svg)](https://pub.dev/packages/vista_flutter_beacon)
[![License: Apache 2.0](https://img.shields.io/badge/license-Apache%202.0-blue.svg)](LICENSE)

Flutter plugin to **scan for and transmit as iBeacons** on Android and iOS.

* **Ranging**: get the list of nearby beacons and their estimated distance, continuously.
* **Monitoring**: get notified when the device enters or leaves a beacon region.
* **Broadcasting**: turn the device itself into an iBeacon.
* **Permissions and settings**: check and request location and Bluetooth permissions, and open the
  system settings when something is disabled.

Android uses the [Android Beacon Library](https://github.com/AltBeacon/android-beacon-library);
iOS uses [Core Location](https://developer.apple.com/documentation/corelocation/) and
[Core Bluetooth](https://developer.apple.com/documentation/corebluetooth/).

`vista_flutter_beacon` is a maintained continuation of
[`dchs_flutter_beacon`](https://pub.dev/packages/dchs_flutter_beacon), itself based on Eyro Labs'
`flutter_beacon`. See [Migrating from `dchs_flutter_beacon`](#migrating-from-dchs_flutter_beacon).

## Platform support

| Platform | Minimum version | Ranging | Monitoring | Broadcasting |
|----------|-----------------|:-------:|:----------:|:------------:|
| Android  | API 21          | ✅      | ✅         | ✅ (devices with BLE advertising) |
| iOS      | 13.0            | ✅      | ✅         | ✅ (foreground only) |

Beacons are only detected on **physical devices**: Bluetooth is not available on emulators or the iOS Simulator.

## Installation

```sh
flutter pub add vista_flutter_beacon
```

Or add it to `pubspec.yaml` manually:

```yaml
dependencies:
  vista_flutter_beacon: ^0.7.0
```

Then import it:

```dart
import 'package:vista_flutter_beacon/vista_flutter_beacon.dart';
```

The plugin exposes a single entry point, the top-level `flutterBeacon` object.

## Platform setup

### Android

Add the permissions your app needs to `android/app/src/main/AndroidManifest.xml`:

```xml
<!-- Required for BLE scanning on Android 6+ -->
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>

<!-- Required for BLE scanning on Android 12+ (API 31+) -->
<uses-permission android:name="android.permission.BLUETOOTH_SCAN" />

<!-- Recommended when checking Bluetooth state or prompting the user to enable Bluetooth -->
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />

<!-- Optional: background scanning -->
<uses-permission android:name="android.permission.ACCESS_BACKGROUND_LOCATION" />

<!-- Optional: transmitting as iBeacon on Android 12+ -->
<uses-permission android:name="android.permission.BLUETOOTH_ADVERTISE" />
```

> **Important:** on Android 12+ the plugin expects both `ACCESS_FINE_LOCATION` and `BLUETOOTH_SCAN`
> for scanning. On Android 6 to 11 it expects `ACCESS_FINE_LOCATION`.

Declaring permissions is not enough: they must also be granted at runtime. The plugin can request
them for you with `initializeAndCheckScanning`, or you can call `requestAuthorization` yourself.

Android also requires the device **Location Services** to be turned on for BLE scanning, even when
all permissions are granted:

```dart
final locationEnabled = await flutterBeacon.checkLocationServicesIfEnabled;
if (!locationEnabled) {
  await flutterBeacon.openLocationSettings;
}
```

### iOS

Beacon features require location permission. Declare the usage descriptions in `ios/Runner/Info.plist`:

```xml
<dict>
  <!-- Required: location while the app is in use -->
  <key>NSLocationWhenInUseUsageDescription</key>
  <string>Reason why the app needs location</string>
  <!-- Optional: location in the background (monitoring) -->
  <key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
  <string>Reason why the app needs location</string>
  <!-- Required for Bluetooth state and broadcasting -->
  <key>NSBluetoothAlwaysUsageDescription</key>
  <string>Reason why the app needs Bluetooth</string>
</dict>
```

`when in use` authorization is enough for ranging and broadcasting. See Apple's guide on
[choosing the location authorization level](https://developer.apple.com/documentation/corelocation/choosing_the_authorization_level_for_location_services).

The plugin supports both Swift Package Manager and CocoaPods.

## Usage

### Initialize

Initialize once before ranging or monitoring. `initializeAndCheckScanning` also requests permissions and
checks that Bluetooth and location are enabled:

```dart
try {
  final ready = await flutterBeacon.initializeAndCheckScanning;
  if (!ready) {
    // Permissions denied or Bluetooth/location disabled.
    return;
  }
} on PlatformException catch (e) {
  // The plugin failed to initialize; check e.code and e.message.
}
```

Use `flutterBeacon.initializeScanning` instead to initialize without any permission or settings checks.

### Ranging beacons

Ranging is a stream: the first subscription starts scanning, cancelling it stops scanning.

```dart
final regions = <Region>[
  if (Platform.isIOS)
    // iOS requires at least an identifier and a proximityUUID.
    Region(
      identifier: 'Apple AirLocate',
      proximityUUID: 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0',
    )
  else
    // Android can range every iBeacon, without a UUID filter.
    Region(identifier: 'all-beacons'),
];

final subscription = flutterBeacon.ranging(regions).listen((RangingResult result) {
  for (final beacon in result.beacons) {
    print('${beacon.proximityUUID} ${beacon.major}/${beacon.minor} '
        '${beacon.accuracy} m, rssi ${beacon.rssi}');
  }
});

// Stop ranging.
await subscription.cancel();
```

Each `Beacon` carries `proximityUUID`, `major`, `minor`, `rssi`, `txPower`, `accuracy` (estimated
distance in meters), its proximity and, on Android, `macAddress`.

### Monitoring regions

```dart
final subscription = flutterBeacon.monitoring(regions).listen((MonitoringResult result) {
  // result.monitoringEventType: didEnterRegion, didExitRegion or didDetermineStateForRegion
  // result.monitoringState: inside, outside or unknown
  // result.region: the region that triggered the event
});

await subscription.cancel();
```

### Broadcasting as an iBeacon

```dart
if (await flutterBeacon.isBroadcastSupported()) {
  await flutterBeacon.startBroadcast(
    BeaconBroadcast(
      proximityUUID: 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0',
      major: 1,
      minor: 1,
      txPower: -59,
      identifier: 'com.example.myBeacon',
    ),
  );
}

// Later:
await flutterBeacon.stopBroadcast();
```

`BeaconBroadcast` validates its arguments and throws an `ArgumentError` when:

* `proximityUUID` is not a UUID in `8-4-4-4-12` hex format,
* `major` or `minor` is outside `0..65535`,
* `txPower` is outside `-128..127`,
* `identifier` is null or empty on iOS.

On Android, `advertisingMode` defaults to `AdvertisingMode.high` (shortest advertising interval,
fastest detection). Pass `AdvertisingMode.low` to save battery.

`stopBroadcast()` is safe to call at any time, even when nothing is being broadcast. Calling
`startBroadcast()` while already broadcasting replaces the advertisement with the new data.

Listen to `broadcastingStateChanged()` to know when broadcasting really starts or stops, including
when the OS stops it because Bluetooth was turned off. The current state is emitted first:

```dart
final subscription = flutterBeacon.broadcastingStateChanged().listen((isBroadcasting) {
  // Update the UI.
});
```

`startBroadcast()` fails with a `PlatformException` whose `code` tells you why:

| Code | Platform | Meaning |
|------|----------|---------|
| `BLUETOOTH_OFF` | Android, iOS | Bluetooth is turned off. |
| `BLUETOOTH_UNAUTHORIZED` | iOS | The app is not allowed to use Bluetooth. |
| `BLUETOOTH_UNSUPPORTED` | iOS | The device has no Bluetooth LE support. |
| `BROADCAST_NOT_SUPPORTED` | Android | The device cannot advertise over Bluetooth LE. |
| `ALREADY_STARTING` | Android, iOS | A previous `startBroadcast()` call has not finished yet. |
| `START_TIMEOUT` | Android, iOS | The radio did not confirm advertising within 10 seconds. |

### Permissions, Bluetooth and settings

```dart
final status = await flutterBeacon.authorizationStatus;   // AuthorizationStatus
final bluetooth = await flutterBeacon.bluetoothState;     // BluetoothState
await flutterBeacon.requestAuthorization;

flutterBeacon.authorizationStatusChanged().listen((status) { /* ... */ });
flutterBeacon.bluetoothStateChanged().listen((state) { /* ... */ });

await flutterBeacon.openBluetoothSettings;
await flutterBeacon.openLocationSettings;
await flutterBeacon.openApplicationSettings;
```

### Scan tuning (Android)

These settings only apply on Android. On iOS they are accepted and ignored, so they are safe to call
from cross-platform code.

```dart
await flutterBeacon.setScanPeriod(1100);                // foreground scan window, ms
await flutterBeacon.setBetweenScanPeriod(0);            // pause between foreground scans, ms
await flutterBeacon.setBackgroundScanPeriod(10000);
await flutterBeacon.setBackgroundBetweenScanPeriod(0);

// Keep beacons in the results for a while after their last packet.
await flutterBeacon.setUseTrackingCache(true);
await flutterBeacon.setMaxTrackingAge(10000);            // ms
```

## Troubleshooting

### Android: beacons are not detected

1. Check that `ACCESS_FINE_LOCATION` (and `BLUETOOTH_SCAN` on Android 12+) is declared in
   `AndroidManifest.xml` **and** granted at runtime.
2. Check that device **Location Services** are on.
3. Range with an unfiltered region first (`Region(identifier: 'all-beacons')`) to confirm iBeacon
   packets are visible at all, before filtering by UUID.
4. Use a generic BLE scanner such as **nRF Connect** on the same device to confirm the beacon is
   actually advertising.
5. If beacons appear and disappear between scans, enable the tracking cache
   (`setUseTrackingCache(true)` and `setMaxTrackingAge(10000)`).
6. On some devices, disabling **Bluetooth A2DP Hardware Offload** in Developer Options improves
   detection.

### iOS: beacons appear only briefly

Increase the pause between scans, for example:

```dart
await flutterBeacon.setScanPeriod(1000);
await flutterBeacon.setBetweenScanPeriod(500);
```

Also check that Location and Bluetooth are enabled for the app in **Settings**.

## Migrating from `dchs_flutter_beacon`

The Dart API is the same. Replace the dependency and the import:

```yaml
dependencies:
  vista_flutter_beacon: ^0.7.0   # was: dchs_flutter_beacon: ^0.6.x
```

```dart
import 'package:vista_flutter_beacon/vista_flutter_beacon.dart';
```

Behavior changes in 0.7.0 are listed in the [CHANGELOG](CHANGELOG.md). The ones most likely to affect
existing apps:

* `BeaconBroadcast` now validates its arguments in release builds and throws `ArgumentError`.
* `advertisingMode` defaults to `AdvertisingMode.high` instead of `AdvertisingMode.low` on Android.
* `startBroadcast()` reports failures (`BLUETOOTH_OFF`, `START_TIMEOUT`, ...) instead of hanging or
  silently advertising invalid data.

## Example app

The [example](example) app shows permission and settings checks, ranging, monitoring and broadcasting:

```sh
cd example
flutter pub get
flutter run
```

## Credits and license

Originally developed by [Eyro Labs](https://github.com/alann-maulana/flutter_beacon) as `flutter_beacon`,
then updated and ported to Kotlin by Dario Cavada as `dchs_flutter_beacon`. Maintained by Vista as
`vista_flutter_beacon`.

Licensed under the [Apache License 2.0](LICENSE). The Android implementation uses the
[Android Beacon Library](https://github.com/AltBeacon/android-beacon-library) (Apache License 2.0).
