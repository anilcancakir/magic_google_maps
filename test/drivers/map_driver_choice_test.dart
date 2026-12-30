import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_google_maps/magic_google_maps.dart';
import 'package:magic_google_maps/src/drivers/map_driver_choice.dart';

MapDriver _choose(
  String configured, {
  bool isTester = false,
  bool isWeb = false,
  bool isTvOS = false,
  TargetPlatform platform = TargetPlatform.iOS,
}) => chooseMapDriver(
  configured,
  isTester: isTester,
  isWeb: isWeb,
  isTvOS: isTvOS,
  platform: platform,
);

void main() {
  test('a phone draws what the config names', () {
    for (final TargetPlatform platform in <TargetPlatform>[
      TargetPlatform.android,
      TargetPlatform.iOS,
    ]) {
      expect(_choose('google', platform: platform), isA<GoogleMapDriver>());
      expect(
        _choose('pretended', platform: platform),
        isA<PretendedMapDriver>(),
      );
    }
  });

  test('the tester draws the pretended map whatever the config names', () {
    expect(_choose('google', isTester: true), isA<PretendedMapDriver>());
    expect(_choose('pretended', isTester: true), isA<PretendedMapDriver>());
  });

  test('google elsewhere says what to do instead of failing in a plugin', () {
    for (final MapDriver Function() choice in <MapDriver Function()>[
      () => _choose('google', isWeb: true),
      () => _choose('google', isTvOS: true),
      () => _choose('google', platform: TargetPlatform.linux),
    ]) {
      expect(
        choice,
        throwsA(
          isA<UnsupportedError>().having(
            (UnsupportedError error) => error.message,
            'message',
            contains('pretended'),
          ),
        ),
      );
    }
    expect(_choose('pretended', isWeb: true), isA<PretendedMapDriver>());
  });

  test('an unknown name is refused, also in a test run', () {
    for (final bool isTester in <bool>[false, true]) {
      expect(
        () => _choose('gogle', isTester: isTester),
        throwsA(
          isA<ArgumentError>().having(
            (ArgumentError error) => '$error',
            'message',
            allOf(contains('gogle'), contains('google, pretended')),
          ),
        ),
      );
    }
  });

  test('flutter test counts as the tester', () {
    expect(drawsWithoutPhone, isTrue);
  });
}
