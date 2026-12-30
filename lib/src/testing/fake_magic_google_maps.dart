import 'package:flutter/widgets.dart';

import '../camera/map_camera.dart';
import '../camera/map_projection.dart';
import '../drivers/map_driver.dart';
import '../drivers/pretended_map_driver.dart';
import '../map_mark.dart';
import '../map_position.dart';
import '../map_view.dart';

/// The driver `MagicGoogleMaps.fake` installs: the pretended map, with a record of
/// what the app shows on it and where it sends the camera.
///
/// With more than one map it speaks of the one built last among those that are
/// still there.
///
/// ```dart
/// final FakeMagicGoogleMaps maps = MagicGoogleMaps.fake();
/// await tester.pumpWidget(const NearbyPage());
///
/// maps.tapMark('a');
/// await tester.pumpAndSettle();
///
/// maps.assertSelected('a');
/// maps.assertShows(const MapPosition(41, 29));
/// ```
final class FakeMagicGoogleMaps implements MapDriver {
  final PretendedMapDriver _pretended = const PretendedMapDriver();
  final List<MapCamera> _moves = <MapCamera>[];

  /// The maps that are there, the one built last at the end.
  final List<_RecordedMapState> _maps = <_RecordedMapState>[];

  MapScene? get _scene => _maps.lastOrNull?.widget.scene;

  MapCameraPort? get _port => _maps.lastOrNull?.port;

  /// The marks on the map, or none while there is no map.
  List<MapMark> get marks => _scene?.marks ?? const <MapMark>[];

  /// What the map shows, or null while there is no map. During an animation it
  /// is the view the animation ends in.
  MapView? get view => _port?.projection.view;

  /// The cameras a `MagicMapController` asked for, oldest first.
  List<MapCamera> get moves => List<MapCamera>.unmodifiable(_moves);

  @override
  Widget build(BuildContext context, MapScene scene) =>
      _RecordedMap(fake: this, scene: scene);

  /// Taps the mark [id], whether it is in view or not.
  ///
  /// Throws an [AssertionError] when it is not on the map or nobody listens.
  void tapMark(String id) {
    assertMark(id);
    final ValueChanged<String>? onMarkTap = _scene?.onMarkTap;
    if (onMarkTap == null) {
      throw AssertionError(
        'Expected the map to listen to taps on its marks, but it does not.',
      );
    }

    onMarkTap(id);
  }

  /// Taps the map at [position], beside the marks.
  ///
  /// Throws an [AssertionError] when there is no map or nobody listens.
  void tapMap(MapPosition position) {
    final ValueChanged<MapPosition>? onMapTap = _scene?.onMapTap;
    if (onMapTap == null) {
      throw AssertionError(
        'Expected the map to listen to taps, but it does not.',
      );
    }

    onMapTap(position);
  }

  /// Assert that a mark [id] is on the map.
  void assertMark(String id) {
    if (marks.any((MapMark mark) => mark.id == id)) return;

    throw AssertionError(
      'Expected the mark "$id" on the map. Its marks: ${_ids(marks)}.',
    );
  }

  /// Assert that the map has exactly the marks [ids], in any order.
  void assertMarks(Iterable<String> ids) {
    final Set<String> shown = marks.map((MapMark mark) => mark.id).toSet();
    final Set<String> expected = ids.toSet();
    if (shown.length == expected.length && shown.containsAll(expected)) return;

    throw AssertionError(
      'Expected the marks ${expected.join(', ')}, '
      'but the map has ${_ids(marks)}.',
    );
  }

  /// Assert that the mark [id], and no other, is selected.
  void assertSelected(String id) {
    final Iterable<MapMark> selected = _selected;
    if (selected.length == 1 && selected.first.id == id) return;

    throw AssertionError(
      'Expected only the mark "$id" to be selected. '
      'Selected: ${_ids(selected)}.',
    );
  }

  /// Assert that no mark is selected.
  void assertNothingSelected() {
    final Iterable<MapMark> selected = _selected;
    if (selected.isEmpty) return;

    throw AssertionError(
      'Expected no selected mark, but ${_ids(selected)} is.',
    );
  }

  /// Assert that [position] lies in the part of the map its padding leaves
  /// free.
  void assertShows(MapPosition position) {
    final MapProjection? projection = _port?.projection;
    if (projection != null &&
        projection.free.inflate(0.5).contains(projection.toScreen(position))) {
      return;
    }

    throw AssertionError(
      projection == null
          ? 'Expected the map to show $position, but there is no map.'
          : 'Expected the map to show $position, but it shows '
                '${projection.view}.',
    );
  }

  /// Assert that a `MagicMapController` moved the camera.
  void assertMoved() {
    if (_moves.isNotEmpty) return;

    throw AssertionError(
      'Expected the controller to have moved the map, but it did not.',
    );
  }

  /// Assert that no `MagicMapController` moved the camera. A drag does not
  /// count.
  void assertNotMoved() {
    if (_moves.isEmpty) return;

    throw AssertionError(
      'Expected the controller to leave the map alone, but it moved it '
      '${_moves.length} time(s), last to ${_moves.last}.',
    );
  }

  Iterable<MapMark> get _selected =>
      marks.where((MapMark mark) => mark.selected);

  static String _ids(Iterable<MapMark> marks) =>
      marks.isEmpty ? 'none' : marks.map((MapMark mark) => mark.id).join(', ');
}

/// One map of the fake, which knows its scene and its camera while it is there.
class _RecordedMap extends StatefulWidget {
  const _RecordedMap({required this.fake, required this.scene});

  final FakeMagicGoogleMaps fake;
  final MapScene scene;

  @override
  State<_RecordedMap> createState() => _RecordedMapState();
}

class _RecordedMapState extends State<_RecordedMap> {
  MapCameraPort? port;

  @override
  void dispose() {
    widget.fake._maps.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    widget.fake._maps
      ..remove(this)
      ..add(this);
    final MapScene scene = widget.scene;

    return widget.fake._pretended.build(
      context,
      scene.reportingTo(
        onReady: (MapCameraPort ready) {
          final _RecordingPort recording = _RecordingPort(
            ready,
            widget.fake._moves,
          );
          port = recording;
          scene.onReady(recording);
        },
      ),
    );
  }
}

class _RecordingPort implements MapCameraPort {
  _RecordingPort(this._port, this._moves);

  final MapCameraPort _port;
  final List<MapCamera> _moves;

  @override
  MapProjection get projection => _port.projection;

  @override
  void move(MapCamera camera, {required bool animated}) {
    _moves.add(camera);
    _port.move(camera, animated: animated);
  }
}
