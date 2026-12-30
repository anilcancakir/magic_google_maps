import 'dart:io';

import 'package:dowel/dowel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_google_maps/cli.dart';

/// Stands for a real key. No command may ever print it.
const String _key = 'not-a-real-key-0123456789';

class _Install extends MapsInstallCommand {
  _Install(this.root);

  final Directory root;

  @override
  String? resolvePackageRoot(String projectRoot) => Directory.current.path;

  @override
  InstallContext buildContext(DowelContext ctx) =>
      InstallContext.real(ctx, projectRoot: root.path);
}

class _Doctor extends MapsDoctorCommand {
  _Doctor(this.root, {this.ignored = true});

  final Directory root;
  final bool? ignored;

  @override
  String getProjectRoot() => root.path;

  @override
  bool? isIgnored(String root, String path) => ignored;
}

const String _kotlin = '''
android {
    defaultConfig {
        applicationId = "com.example.app"
    }
}
''';

const String _manifest = r'''
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <application android:label="Example" android:name="${applicationName}">
        <meta-data android:name="flutterEmbedding" android:value="2" />
    </application>
</manifest>
''';

const String _plist = '''
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleName</key>
	<string>example</string>
</dict>
</plist>
''';

const String _implicitDelegate = '''
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
''';

const String _classicDelegate = '''
import UIKit
import Flutter

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
''';

const String _objcDelegate = '''
#import "AppDelegate.h"
#import "GeneratedPluginRegistrant.h"

@implementation AppDelegate

- (BOOL)application:(UIApplication *)application
    didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
  [GeneratedPluginRegistrant registerWithRegistry:self];
  return [super application:application didFinishLaunchingWithOptions:launchOptions];
}

@end
''';

const String _appConfig = '''
import 'package:magic/magic.dart';

Map<String, dynamic> get appConfig => {
  'app': {
    'providers': [
      (app) => RouteServiceProvider(app),
    ],
  },
};
''';

const String _main = '''
import 'package:flutter/widgets.dart';
import 'package:magic/magic.dart';
import 'config/app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Magic.init(
    configFactories: [
      () => appConfig,
    ],
  );
  runApp(MagicApplication(title: 'Example'));
}
''';

