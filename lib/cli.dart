/// The CLI surface of `magic_google_maps`, kept apart from the runtime barrel.
///
/// The dowel dispatcher is a pure Dart process with no engine behind it, so
/// nothing reachable from here may import the UI toolkit or this package's
/// runtime barrel: only `dart:` libraries and the dowel barrel. The rule is
/// asserted in `test/cli/maps_dowel_provider_test.dart`.
library;

export 'src/cli/commands/maps_doctor_command.dart';
export 'src/cli/commands/maps_install_command.dart';
export 'src/cli/maps_dowel_provider.dart';
