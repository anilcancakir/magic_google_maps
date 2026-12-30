/// A map with marks of your own: Google Maps on Android and iOS, and a map
/// drawn in Flutter in a widget test, on `flutter-tester` and wherever the
/// config asks for it.
///
/// `MagicMap` shows it, `MagicMapController` moves it, `MapMark` puts a place
/// on it with a Flutter widget as its picture, and `MapStyle` colours the
/// ground for a light and a dark app. `package:magic_google_maps/testing.dart` has the
/// fake.
library;

export 'src/camera/map_camera.dart';
export 'src/camera/map_projection.dart';
export 'src/drivers/google_map_driver.dart';
export 'src/drivers/map_driver.dart';
export 'src/drivers/pretended_map_driver.dart';
export 'src/facades/magic_google_maps.dart';
export 'src/magic_google_maps_service_provider.dart';
export 'src/magic_map.dart';
export 'src/magic_map_controller.dart';
export 'src/map_bounds.dart';
export 'src/map_colors.dart';
export 'src/map_mark.dart';
export 'src/map_position.dart';
export 'src/map_style.dart';
export 'src/map_view.dart';
