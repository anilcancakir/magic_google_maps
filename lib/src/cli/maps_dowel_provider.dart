import 'package:dowel/dowel.dart';

import 'commands/maps_doctor_command.dart';
import 'commands/maps_install_command.dart';

/// Contributes `maps:install` and `maps:doctor`.
///
/// dowel's `plugin:install` finds it through `package:magic_maps/cli.dart`.
class MagicMapsDowelProvider extends DowelServiceProvider {
  @override
  String get providerName => 'magic_maps';

  @override
  List<DowelCommand> commands() => <DowelCommand>[
    MapsInstallCommand(),
    MapsDoctorCommand(),
  ];
}
