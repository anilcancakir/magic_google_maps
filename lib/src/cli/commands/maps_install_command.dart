import 'dart:convert';
import 'dart:io';

import 'package:dowel/dowel.dart';

import '../native_files.dart';

/// `maps:install`, writes the config and the place of the Google Maps key.
///
/// The key gets a place on both platforms, not a value: an empty
/// `android/maps.properties` behind a Gradle placeholder and the manifest, and
/// an empty `ios/Flutter/Maps.xcconfig` behind `Info.plist` and
/// `AppDelegate.swift`. Both files go to `.gitignore`. A key that the app
/// already hands to Google in another way is left alone, and so is everything a
/// former run wrote. What it cannot place, in a file of an unusual shape or in
/// an Objective-C delegate, it prints for a person to add.
///
/// ```bash
/// dart run magic:dowel maps:install
/// dart run magic:dowel maps:install --dry-run
/// ```
class MapsInstallCommand extends DowelInstallCommand {
  @override
  String get signature => 'maps:install $baseFlags';

  @override
  String get description =>
      'Write the magic_google_maps config and the place of the Google Maps key on '
      'Android and iOS.';

  @override
  String pluginName(DowelContext ctx) => 'magic_google_maps';

  /// The folder of this package, from the package config of the app at
  /// [projectRoot], or null when the app did not resolve it. Overridable in
  /// tests.
  ///
  /// A compiled dispatcher has no package config of its own, so the file is
  /// read rather than asked for through `Isolate`.
  String? resolvePackageRoot(String projectRoot) {
    Directory directory = Directory(projectRoot).absolute;
    while (true) {
      final File config = File(
        '${directory.path}/.dart_tool/package_config.json',
      );
      if (config.existsSync()) {
        final Map<String, dynamic> json =
            jsonDecode(config.readAsStringSync()) as Map<String, dynamic>;
        final Map<String, dynamic>? package =
            (json['packages'] as List<dynamic>)
                .cast<Map<String, dynamic>>()
                .where(
                  (Map<String, dynamic> each) =>
                      each['name'] == 'magic_google_maps',
                )
                .firstOrNull;

        return package == null
            ? null
            : config.uri.resolve('${package['rootUri']}/').toFilePath();
      }
      if (directory.parent.path == directory.path) return null;
      directory = directory.parent;
    }
  }

  @override
  Future<int> handle(DowelContext ctx) async {
    final InstallContext context = buildContext(ctx);

    // 1. The config stub comes with the package.
    final String? packageRoot = resolvePackageRoot(context.projectRoot);
    if (packageRoot == null) {
      ctx.output.error(
        'magic_google_maps is not resolved in this project. '
        'Run `flutter pub get` first.',
      );
      return 1;
    }

    // 2. Everything goes into one transaction, or none of it.
    final PluginInstaller installer = PluginInstaller(
      context,
      pluginName: pluginName(ctx),
    );
    final _KeyPlan plan = _KeyPlan(installer, NativeFiles(context.projectRoot));
    if (plan.isMagicApp) {
      _stageConfig(
        installer,
        context,
        stubs: '$packageRoot/assets/stubs',
        force: isForce(ctx),
      );
    }
    plan.stage();

    final TransactionResult result = await installer.commit(
      dryRun: isDryRun(ctx),
      force: isForce(ctx),
    );

    // 3. What is left for a person.
    final int exitCode = _render(ctx, result);
    if (exitCode == 0) plan.byHand.forEach(ctx.output.warning);
    if (result is InstallSuccess) {
      ctx.output.info(
        'Type the keys into ${NativeFiles.properties} and '
        '${NativeFiles.xcconfig}, then run `dart run magic:dowel maps:doctor`.',
      );
    }

    return exitCode;
  }

  /// A config the app edited stays as it is, unless [force] is set.
  void _stageConfig(
    PluginInstaller installer,
    InstallContext context, {
    required String stubs,
    required bool force,
  }) {
    final WriteFile config = WriteFile(
      targetPath: 'lib/config/magic_google_maps.dart',
      content: context.stubs.load(
        'install/magic_google_maps_config',
        searchPaths: <String>[stubs],
      ),
    );
    final bool isEdited = ConflictDetector(context)
        .detect(<InstallOperation>[config], pluginName: 'magic_google_maps')
        .isNotEmpty;
    if (!isEdited || force) {
      installer.writeFile(
        targetPath: config.targetPath,
        content: config.content,
      );
    }

    installer
      ..injectProvider('MagicGoogleMapsServiceProvider')
      ..injectConfigFactory(
        'magicGoogleMapsConfig',
        package: 'config/magic_google_maps.dart',
      );
  }

