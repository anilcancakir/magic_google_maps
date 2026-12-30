# Changelog

All notable changes to this project will be documented in this file.

## [Unreleased]

## [1.0.0] - 2026-12-30

### Added

- **Initial release, 1.0.0.** `MagicMap` shows a Google map on Android 7.0 and iOS 15.0 and later, with a start position and zoom, marks, `onMarkTap`, `onMapTap`, `onMoved` once the camera rests somewhere else or turned another way, and a `padding` for a sheet over a part of it. Scrolling and zooming are on, turning and tilting are off until `rotates` and `tilts` say otherwise, and Google's own buttons are off. `interactive: false` makes a still map whose taps go to what lies around it, and `claimsGestures` lets the map keep its drags inside something that scrolls. Requires Dart 3.13 and Flutter 3.47.
- `MapMark`: a position with a Flutter widget as its picture. On a Google map each distinct look (`cacheKey`, `selected`, `size`, brightness and pixel ratio) becomes one bitmap, drawn at once and again when the `images` it names have loaded. A mark without a `builder` is a pin in the `primary` colour of the app's theme.
- `MagicMapController`: `moveTo` a position, and `fit` a list of positions into the part of the map the padding leaves free. A move asked for before the map is there is made as soon as it is.
- `MapStyle`: Google's style JSON for a light and a dark app, and `MapStyle.calm`, which builds it from five colours and can hide shops and transit.
- Two drivers, chosen by the config key `magic_google_maps.driver`: `google`, and `pretended`, a map drawn in Flutter whose streets are invented from the position. The pretended one also draws under `flutter test` and on `flutter-tester`, whatever the config says.
- `MagicGoogleMaps.fake()` in `package:magic_google_maps/testing.dart`: taps marks and the map, records the moves of the controller and asserts on what is shown.
- `maps:install` writes the config and the place of the Google Maps key on both platforms, with the key in files git ignores; for an Objective-C app delegate it prints the lines to paste. `maps:doctor` names what is missing on the way from those files to Google, without printing a key, and warns when `.env` chooses the pretended map.
- Every mark is a button with its `label` for a screen reader, in reading order, also when it lies outside the view. `excludeFromSemantics` hides the map where a list shows the same places.