void main() {
  late Directory root;

  void write(String path, String content) => File('${root.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  String read(String path) => File('${root.path}/$path').readAsStringSync();

  bool exists(String path) => File('${root.path}/$path').existsSync();

  setUp(() {
    root = Directory.systemTemp.createTempSync('magic_google_maps_cli.');
    write('pubspec.yaml', 'name: example\n');
    write('.gitignore', '/build/');
    write('lib/config/app.dart', _appConfig);
    write('lib/main.dart', _main);
    write('android/app/build.gradle.kts', _kotlin);
    write('android/app/src/main/AndroidManifest.xml', _manifest);
    write('ios/Runner/Info.plist', _plist);
    write('ios/Runner/AppDelegate.swift', _implicitDelegate);
    write('ios/Flutter/Debug.xcconfig', '#include "Generated.xcconfig"\n');
    write('ios/Flutter/Release.xcconfig', '#include "Generated.xcconfig"\n');
    write('ios/Flutter/Generated.xcconfig', '// generated\n');
  });

  tearDown(() => root.deleteSync(recursive: true));

  Future<(int, String)> install({bool dryRun = false}) async {
    final BufferedOutput output = BufferedOutput();
    final int code = await _Install(root).handle(
      DowelContext.bare(
        MapInput(<String, dynamic>{
          'force': false,
          'dry-run': dryRun,
          'non-interactive': true,
          'no-bootstrap': false,
        }),
        output,
      ),
    );

    return (code, output.content);
  }

  Future<(int, String)> doctor({bool? ignored = true}) async {
    final BufferedOutput output = BufferedOutput();
    final int code = await _Doctor(
      root,
      ignored: ignored,
    ).handle(DowelContext.bare(MapInput(<String, dynamic>{}), output));
    expect(output.content, isNot(contains(_key)));

    return (code, output.content);
  }

  Map<String, String> snapshot() => <String, String>{
    for (final File file in root.listSync(recursive: true).whereType<File>())
      if (!file.path.contains('/.dowel/')) file.path: file.readAsStringSync(),
  };

  group('maps:install', () {
    test('writes the way of the key through both platforms', () async {
      final (int code, String output) = await install();

      expect(code, 0, reason: output);
      expect(
        read('android/app/src/main/AndroidManifest.xml'),
        allOf(
          contains('com.google.android.geo.API_KEY'),
          contains(r'android:value="${mapsApiKey}"'),
        ),
      );
      expect(
        read('android/app/build.gradle.kts'),
        allOf(
          contains('defaultConfig {\n'),
          contains('manifestPlaceholders["mapsApiKey"]'),
          contains('applicationId = "com.example.app"'),
        ),
      );
      expect(read('android/maps.properties'), endsWith('\nMAPS_API_KEY=\n'));

      expect(
        read('ios/Runner/Info.plist'),
        matches(
          RegExp(
            r'<key>GoogleMapsApiKey</key>\s*<string>\$\(MAPS_API_KEY\)</string>',
          ),
        ),
      );
      expect(read('ios/Flutter/Maps.xcconfig'), endsWith('\nMAPS_API_KEY=\n'));
      for (final String name in <String>['Debug', 'Release']) {
        expect(
          read('ios/Flutter/$name.xcconfig'),
          '#include "Generated.xcconfig"\n#include? "Maps.xcconfig"\n',
        );
      }
      expect(read('ios/Flutter/Generated.xcconfig'), '// generated\n');
      expect(
        read('.gitignore').split('\n'),
        containsAll(<String>[
          '/build/',
          '/android/maps.properties',
          '/ios/Flutter/Maps.xcconfig',
        ]),
      );

      expect(
        read('lib/config/magic_google_maps.dart'),
        contains('magicGoogleMapsConfig'),
      );
      expect(
        read('lib/config/app.dart'),
        contains('MagicGoogleMapsServiceProvider'),
      );
      expect(read('lib/main.dart'), contains('magicGoogleMapsConfig'));
    });

    for (final (String name, String delegate) in <(String, String)>[
      ('with an implicit engine', _implicitDelegate),
      ('of the classic shape', _classicDelegate),
    ]) {
      test('provides the key first in a delegate $name', () async {
        write('ios/Runner/AppDelegate.swift', delegate);
        await install();
        final String swift = read('ios/Runner/AppDelegate.swift');

        expect(swift, startsWith('import GoogleMaps\n'));
        expect(
          swift.indexOf('GMSServices.provideAPIKey(key)'),
          allOf(
            greaterThan(swift.indexOf('-> Bool {')),
            lessThan(swift.indexOf('return super.application')),
          ),
        );
        if (name.contains('classic')) {
          expect(
            swift.indexOf('GMSServices.provideAPIKey(key)'),
            lessThan(swift.indexOf('GeneratedPluginRegistrant')),
          );
        }
      });
    }

    test('reads the key file in Kotlin as Java reads properties', () async {
      await install();
      final String script = read('android/app/build.gradle.kts');

      expect(script, startsWith('import java.util.Properties\n'));
      expect(script, contains('.getProperty("MAPS_API_KEY", "")'));
      expect(script, isNot(contains('startsWith')));

      write('android/maps.properties', 'MAPS_API_KEY = $_key\n');
      write('ios/Flutter/Maps.xcconfig', 'MAPS_API_KEY = $_key\n');
      expect((await doctor()).$1, 0);
      final Map<String, String> before = snapshot();
      await install();
      expect(snapshot(), before);
    });

    test('a commented out call is no call', () async {
      write(
        'ios/Runner/AppDelegate.swift',
        _implicitDelegate.replaceFirst(
          '    return super',
          '    // GMSServices.provideAPIKey(Secrets.maps)\n'
              '    /* import GoogleMaps */\n'
              '    return super',
        ),
      );

      await install();

      final String swift = read('ios/Runner/AppDelegate.swift');
      expect(swift, contains(RegExp(r'^import GoogleMaps$', multiLine: true)));
      expect(swift, contains('GMSServices.provideAPIKey(key)'));
    });

    for (final String name in <String>['AppDelegate.m', 'AppDelegate.mm']) {
      test('says what to paste into $name, and writes the rest', () async {
        File('${root.path}/ios/Runner/AppDelegate.swift').deleteSync();
        write('ios/Runner/$name', _objcDelegate);

        final (int code, String output) = await install();

        expect(code, 0, reason: output);
        expect(output, contains('#import <GoogleMaps/GoogleMaps.h>'));
        expect(output, contains('[GMSServices provideAPIKey:mapsKey];'));
        expect(read('ios/Runner/$name'), _objcDelegate);
        expect(exists('ios/Runner/AppDelegate.swift'), isFalse);
        expect(exists('ios/Flutter/Maps.xcconfig'), isTrue);
        expect(
          (await doctor()).$2,
          contains('$name does not call GMSServices.provideAPIKey'),
        );

        // With the lines pasted, the way is whole and stays as it is.
        write(
          'ios/Runner/$name',
          _objcDelegate.replaceFirst(
            '  [GeneratedPluginRegistrant',
            '  NSString *mapsKey = [[NSBundle mainBundle] '
                'objectForInfoDictionaryKey:@"GoogleMapsApiKey"];\n'
                '  [GMSServices provideAPIKey:mapsKey];\n'
                '  [GeneratedPluginRegistrant',
          ),
        );
        write('android/maps.properties', 'MAPS_API_KEY=$_key\n');
        write('ios/Flutter/Maps.xcconfig', 'MAPS_API_KEY=$_key\n');
        final Map<String, String> before = snapshot();
        await install();
        expect(snapshot(), before);
        expect((await doctor()).$1, 0);
      });

      test('leaves a key that $name hands over another way', () async {
        File('${root.path}/ios/Runner/AppDelegate.swift').deleteSync();
        final String delegate = _objcDelegate.replaceFirst(
          '  [GeneratedPluginRegistrant',
          '  [GMSServices provideAPIKey:Secrets.maps];\n'
              '  [GeneratedPluginRegistrant',
        );
        write('ios/Runner/$name', delegate);

        final (int code, String output) = await install();

        expect(code, 0, reason: output);
        expect(output, isNot(contains('provideAPIKey:mapsKey')));
        expect(read('ios/Runner/$name'), delegate);
        expect(read('ios/Runner/Info.plist'), _plist);
        expect(exists('ios/Flutter/Maps.xcconfig'), isFalse);
        expect(
          read('ios/Flutter/Debug.xcconfig'),
          '#include "Generated.xcconfig"\n',
        );
        expect((await doctor()).$2, contains('iOS\n  ok'));
      });
    }

    test('writes Groovy into a Groovy file', () async {
      File('${root.path}/android/app/build.gradle.kts').deleteSync();
      write('android/app/build.gradle', _kotlin);

      await install();

      expect(
        read('android/app/build.gradle'),
        allOf(
          contains('new Properties()'),
          contains('manifestPlaceholders["mapsApiKey"]'),
        ),
      );
    });

    test('a second run changes nothing, keys and an own config stay', () async {
      await install();
      write('android/maps.properties', 'MAPS_API_KEY=$_key\n');
      write('ios/Flutter/Maps.xcconfig', 'MAPS_API_KEY=$_key\n');
      write(
        'lib/config/magic_google_maps.dart',
        "${read('lib/config/magic_google_maps.dart')}// mine\n",
      );
      final Map<String, String> before = snapshot();

      final (int code, String output) = await install();

      expect(code, 0, reason: output);
      expect(output, isNot(contains(_key)));
      expect(snapshot(), before);
      final Iterable<File> records = Directory('${root.path}/.dowel')
          .listSync(recursive: true)
          .whereType<File>();
      for (final File record in records) {
        expect(record.readAsStringSync(), isNot(contains(_key)));
      }
    });

    test('a key that comes another way is left alone', () async {
      write(
        'android/app/src/main/AndroidManifest.xml',
        _manifest.replaceFirst(
          '<meta-data',
          '<meta-data android:name="com.google.android.geo.API_KEY" '
              'android:value="@string/maps_key"/>\n        <meta-data',
        ),
      );
      write(
        'ios/Runner/AppDelegate.swift',
        _implicitDelegate.replaceFirst(
          '    return super',
          '    GMSServices.provideAPIKey(Secrets.maps)\n    return super',
        ),
      );
      final String swift = read('ios/Runner/AppDelegate.swift');

      final (int code, _) = await install();

      expect(code, 0);
      expect(read('android/app/build.gradle.kts'), _kotlin);
      expect(read('ios/Runner/AppDelegate.swift'), swift);
      expect(read('ios/Runner/Info.plist'), _plist);
      expect(exists('android/maps.properties'), isFalse);
      expect(exists('ios/Flutter/Maps.xcconfig'), isFalse);
      expect(read('.gitignore'), '/build/');
    });

    test('says what to add where a file has another shape', () async {
      File('${root.path}/ios/Runner/AppDelegate.swift').deleteSync();
      write('android/app/build.gradle.kts', 'android {}\n');

      final (int code, String output) = await install();

      expect(code, 0, reason: output);
      expect(output, contains('Import GoogleMaps in the app delegate'));
      expect(
        output,
        contains('default config in android/app/build.gradle.kts'),
      );
    });

    test('an app without platform folders gets the config only', () async {
      Directory('${root.path}/android').deleteSync(recursive: true);
      Directory('${root.path}/ios').deleteSync(recursive: true);
      File('${root.path}/.gitignore').deleteSync();

      final (int code, String output) = await install();

      expect(code, 0, reason: output);
      expect(exists('lib/config/magic_google_maps.dart'), isTrue);
      expect(exists('android'), isFalse);
      expect(exists('.gitignore'), isFalse);
    });

    test('an app that is not a Magic app gets the place of the key', () async {
      File('${root.path}/lib/config/app.dart').deleteSync();

      final (int code, String output) = await install();

      expect(code, 0, reason: output);
      expect(exists('lib/config/magic_google_maps.dart'), isFalse);
      expect(read('lib/main.dart'), _main);
      expect(exists('android/maps.properties'), isTrue);
      expect((await doctor()).$2, isNot(contains('Config')));
    });

    test('a dry run writes nothing', () async {
      final Map<String, String> before = snapshot();

      final (int code, String output) = await install(dryRun: true);

      expect(code, 0);
      expect(output, contains('[dry-run]'));
      expect(snapshot(), before);
    });

    test('finds the package through the config of the app', () {
      write(
        '.dart_tool/package_config.json',
        '{"packages": [{"name": "magic_google_maps", "rootUri": "../with%20space"}]}',
      );

      final MapsInstallCommand command = MapsInstallCommand();
      expect(
        command.resolvePackageRoot('${root.path}/lib'),
        Directory('${root.path}/with space/').absolute.path,
      );

      write('.dart_tool/package_config.json', '{"packages": []}');
      expect(command.resolvePackageRoot(root.path), isNull);
    });
  });

  group('maps:doctor', () {
    test('names everything a fresh app lacks', () async {
      final (int code, String output) = await doctor();

      expect(code, 1);
      expect(
        output,
        contains('lib/config/magic_google_maps.dart does not exist'),
      );
      expect(output, contains('does not list MagicGoogleMapsServiceProvider'));
      expect(output, contains('does not hand magicGoogleMapsConfig'));
      expect(output, contains('no value for com.google.android.geo.API_KEY'));
      expect(output, contains('does not call GMSServices.provideAPIKey'));
    });

    test('after the install only the two keys are missing', () async {
      await install();

      final (int code, String output) = await doctor();
      expect(code, 1);
      expect(output, contains('2 issues found'));
      expect(output, contains('android/maps.properties has no key'));
      expect(output, contains('ios/Flutter/Maps.xcconfig has no key'));

      write('android/maps.properties', 'MAPS_API_KEY=$_key\n');
      write('ios/Flutter/Maps.xcconfig', 'MAPS_API_KEY = $_key\n');
      expect((await doctor()).$1, 0);
      expect((await doctor(ignored: null)).$1, 0);

      final (int seen, String warned) = await doctor(ignored: false);
      expect(seen, 1);
      expect(warned, contains('git sees android/maps.properties'));
      expect(warned, contains('git sees ios/Flutter/Maps.xcconfig'));
    });

    test('names a key in plain text without repeating it', () async {
      await install();
      write(
        'android/app/src/main/AndroidManifest.xml',
        read('android/app/src/main/AndroidManifest.xml')
            .replaceFirst(r'${mapsApiKey}', _key),
      );
      write(
        'ios/Runner/Info.plist',
        read('ios/Runner/Info.plist').replaceFirst(r'$(MAPS_API_KEY)', _key),
      );
      final (_, String output) = await doctor();
      expect(output, contains('AndroidManifest.xml holds a key in plain text'));
      expect(output, contains('Info.plist holds a key in plain text'));

      write(
        'ios/Runner/AppDelegate.swift',
        'GMSServices.provideAPIKey("$_key")\n',
      );
      expect(
        (await doctor()).$2,
        contains('AppDelegate.swift holds a key in plain text'),
      );
    });

    test('names a key in plain text in an Objective-C delegate', () async {
      File('${root.path}/ios/Runner/AppDelegate.swift').deleteSync();
      write(
        'ios/Runner/AppDelegate.m',
        '[GMSServices provideAPIKey:@"$_key"];\n',
      );

      expect(
        (await doctor()).$2,
        contains('AppDelegate.m holds a key in plain text'),
      );
    });

    test('warns when .env ships the pretended map', () async {
      await install();
      write('android/maps.properties', 'MAPS_API_KEY=$_key\n');
      write('ios/Flutter/Maps.xcconfig', 'MAPS_API_KEY=$_key\n');
      write('.env', 'APP_NAME=Example\nMAPS_DRIVER=google\n');
      expect((await doctor()).$2, isNot(contains('MAPS_DRIVER')));

      write('.env', 'APP_NAME=Example\nMAPS_DRIVER="pretended" # web\n');
      final (int code, String output) = await doctor();

      expect(code, 0, reason: output);
      expect(output, contains('.env sets MAPS_DRIVER=pretended'));
      expect(output, isNot(contains('Example')));
    });

    test('names a break in the middle of the way', () async {
      await install();
      write('android/app/build.gradle.kts', _kotlin);
      File('${root.path}/android/maps.properties').deleteSync();
      write('ios/Flutter/Debug.xcconfig', '#include "Generated.xcconfig"\n');

      final (_, String output) = await doctor();
      expect(output, contains('does not set the placeholder mapsApiKey'));
      expect(output, contains('android/maps.properties does not exist'));
      expect(output, contains('Debug.xcconfig does not include Maps.xcconfig'));

      write('ios/Runner/Info.plist', _plist);
      expect((await doctor()).$2, contains('no value for GoogleMapsApiKey'));
    });

    test('asks git whether a key file is left out', () {
      final MapsDoctorCommand command = MapsDoctorCommand();
      expect(command.isIgnored(root.path, 'android/maps.properties'), isNull);

      Process.runSync('git', <String>['init'], workingDirectory: root.path);
      expect(command.isIgnored(root.path, 'android/maps.properties'), isFalse);

      write('.gitignore', '/android/maps.properties\n');
      expect(command.isIgnored(root.path, 'android/maps.properties'), isTrue);
    });
  });
}