  int _render(DowelContext ctx, TransactionResult result) {
    switch (result) {
      case InstallSuccess(:final opCount):
        ctx.output.success('magic_google_maps set up ($opCount steps).');
        return 0;
      case InstallDryRun(:final opCount):
        ctx.output.info('[dry-run] $opCount steps staged; no files written.');
        return 0;
      case InstallConflict(:final conflicts):
        final String paths = conflicts
            .map((FileConflict conflict) => conflict.absPath)
            .join(', ');
        ctx.output.error(
          'Conflict on $paths. Re-run with --force to overwrite.',
        );
        return 1;
      case InstallError(:final error):
        ctx.output.error('Install failed: $error');
        return 1;
    }
  }
}

/// Stages the place of the key on both platforms.
class _KeyPlan {
  _KeyPlan(this._installer, this._files);

  final PluginInstaller _installer;
  final NativeFiles _files;

  /// What did not fit into the app's files, in words for a person.
  final List<String> byHand = <String>[];

  /// Whether the app has a list of providers to add to. `MagicMap` works
  /// without one, so an app without it gets the place of the key only.
  bool get isMagicApp => _files.read(NativeFiles.appConfig) != null;

  /// Written out in the script `java.util` would not be found: Gradle's own
  /// `java` stands in the way.
  static const String _kotlinImport = 'import java.util.Properties';

  static const String _kotlin =
      '''
\n        // The Google Maps key, from a file git does not see.
        manifestPlaceholders["${NativeFiles.placeholder}"] = Properties().apply {
            val source = rootProject.file("maps.properties")
            if (source.exists()) source.inputStream().use { load(it) }
        }.getProperty("${NativeFiles.variable}", "").trim()''';

  static const String _groovy = '''
\n        // The Google Maps key, from a file git does not see.
        def mapsProperties = new Properties()
        if (rootProject.file("maps.properties").exists()) {
            rootProject.file("maps.properties").withInputStream { mapsProperties.load(it) }
        }
        manifestPlaceholders["${NativeFiles.placeholder}"] = mapsProperties.getProperty("${NativeFiles.variable}", "").trim()''';

  static const String _swift =
      '''
\n    // The Google Maps key, from Info.plist. Google wants it before the first map.
    if let key = Bundle.main.object(forInfoDictionaryKey: "${NativeFiles.plistKey}") as? String, !key.isEmpty {
      GMSServices.provideAPIKey(key)
    }''';

  static const String _objectiveC =
      '''
\n#import <GoogleMaps/GoogleMaps.h>

    // The Google Maps key, from Info.plist. Google wants it before the first map.
    NSString *mapsKey = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"${NativeFiles.plistKey}"];
    if (mapsKey.length > 0) {
      [GMSServices provideAPIKey:mapsKey];
    }''';

  static final RegExp _defaultConfig = RegExp(r'defaultConfig\s*\{');

  static final RegExp _launch = RegExp(
    r'didFinishLaunchingWithOptions[^{]*->\s*Bool\s*\{',
  );

  static final RegExp _firstImport = RegExp(r'^import ', multiLine: true);

  void stage() {
    final List<String> secrets = <String>[
      if (_stageAndroid()) NativeFiles.properties,
      if (_stageIos()) NativeFiles.xcconfig,
    ];
    _stageGitignore(secrets);
  }

  /// Whether [NativeFiles.properties] feeds the key.
  bool _stageAndroid() {
    final String? gradle = _files.gradle;
    if (gradle == null || _files.read(NativeFiles.manifest) == null) {
      return false;
    }

    const String ours = '\${${NativeFiles.placeholder}}';
    final String? value = _files.metaDataValue;
    if (value != null && value != ours) return false;

    if (value == null) {
      _installer.injectAndroidMetaData(name: NativeFiles.metaData, value: ours);
    }
    final String script = _files.read(gradle)!;
    if (!script.contains(NativeFiles.placeholder)) {
      final bool isKotlin = gradle.endsWith('.kts');
      final String code = isKotlin ? _kotlin : _groovy;
      if (_defaultConfig.hasMatch(script)) {
        if (isKotlin) {
          _addImport(gradle, _kotlinImport, before: RegExp(r'^'), gap: '\n');
        }
        _installer.injectAfter(
          targetFile: gradle,
          pattern: _defaultConfig,
          code: code,
        );
      } else {
        final String import = isKotlin
            ? '`$_kotlinImport` at its top and '
            : '';
        byHand.add(
          'Add ${import}this to the default config in $gradle:\n$code',
        );
      }
    }
    _writeOnce(
      NativeFiles.properties,
      '# The Google Maps key of the Android app. Git ignores this file.\n'
      '${NativeFiles.variable}=\n',
    );

    return true;
  }

