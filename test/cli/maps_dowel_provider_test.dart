import 'dart:io';

import 'package:dowel/dowel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_google_maps/cli.dart';

/// Every `import`/`export` target declared by `lib/cli.dart` and the whole
/// `lib/src/cli/` tree, read off disk so a file added later is covered too.
Iterable<String> _cliTreeImportTargets() {
  final RegExp directive = RegExp(
    '''^\\s*(?:import|export)\\s+['"]([^'"]+)['"]''',
    multiLine: true,
  );
  final List<File> files = <File>[
    File('lib/cli.dart'),
    ...Directory('lib/src/cli')
        .listSync(recursive: true)
        .whereType<File>()
        .where((File file) => file.path.endsWith('.dart')),
  ];

  return files.expand(
    (File file) => directive
        .allMatches(file.readAsStringSync())
        .map((RegExpMatch match) => match.group(1)!),
  );
}

void main() {
  test('the provider contributes the install and the doctor', () {
    expect(
      MagicGoogleMapsDowelProvider().commands().map((DowelCommand c) => c.name),
      <String>['maps:install', 'maps:doctor'],
    );
  });

  // The dowel dispatcher is a pure Dart process: one import that reaches the UI
  // toolkit, directly or through the runtime barrel, breaks every command.
  test('the CLI tree imports only dart: and the dowel barrel', () {
    for (final String target in _cliTreeImportTargets()) {
      final bool allowed =
          target.startsWith('dart:') ||
          target == 'package:dowel/dowel.dart' ||
          !target.contains(':');

      expect(allowed, isTrue, reason: target);
    }
  });

  test('install.yaml publishes the config and starts maps:install', () {
    final InstallManifest manifest = ManifestParser.parseFile('install.yaml');

    expect(manifest.pluginName, 'magic_google_maps');
    expect(manifest.publish.values, <String>[
      'lib/config/magic_google_maps.dart',
    ]);
    expect(manifest.bootstrapCommand, 'maps:install');
    expect(manifest.postInstall.message, contains('android/maps.properties'));
    expect(manifest.postInstall.message, contains('ios/Flutter/Maps.xcconfig'));
  });
}
