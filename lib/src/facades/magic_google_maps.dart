import 'package:magic/magic.dart' show Magic;

import '../drivers/map_driver.dart';
import '../drivers/map_driver_choice.dart';
import '../testing/fake_magic_google_maps.dart';

/// Decides which driver draws the maps of the app.
///
/// `MagicGoogleMapsServiceProvider` reads the choice from the config key
/// `magic_google_maps.driver`. An app without the provider gets Google's map on a
/// phone. Under `flutter test` and on the `flutter-tester` device the map is
/// the pretended one, whatever the config names.
///
/// ```dart
/// final FakeMagicGoogleMaps maps = MagicGoogleMaps.fake();
/// ```
abstract final class MagicGoogleMaps {
  /// The name the driver is bound under in the container.
  static const String binding = 'magic_google_maps';

  static FakeMagicGoogleMaps? _fake;

  /// The driver a `MagicMap` that is built now takes.
  ///
  /// Throws an [UnsupportedError] when the config names `google` on a platform
  /// other than Android and iOS, and an [ArgumentError] when it names a driver
  /// that does not exist.
  static MapDriver get driver =>
      _fake ??
      (Magic.bound(binding)
          ? Magic.make<MapDriver>(binding)
          : mapDriverFor(MapDriverName.google.name));

  /// Replaces the driver in a test, until [unfake], with a pretended map that
  /// records what the app shows. Returns it, to assert on. A map that is
  /// already on the screen keeps its driver.
  static FakeMagicGoogleMaps fake() => _fake = FakeMagicGoogleMaps();

  /// Puts the app's driver back after [fake].
  static void unfake() => _fake = null;
}
