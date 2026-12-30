# Installation

Add `magic_google_maps` to a Flutter app, give the native files a Google Maps key and check the way it takes.

- [Install](#install)
- [Requirements](#requirements)
- [The Keys](#the-keys)
- [The Doctor](#the-doctor)
- [Configuration](#configuration)
- [Android by Hand](#android-by-hand)
- [iOS by Hand](#ios-by-hand)
- [Related Documentation](#related-documentation)

<a name="install"></a>
## Install

```bash
flutter pub add magic_google_maps
dart run magic:dowel plugin:install magic_google_maps
```

```dart
import 'package:magic_google_maps/magic_google_maps.dart';
```

The barrel is the only import of the app; everything under `src/` is private. The installer publishes `lib/config/magic_google_maps.dart`, registers `MagicGoogleMapsServiceProvider` in `lib/config/app.dart` and `magicGoogleMapsConfig` in `lib/main.dart`, and then runs `maps:install`, which writes the place of the key:

| File | What it gets |
|:-----|:-------------|
| `android/maps.properties`, `ios/Flutter/Maps.xcconfig` | An empty `MAPS_API_KEY=`, for you to fill |
| `.gitignore` | Both files |
| `android/app/build.gradle.kts` or `build.gradle` | The placeholder `mapsApiKey`, read from the first file |
| `android/app/src/main/AndroidManifest.xml` | The `<meta-data>` Google reads, with the placeholder |
| `ios/Flutter/Debug.xcconfig`, `Release.xcconfig` and those of your flavours | The line that takes in the second file |
| `ios/Runner/Info.plist` | `GoogleMapsApiKey`, with the variable |
| `ios/Runner/AppDelegate.swift` | `GMSServices.provideAPIKey`, before anything else at launch |

An app whose delegate is Objective-C (`AppDelegate.m` or `AppDelegate.mm`) gets the [lines to paste](#ios-by-hand) printed instead; the other files are written.

You can run `dart run magic:dowel maps:install` again at any time, and `--dry-run` writes nothing. It leaves alone what is already there: a config you edited, keys you typed, and an app that hands Google its key in another way. Where a file has a shape it does not know, it prints the lines to add.

<a name="requirements"></a>
## Requirements

| Requirement | Value |
|:------------|:------|
| Dart | `>=3.13.0` |
| Flutter | `>=3.47.0` |
| Android | 7.0 (API 24) and later, with Google Play services |
| iOS | 15.0 and later |
| Other platforms | The [pretended map](../guides/testing.md) only |
| CocoaPods | Works for this package, but `magic` brings `app_settings`, which has no podspec from 8.0.0 on. An app that builds with a `Podfile` adds `app_settings: ^7.0.0` to its own dependencies. Swift Package Manager needs nothing |

<a name="the-keys"></a>
## The Keys

1. Switch on the Maps SDK for Android and the Maps SDK for iOS in the [Google Cloud console](https://developers.google.com/maps/documentation/android-sdk/get-api-key), in a project with a billing account.
2. Make one key for each platform. Restrict the Android key to the app's package name and the SHA-1 of every certificate that signs it, and the iOS key to the app's bundle id.
3. Type them into the two files:

```bash
# android/maps.properties
MAPS_API_KEY=<the Android key>

# ios/Flutter/Maps.xcconfig
MAPS_API_KEY=<the iOS key>
```

Git ignores both files, so a build server writes them before it builds. A key can be read out of every app that ships it: the restrictions protect it, not its place.

Do not put a key into `.env` or into Dart. On Android the SDK takes it from the manifest only.

<a name="the-doctor"></a>
## The Doctor

```bash
dart run magic:dowel maps:doctor
```

It follows the key through the files above and names each gap: a missing line, an empty file, a key in plain text, or a key file git sees. It prints no key, and exits with 1 when something is missing. It also warns, without failing, when `.env` chooses the [pretended map](../guides/testing.md#running-the-app).

| What the phone does | What is wrong |
|:--------------------|:--------------|
| The app ends when the first map opens | No key arrived. The doctor names the gap |
| The map stays grey, with Google's name on it | Google refuses the key: the Maps SDK is not switched on, there is no billing account, or a restriction does not match the app. Look into the Google Cloud console and the log of the phone |

Dart sees neither, so no error reaches Flutter.

<a name="configuration"></a>
## Configuration

`lib/config/magic_google_maps.dart` has one value:

| Key | Default | Meaning |
|:----|:--------|:--------|
| `magic_google_maps.driver` | `google`, or `MAPS_DRIVER` in `.env` | `google` draws on Android and iOS, and throws an `UnsupportedError` when a map is built elsewhere. `pretended` draws an invented map in Flutter on every platform, without a key |

Any other name throws an `ArgumentError` when the first map is built. `flutter test` and the `flutter-tester` device take the pretended map whatever the config says. A phone takes it only when the config does.

<a name="android-by-hand"></a>
## Android by Hand

In `android/app/src/main/AndroidManifest.xml`, inside `<application>`:

```xml
<meta-data
    android:name="com.google.android.geo.API_KEY"
    android:value="${mapsApiKey}"/>
```

In `android/app/build.gradle.kts`, at the top of the file:

```kotlin
import java.util.Properties
```

and inside `defaultConfig`:

```kotlin
manifestPlaceholders["mapsApiKey"] = Properties().apply {
    val source = rootProject.file("maps.properties")
    if (source.exists()) source.inputStream().use { load(it) }
}.getProperty("MAPS_API_KEY", "").trim()
```

<a name="ios-by-hand"></a>
## iOS by Hand

In `ios/Flutter/Debug.xcconfig` and `ios/Flutter/Release.xcconfig`, after `Generated.xcconfig`:

```
#include? "Maps.xcconfig"
```

In `ios/Runner/Info.plist`:

```xml
<key>GoogleMapsApiKey</key>
<string>$(MAPS_API_KEY)</string>
```

In `ios/Runner/AppDelegate.swift`, with `import GoogleMaps` at the top, first in `application(_:didFinishLaunchingWithOptions:)`:

```swift
if let key = Bundle.main.object(forInfoDictionaryKey: "GoogleMapsApiKey") as? String, !key.isEmpty {
  GMSServices.provideAPIKey(key)
}
```

It is the same place for an app delegate that conforms to `FlutterImplicitEngineDelegate`.

In an Objective-C `AppDelegate.m` or `.mm`, with `#import <GoogleMaps/GoogleMaps.h>` at the top, first in `application:didFinishLaunchingWithOptions:`:

```objc
NSString *mapsKey = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"GoogleMapsApiKey"];
if (mapsKey.length > 0) {
  [GMSServices provideAPIKey:mapsKey];
}
```

<a name="related-documentation"></a>
## Related Documentation

- [Map](../basics/map.md): the widget, its camera and its controller.
- [Marks](../basics/marks.md): your own widgets on the map.
- [Testing](../guides/testing.md): the pretended map and the fake.
