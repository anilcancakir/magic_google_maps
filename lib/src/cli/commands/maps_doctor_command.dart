import 'dart:io';

import 'package:dowel/dowel.dart';

import '../native_files.dart';

/// `maps:doctor`, names what stands between the app and Google's map.
///
/// A missing key ends the app when the first map opens and a wrong one leaves
/// it grey, and Dart sees neither. This command follows the way of the key
/// through the native files of each platform the project has, and never prints
/// one. It exits with 1 when something is missing.
///
/// It cannot tell whether Google takes the key: that depends on the APIs and
/// the restrictions set in the Google Cloud console.
///
/// ```bash
/// dart run magic:dowel maps:doctor
/// ```
class MapsDoctorCommand extends DowelCommand {
  @override
  String get signature => 'maps:doctor';

  @override
  String get description =>
      'Check the magic_google_maps config and the way of the Google Maps key on '
      'Android and iOS.';

  @override
  CommandBoot get boot => CommandBoot.none;

  /// Resolves the Flutter project root. Overridable in tests.
  String getProjectRoot() => FileHelper.findProjectRoot();

  /// Whether git leaves [path] in [root] out, or null outside a repository. A
  /// file that is already committed is not left out. Overridable in tests.
  bool? isIgnored(String root, String path) {
    final ProcessResult result = Process.runSync('git', <String>[
      'check-ignore',
      '--quiet',
      path,
    ], workingDirectory: root);

    return switch (result.exitCode) {
      0 => true,
      1 => false,
      _ => null,
    };
  }

  @override
  Future<int> handle(DowelContext ctx) async {
    final String root = getProjectRoot();
    final NativeFiles files = NativeFiles(root);
    final List<(String, List<String>)> sections = <(String, List<String>)>[
      if (files.read(NativeFiles.appConfig) != null) ('Config', _config(files)),
      if (PlatformHelper.hasPlatform(root, 'android'))
        ('Android', _android(files)),
      if (PlatformHelper.hasPlatform(root, 'ios')) ('iOS', _ios(files)),
    ];

    ctx.output.writeln('magic_google_maps doctor');
    int count = 0;
    for (final (String title, List<String> issues) in sections) {
      ctx.output
        ..writeln('')
        ..writeln(title);
      if (issues.isEmpty) ctx.output.writeln('  ok');
      for (final String issue in issues) {
        ctx.output.writeln('  - $issue');
      }
      count += issues.length;
    }

    ctx.output.writeln('');
    if (_shipsPretendedMap(files)) {
      ctx.output.warning(
        '.env sets MAPS_DRIVER=pretended, and every build takes .env along: a '
        'release on a phone shows the invented map. Give the pretended map an '
        'env file of its own.',
      );
    }
    if (count == 0) {
      ctx.output.success('Every place of the key is filled.');
      return 0;
    }
    ctx.output.warning(
      '$count issue${count == 1 ? '' : 's'} found. '
      '`dart run magic:dowel maps:install` writes what is missing except the '
      'keys.',
    );
    return 1;
  }

  List<String> _config(NativeFiles files) => <String>[
    if (files.read('lib/config/magic_google_maps.dart') == null)
      'lib/config/magic_google_maps.dart does not exist.',
    if (!files
        .read(NativeFiles.appConfig)!
        .contains('MagicGoogleMapsServiceProvider'))
      '${NativeFiles.appConfig} does not list MagicGoogleMapsServiceProvider, so the '
          'config is not read.',
    if (!(files.read('lib/main.dart') ?? '').contains('magicGoogleMapsConfig'))
      'lib/main.dart does not hand magicGoogleMapsConfig to Magic.init, so the '
          'config is not read.',
  ];

  List<String> _android(NativeFiles files) {
    final String? value = files.metaDataValue;
    if (value == null || value.isEmpty) {
      return const <String>[
        '${NativeFiles.manifest} has no value for ${NativeFiles.metaData}.',
      ];
    }
    if (!value.startsWith(r'${') && !value.startsWith('@')) {
      return const <String>[
        '${NativeFiles.manifest} holds a key in plain text. Move it to '
            '${NativeFiles.properties} and let the manifest read '
            '\${${NativeFiles.placeholder}}.',
      ];
    }
    // Another placeholder or a string resource is the app's own way.
    if (value != '\${${NativeFiles.placeholder}}') return const <String>[];

    final String? gradle = files.gradle;
    return <String>[
      if (gradle == null ||
          !files.read(gradle)!.contains(NativeFiles.placeholder))
        'The Gradle file of the app does not set the placeholder '
            '${NativeFiles.placeholder}, so the build fails.',
      ..._keyFile(files, NativeFiles.properties),
    ];
  }

  /// `.env` is built into every app, so what it says about the driver ships.
  bool _shipsPretendedMap(NativeFiles files) => RegExp(
    '^[ \\t]*(export[ \\t]+)?MAPS_DRIVER[ \\t]*=[ \\t]*["\']?pretended\\b',
    multiLine: true,
  ).hasMatch(files.read('.env') ?? '');

  List<String> _ios(NativeFiles files) {
    final String path = files.delegate;
    final String delegate = files.code(path);
    // Swift calls `provideAPIKey(key)`, Objective-C `provideAPIKey:key`.
    if (!RegExp(r'provideAPIKey\s*[(:]').hasMatch(delegate)) {
      return <String>['$path does not call GMSServices.provideAPIKey.'];
    }
    if (RegExp(r'provideAPIKey\s*(\(\s*"|:\s*@")').hasMatch(delegate)) {
      return <String>[
        '$path holds a key in plain text. Move it to ${NativeFiles.xcconfig} '
            'and read it from Info.plist.',
      ];
    }
    // A key from somewhere else is the app's own way.
    if (!delegate.contains(NativeFiles.plistKey)) return const <String>[];

    final String? value = RegExp(
      '<key>${NativeFiles.plistKey}</key>\\s*<string>([^<]*)</string>',
    ).firstMatch(files.read(NativeFiles.infoPlist) ?? '')?.group(1);
    if (value == null || value.isEmpty) {
      return const <String>[
        '${NativeFiles.infoPlist} has no value for ${NativeFiles.plistKey}.',
      ];
    }
    if (!value.startsWith(r'$(')) {
      return const <String>[
        '${NativeFiles.infoPlist} holds a key in plain text. Move it to '
            '${NativeFiles.xcconfig} and write '
            '\$(${NativeFiles.variable}) in its place.',
      ];
    }
    if (value != '\$(${NativeFiles.variable})') return const <String>[];

    return <String>[
      for (final String config in files.buildConfigs)
        if (!files.read(config)!.contains('"Maps.xcconfig"'))
          '$config does not include Maps.xcconfig.',
      ..._keyFile(files, NativeFiles.xcconfig),
    ];
  }

  List<String> _keyFile(NativeFiles files, String path) => <String>[
    if (files.read(path) == null)
      '$path does not exist.'
    else if (!files.hasKey(path))
      '$path has no key after ${NativeFiles.variable}=.',
    if (files.read(path) != null && isIgnored(files.root, path) == false)
      'git sees $path. Add it to .gitignore, and take it out of git if it was '
          'committed.',
  ];
}
