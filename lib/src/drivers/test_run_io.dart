import 'dart:io';

/// Whether `flutter test` runs this code. It sets the variable for its own
/// process, so a phone and a desktop app never have it.
bool get isTestRun => Platform.environment.containsKey('FLUTTER_TEST');