  /// Whether [NativeFiles.xcconfig] feeds the key.
  bool _stageIos() {
    final String? plist = _files.read(NativeFiles.infoPlist);
    if (plist == null) return false;

    final String path = _files.delegate;
    final String delegate = _files.code(path);
    final bool isProvided = delegate.contains('provideAPIKey');
    if (isProvided && !delegate.contains(NativeFiles.plistKey)) return false;

    if (!isProvided) {
      if (path == NativeFiles.appDelegate) {
        _stageDelegate(_files.read(path));
      } else {
        byHand.add(
          'Add this import to $path, and the rest to the start of its launch '
          'method:\n$_objectiveC',
        );
      }
    }
    if (!plist.contains('<key>${NativeFiles.plistKey}</key>')) {
      _installer.injectInfoPlistKey(
        key: NativeFiles.plistKey,
        value: '\$(${NativeFiles.variable})',
      );
    }
    for (final String config in _files.buildConfigs) {
      if (_files.read(config)!.contains('"Maps.xcconfig"')) continue;
      _installer.injectAfter(
        targetFile: config,
        pattern: RegExp(r'^.*"Generated\.xcconfig".*$', multiLine: true),
        code: '\n#include? "Maps.xcconfig"',
      );
    }
    _writeOnce(
      NativeFiles.xcconfig,
      '// The Google Maps key of the iOS app. Git ignores this file.\n'
      '${NativeFiles.variable}=\n',
    );

    return true;
  }

  /// The first lines of the launch method come before any engine, in the
  /// classic delegate and in the one with an implicit engine.
  void _stageDelegate(String? delegate) {
    if (delegate == null ||
        !_launch.hasMatch(delegate) ||
        !_firstImport.hasMatch(delegate)) {
      byHand.add(
        'Import GoogleMaps in the app delegate of ios/Runner, and add this to '
        'the start of its launch method:\n$_swift',
      );
      return;
    }

    _addImport(
      NativeFiles.appDelegate,
      'import GoogleMaps',
      before: _firstImport,
    );
    _installer.injectAfter(
      targetFile: NativeFiles.appDelegate,
      pattern: _launch,
      code: _swift,
    );
  }

  void _stageGitignore(List<String> secrets) {
    final String? ignored = _files.read('.gitignore');
    final List<String> missing = secrets
        .map((String path) => '/$path')
        .where((String line) => !(ignored ?? '').split('\n').contains(line))
        .toList();
    if (missing.isEmpty) return;

    final String code =
        '# The Google Maps keys.\n${missing.map((line) => '$line\n').join()}';
    if (ignored == null) {
      _installer.writeFile(targetPath: '.gitignore', content: code);
      return;
    }
    _installer.injectAfter(
      targetFile: '.gitignore',
      pattern: RegExp(r'$'),
      code: '${ignored.isEmpty || ignored.endsWith('\n') ? '' : '\n'}\n$code',
    );
  }

  /// Puts [import] and [gap] before the match of [before] in [path], unless the
  /// code there has it. The installer skips a text the file already holds, in a
  /// comment too, so a commented out import gets a line of its own above the
  /// new one.
  void _addImport(
    String path,
    String import, {
    required RegExp before,
    String gap = '',
  }) {
    if (_files.code(path).contains(import)) return;

    final String note = _files.read(path)!.contains(import)
        ? '// For the Google Maps key.\n'
        : '';
    _installer.injectBefore(
      targetFile: path,
      pattern: before,
      code: '$note$import\n$gap',
    );
  }

  void _writeOnce(String path, String content) {
    if (_files.read(path) != null) return;

    _installer.writeFile(targetPath: path, content: content);
  }
}
