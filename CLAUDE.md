# Magic Google Maps Plugin

A map with the app's own marks for Flutter: `MagicMap` draws with Google Maps on Android and iOS (`google_maps_flutter`), and with a map invented in Flutter in tests, on `flutter-tester` and where the config says so. One driver contract stands between the widget and both. It takes the container, the config, the theme and the platform checks from `magic`.

**Version:** 1.0.0 · **Dart:** >=3.13.0 · **Flutter:** >=3.47.0 · The invariant every change keeps: a page behaves the same on both drivers, and no key is ever printed, recorded or written into a file git tracks.

## Commands

| Command | Description |
|---------|-------------|
| `flutter test --coverage`, `flutter analyze --no-fatal-infos`, `dart format .`, `flutter pub publish --dry-run` | Tests, static analysis, format, pre-publish check |
| `python3 tool/check-docs.py` | Docs gate; run it after any `doc/` change |

The tests run against a stand-in for Google's plugin. After a change to `google_map_driver.dart`, `mark_easel.dart` or the installer, build an app that depends on the package by path (`flutter build apk --debug`, `flutter build ios --no-codesign --debug`) and look at the map on a phone.

## Architecture

```
lib/
├── magic_google_maps.dart                  # Barrel export, the public runtime API
├── testing.dart                     # FakeMagicGoogleMaps, for tests of the app
├── cli.dart                         # Flutter-free barrel: the dowel provider and its commands
└── src/
    ├── magic_map.dart               # The widget: builds a MapScene, filters the rests, owns the port of the controller
    ├── magic_map_controller.dart    # moveTo, fit; keeps the last move until a map is there
    ├── map_*.dart                   # Values: position, bounds, view, mark, colours, style
    ├── camera/                      # web_mercator (the formula), map_camera (fitting), map_projection (screen to earth and back)
    ├── drivers/                     # map_driver (MapDriver, MapScene, MapCameraPort), google_*, pretended_*,
    │                                # map_driver_choice (config and platform to driver), test_run_* (conditional import)
    ├── marks/                       # mark_figure (picture or plain pin), mark_look (what makes two bitmaps differ),
    │                                # mark_easel (widget to PNG), mark_pictures (the cache), mark_semantics, plain_pin
    ├── facades/                     # MagicGoogleMaps: the driver, fake, unfake
    ├── testing/                     # FakeMagicGoogleMaps: the pretended driver with a record
    └── cli/                         # maps:install, maps:doctor; imports `dart:` and the dowel barrel only
assets/stubs/install/                # The published config
install.yaml                         # Config, provider, factory; starts maps:install
example/                             # A map with a sheet and a still map in a row; `flutter create` adds the platform folders
doc/                                 # User docs, published by the docs site: getting-started/, basics/, guides/
skills/magic-google-maps/                   # Agent skill, installed with `npx skills add anilcancakir/magic_google_maps`
```

## Driver Contract

`MagicMap` hands a `MapScene` to `MapDriver.build` on every build. The driver keeps the camera across scenes and answers through the scene of the latest build:

| Callback | When |
|----------|------|
| `onReady(port)` | Once, when the map has a size and can move. The controller moves through the port, whose `projection` is the one a running animation ends in |
| `onRest(view)` | The camera came to rest, never during the `move` that caused it. `MagicMap` drops a rest at the place and direction reported before |
| `onMarkTap(id)`, `onMapTap(position)` | Null when nobody listens or the map is still |

A padding that changes keeps the camera's position, in the middle of the new free part. The semantics of the marks are the driver's too.

## The Way of the Key

| Platform | Way |
|----------|-----|
| Android | `android/maps.properties` → `manifestPlaceholders["mapsApiKey"]` in the app's Gradle file → `com.google.android.geo.API_KEY` in the manifest |
| iOS | `ios/Flutter/Maps.xcconfig`, included by each xcconfig that includes `Generated.xcconfig` → `GoogleMapsApiKey` in `Info.plist` → `GMSServices.provideAPIKey` at the start of the launch method |

`NativeFiles` holds every name on it; the installer writes the way and the doctor follows it.

## Post-Change Checklist

Sync **before committing**; a change is not done while one of these is stale:

