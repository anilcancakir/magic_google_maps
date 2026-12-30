import 'package:magic/magic.dart';

import 'drivers/map_driver.dart';
import 'drivers/map_driver_choice.dart';
import 'facades/magic_google_maps.dart';

/// Binds the driver the app's config names.
///
/// Register it in the `providers` list of `lib/config/app.dart`:
/// `(app) => MagicGoogleMapsServiceProvider(app)`.
///
/// ```dart
/// 'magic_google_maps': {
///   // google (Android and iOS) or pretended (drawn in Flutter, everywhere).
///   'driver': 'google',
/// },
/// ```
class MagicGoogleMapsServiceProvider extends ServiceProvider {
  /// Creates the provider.
  MagicGoogleMapsServiceProvider(super.app);

  @override
  void register() {
    app.singleton(MagicGoogleMaps.binding, _driver);
  }

  /// Read when the first map is built, so that a wrong name fails there and not
  /// at start.
  MapDriver _driver() => mapDriverFor(
    Config.get<String>('magic_google_maps.driver') ?? MapDriverName.google.name,
  );
}
