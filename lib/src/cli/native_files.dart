import 'dart:io';

/// The native files of an app that carry the Google Maps key, as they are now.
///
/// The key itself is never part of an answer.
class NativeFiles {
  /// The files of the Flutter project at [root].
  const NativeFiles(this.root);

  /// The absolute path of the project.
  final String root;

  /// The config of a Magic app that lists its providers.
  static const String appConfig = 'lib/config/app.dart';

  /// The Android manifest that ships.
  static const String manifest = 'android/app/src/main/AndroidManifest.xml';

  /// Where the Android key is typed. Git ignores it.
  static const String properties = 'android/maps.properties';

  /// The class that starts an iOS app written in Swift.
  static const String appDelegate = 'ios/Runner/AppDelegate.swift';

  static const List<String> _delegates = <String>[
    appDelegate,
    'ios/Runner/AppDelegate.m',
    'ios/Runner/AppDelegate.mm',
  ];

  /// Comments, and the strings that keep what looks like one.
  static final RegExp _comments = RegExp(
    r'("(?:\\.|[^"\\\n])*")|//[^\n]*|/\*[\s\S]*?\*/',
  );

  /// The settings of the iOS app.
  static const String infoPlist = 'ios/Runner/Info.plist';

  /// Where the iOS key is typed. Git ignores it.
  static const String xcconfig = 'ios/Flutter/Maps.xcconfig';

  /// The `<meta-data>` Google's Android SDK reads the key from.
  static const String metaData = 'com.google.android.geo.API_KEY';

  /// The name in [properties] and [xcconfig].
  static const String variable = 'MAPS_API_KEY';

  /// The Gradle placeholder between [properties] and [manifest].
  static const String placeholder = 'mapsApiKey';

  /// The key in [infoPlist] between [xcconfig] and [appDelegate].
  static const String plistKey = 'GoogleMapsApiKey';

  /// The file's content, or null when it does not exist.
  String? read(String path) {
    final File file = File('$root/$path');

    return file.existsSync() ? file.readAsStringSync() : null;
  }

  /// The Swift or Objective-C file without its comments, empty when it does not
  /// exist.
  String code(String path) => (read(path) ?? '').replaceAllMapped(
    _comments,
    (Match match) => match.group(1) ?? '',
  );

  /// The class that starts the iOS app, in Swift or Objective-C. [appDelegate]
  /// when there is none.
  String get delegate => _delegates.firstWhere(
    (String path) => File('$root/$path').existsSync(),
    orElse: () => appDelegate,
  );

  /// The app's Gradle file in Kotlin or Groovy, or null when it has none.
  String? get gradle => <String>[
    'android/app/build.gradle.kts',
    'android/app/build.gradle',
  ].where((String path) => File('$root/$path').existsSync()).firstOrNull;

  /// The xcconfigs that Xcode builds the app with: those that take in what
  /// Flutter generates.
  List<String> get buildConfigs {
    final Directory directory = Directory('$root/ios/Flutter');
    if (!directory.existsSync()) return const <String>[];

    return directory
        .listSync()
        .whereType<File>()
        .map((File file) => 'ios/Flutter/${file.uri.pathSegments.last}')
        .where(
          (String path) =>
              path.endsWith('.xcconfig') &&
              path != xcconfig &&
              read(path)!.contains('"Generated.xcconfig"'),
        )
        .toList()
      ..sort();
  }

  /// The value of [metaData] in the Android manifest, or null without one.
  String? get metaDataValue {
    final String? xml = read(manifest);
    if (xml == null) return null;

    final String? element = RegExp(r'<meta-data\b[^>]*>')
        .allMatches(xml.replaceAll(RegExp(r'<!--[\s\S]*?-->'), ''))
        .map((RegExpMatch match) => match.group(0)!)
        .where((String element) => element.contains('"$metaData"'))
        .firstOrNull;

    return element == null
        ? null
        : RegExp('android:value="([^"]*)"').firstMatch(element)?.group(1) ?? '';
  }

  /// Whether [path] gives [variable] a value.
  bool hasKey(String path) => RegExp(
    '^[ \\t]*$variable[ \\t]*=[ \\t]*[^\\s/#]',
    multiLine: true,
  ).hasMatch(read(path) ?? '');
}