1. **`CHANGELOG.md`**: Add entry under `[Unreleased]` section
2. **`README.md`, `llms.txt` and the `doc/` pages**: Update if features, API, or usage changes
3. **`skills/magic-google-maps/SKILL.md`**: Update when the API, a rule or a gotcha changes; its `version:` moves with the release
4. **`CLAUDE.md`**: Update the architecture tree when files move
5. **`example/`**: Keep `lib/main.dart` calling the real API

## Development Flow (TDD)

Red, green, refactor: write a failing test, the minimum code to pass it, then clean up with the tests green. The tests, `flutter analyze` and `dart format .` stay clean after every change.

## Testing

- `test/support/map_app.dart` puts a map into a box of 390 by 600 at the upper left corner, so a test can count in the map's own pixels
- `test/support/fake_google_maps.dart` is set as `GoogleMapsFlutterPlatform.instance`: it logs what arrives in order, and `drag`, `rest`, `tapMarker` and `tapMap` speak for Google. Bind `GoogleMapDriver` as `MagicGoogleMaps.binding` to get it under `flutter test`
- A bitmap is drawn by the engine, outside the test's own clock: wait for it in `tester.runAsync`

## Key Gotchas

| Mistake | Fix |
|---------|-----|
| Passing Google a map id | It cannot be combined with a style JSON, so the marks are bitmaps and not advanced markers |
| Handing `onCameraMove` or `onCameraIdle` over later | `GoogleMap` listens only to what was there when it was created: pass both always |
| Fitting positions with `CameraUpdate.newLatLngBounds` | Its answer depends on the size the native map has by then. `MapCamera.fitting` counts it here, the same for both drivers |
| Sending the camera in the same step as a new padding | `GoogleMap` sends its configuration in a microtask after the build: send the camera after it |
| Leaving the camera to the SDK when the padding changes | Send it again, so that both platforms keep the position in the middle of the free part |
| Making a new descriptor in each build | The same picture is sent again and again, and iOS can drop markers that share its bytes: one descriptor for each `MarkLook`, held in `MarkPictures` |
| Taking the mark off the map while its new look is drawn | It keeps the last icon until then |
| Trusting the first `toImage` | It is blank at times on some Android phones before Flutter 3.50.3: `MarkEasel` draws again |
| Drawing the easel under `Offstage` or `Visibility` | It never paints then. It is laid out beside the map and clipped |
| Showing the camera from a drag to a screen reader | The nodes follow the camera when it rests, not on every frame |
| Choosing the pretended map in a release build | `drawsWithoutPhone` is false outside debug builds; only the config can ask for it there |
| Relative paths in `pubspec_overrides.yaml` | Use absolute ones; the file is never committed |

## Release

1. Open a `release:` PR that bumps `pubspec.yaml`, `skills/magic-google-maps/SKILL.md`, the version placeholder in `.github/ISSUE_TEMPLATE/bug_report.yml` and the `Version:` line above, and promotes `[Unreleased]` in `CHANGELOG.md`.
2. After it merges, tag the merge commit with the bare version (no `v`). `publish.yml` runs from the tag; the pub.dev Admin tab holds repository `anilcancakir/magic_google_maps`, tag pattern `{{version}}` and push events only.
3. A failed `validate` is fixed forward: delete the tag, fix it on a PR and tag the new merge commit. If only `github-release` fails after pub.dev accepted the version, "Re-run failed jobs", or `gh release create <tag> --title <tag> --latest --verify-tag --notes-file <file>`.
4. The first publish (1.0.0) is a manual `flutter pub publish`, since tag-triggered OIDC cannot create a package.

## CI

- `ci.yml`: analyze, format and tests; `Build android` and `Build ios` run the installer in a fresh Magic app and build it with `example/lib/main.dart` against the package by path, iOS through Swift Package Manager and through CocoaPods
- `changelog.yml`: a PR that changes `lib/`, `assets/stubs/` or `install.yaml` must change `CHANGELOG.md` (Dependabot, `release:` and `skip-changelog` are exempt)
- `docs-link-check.yml`: `tool/check-docs.py` and lychee. `publish.yml`: version stamps, checks, pana 160/160, OIDC publish, GitHub Release, registry sync
