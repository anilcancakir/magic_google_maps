import 'package:flutter/foundation.dart';
import 'package:magic/magic.dart' show MagicPlatform;

import 'google_map_driver.dart';
import 'map_driver.dart';
import 'pretended_map_driver.dart';
import 'test_run_stub.dart' if (dart.library.io) 'test_run_io.dart';

/// The names the config key `magic_google_maps.driver` takes.
enum MapDriverName {
  /// Google Maps, on Android and iOS.
  google,

  /// The map drawn in Flutter, on every platform.
  pretended,
}

/// Whether the app runs where no phone and so no Google map exists: under
/// `flutter test` or on the `flutter-tester` device. Never in a release build.
bool get drawsWithoutPhone =>
    kDebugMode && (MagicPlatform.isFlutterTester || isTestRun);

/// The driver [configured] names, or the pretended one when [isTester].
///
/// Throws an [ArgumentError] for an unknown name, and an [UnsupportedError] for
/// Google where Google has no map this package draws.
MapDriver chooseMapDriver(
  String configured, {
  required bool isTester,
  required bool isWeb,
  required bool isTvOS,
  required TargetPlatform platform,
}) {
  final MapDriverName? name = MapDriverName.values.asNameMap()[configured];
  if (name == null) {
    throw ArgumentError.value(
      configured,
      'magic_google_maps.driver',
      'must be one of ${MapDriverName.values.map((n) => n.name).join(', ')}',
    );
  }
  if (isTester || name == MapDriverName.pretended) {
    return const PretendedMapDriver();
  }

  final bool isPhone =
      !isWeb &&
      !isTvOS &&
      (platform == TargetPlatform.android || platform == TargetPlatform.iOS);
  if (!isPhone) {
    throw UnsupportedError(
      'The google driver of magic_google_maps draws on Android and iOS only. Set '
      '`magic_google_maps.driver` to `pretended` on this platform.',
    );
  }

  return const GoogleMapDriver();
}

/// [chooseMapDriver] for the platform the app runs on.
MapDriver mapDriverFor(String configured) => chooseMapDriver(
  configured,
  isTester: drawsWithoutPhone,
  isWeb: kIsWeb,
  isTvOS: MagicPlatform.isTvOS,
  platform: defaultTargetPlatform,
);
