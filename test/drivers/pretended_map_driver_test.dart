import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_google_maps/magic_google_maps.dart';
import 'package:magic_google_maps/src/drivers/pretended_ground.dart';
import 'package:magic_google_maps/src/marks/plain_pin.dart';

import '../support/map_app.dart';

const MapPosition _centre = MapPosition(41, 29);
const MapPosition _north = MapPosition(41.01, 29);
const MapPosition _far = MapPosition(42, 30);

const MapMark _a = MapMark(id: 'a', position: _centre, label: 'First');
const MapMark _b = MapMark(id: 'b', position: _north, label: 'Second');

Offset _centreOf(WidgetTester tester, String id) =>
    tester.getCenter(find.byKey(MapMark.keyOf(id)));

void main() {
  group('taps', () {
    testWidgets('a tap on a mark names it and leaves the map alone', (
      WidgetTester tester,
    ) async {
      final List<String> marks = <String>[];
      final List<MapPosition> places = <MapPosition>[];
      await tester.pumpWidget(
        mapApp(
          MagicMap(
            position: _centre,
            marks: const <MapMark>[_a, _b],
            onMarkTap: marks.add,
            onMapTap: places.add,
          ),
        ),
      );

      await tester.tap(find.byKey(MapMark.keyOf('b')));
      await tester.pumpAndSettle();

      expect(marks, <String>['b']);
      expect(places, isEmpty);
    });

    testWidgets('a mark keeps its tap where nobody listens for it', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final List<MapPosition> places = <MapPosition>[];
      await tester.pumpWidget(
        mapApp(
          MagicMap(
            position: _centre,
            marks: const <MapMark>[_a],
            onMapTap: places.add,
          ),
        ),
      );

      await tester.tap(find.byKey(MapMark.keyOf('a')));
      await tester.pumpAndSettle();

      expect(places, isEmpty);
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('First'))
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isFalse,
      );
      handle.dispose();
    });

    testWidgets('a tap beside the marks names the place', (
      WidgetTester tester,
    ) async {
      final List<MapPosition> places = <MapPosition>[];
      await tester.pumpWidget(
        mapApp(MagicMap(position: _centre, zoom: 12, onMapTap: places.add)),
      );

      await tester.tapAt(const Offset(195, 300));
      await tester.tapAt(const Offset(195, 200));

      expect(places.first.latitude, closeTo(41, 1e-6));
      expect(places.first.longitude, closeTo(29, 1e-6));
      expect(places.last.latitude, greaterThan(41));
    });

    testWidgets('a still map lets the tap through to its card', (
      WidgetTester tester,
    ) async {
      int taps = 0;
      await tester.pumpWidget(
        mapApp(
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => taps++,
            child: MagicMap(
              position: _centre,
              marks: const <MapMark>[_a],
              interactive: false,
              onMarkTap: (_) => fail('a still map takes no taps'),
              onMoved: (_) => fail('a still map is not dragged'),
            ),
          ),
        ),
      );

      await tester.tapAt(const Offset(195, 300));
      await tester.dragFrom(const Offset(100, 100), const Offset(0, 100));
      await tester.pumpAndSettle();

      expect(taps, 1);
    });
  });

  group('the camera', () {
    testWidgets('a drag takes the map along and reports it once', (
      WidgetTester tester,
    ) async {
      final List<MapView> views = <MapView>[];
      await tester.pumpWidget(
        mapApp(
          MagicMap(
            position: _centre,
            marks: const <MapMark>[_a],
            onMoved: views.add,
            onMapTap: (_) => fail('a drag is no tap'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(views, isEmpty);
      final Offset before = _centreOf(tester, 'a');

      await tester.dragFrom(const Offset(100, 100), const Offset(60, 90));
      await tester.pumpAndSettle();

      final Offset moved = _centreOf(tester, 'a') - before;
      expect(moved.dx, closeTo(60, 0.01));
      expect(moved.dy, closeTo(90, 0.01));
      expect(views, hasLength(1));
      expect(views.single.position.latitude, greaterThan(41));
      expect(views.single.position.longitude, lessThan(29));
      expect(views.single.zoom, 14);
    });

    testWidgets('two fingers zoom around their middle', (
      WidgetTester tester,
    ) async {
      final List<MapView> views = <MapView>[];
      await tester.pumpWidget(
        mapApp(MagicMap(position: _centre, zoom: 12, onMoved: views.add)),
      );
      final TestGesture left = await tester.startGesture(
        const Offset(145, 300),
        pointer: 21,
      );
      final TestGesture right = await tester.startGesture(
        const Offset(245, 300),
        pointer: 22,
      );
      await left.moveTo(const Offset(95, 300));
      await right.moveTo(const Offset(295, 300));
      await left.up();
      await tester.pump();
      expect(views, isEmpty, reason: 'a finger still holds the map');
      await right.up();
      await tester.pumpAndSettle();

      expect(views, hasLength(1));
      expect(views.single.zoom, closeTo(13, 0.05));
      expect(views.single.position.latitude, closeTo(41, 1e-3));
    });

    testWidgets('the wheel of a mouse zooms at the pointer', (
      WidgetTester tester,
    ) async {
      final List<MapView> views = <MapView>[];
      await tester.pumpWidget(
        mapApp(MagicMap(position: _centre, onMoved: views.add)),
      );

      await tester.sendEventToBinding(
        const PointerScrollEvent(
          position: Offset(195, 300),
          scrollDelta: Offset(0, -200),
        ),
      );
      await tester.pumpAndSettle();

      expect(views.single.zoom, 15);
      expect(views.single.position.latitude, closeTo(41, 1e-6));
    });

    testWidgets('the controller glides to a place and says when it is there', (
      WidgetTester tester,
    ) async {
      final MagicMapController controller = MagicMapController();
      final List<MapView> views = <MapView>[];
      await tester.pumpWidget(
        mapApp(
          MagicMap(
            position: _centre,
            marks: const <MapMark>[_b],
            controller: controller,
            onMoved: views.add,
          ),
        ),
      );

      controller.moveTo(_north, zoom: 16);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(views, isEmpty);
      expect(controller.view!.position, _north);
      expect(controller.view!.zoom, 16);

      await tester.pumpAndSettle();
      expect(views.single, controller.view);
      final Rect mark = tester.getRect(find.byKey(MapMark.keyOf('b')));
      expect(mark.bottomCenter.dx, closeTo(195, 0.01));
      expect(mark.bottomCenter.dy, closeTo(300, 0.01));
    });

    testWidgets('a finger stops a glide', (WidgetTester tester) async {
      final MagicMapController controller = MagicMapController();
      final List<MapView> views = <MapView>[];
      await tester.pumpWidget(
        mapApp(
          MagicMap(
            position: _centre,
            controller: controller,
            onMoved: views.add,
          ),
        ),
      );
      controller.moveTo(_north);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await tester.dragFrom(const Offset(100, 100), const Offset(0, -50));
      await tester.pumpAndSettle();

      expect(views, hasLength(1));
      expect(views.single.position.latitude, lessThan(41.009));
    });

    testWidgets('less motion means a jump', (WidgetTester tester) async {
      final MagicMapController controller = MagicMapController();
      final List<MapView> views = <MapView>[];
      await tester.pumpWidget(
        mapApp(
          MagicMap(
            position: _centre,
            controller: controller,
            onMoved: views.add,
          ),
          disableAnimations: true,
        ),
      );

      controller.moveTo(_north);
      expect(views, isEmpty, reason: 'never during the call');
      await tester.pump();

      expect(views.single.position, _north);
    });

    testWidgets('a move asked for before the map is there is made then', (
      WidgetTester tester,
    ) async {
      final MagicMapController controller = MagicMapController()
        ..moveTo(_centre)
        ..fit(const <MapPosition>[_centre, _north], animated: false);
      expect(controller.view, isNull);

      await tester.pumpWidget(
        mapApp(
          MagicMap(
            position: _far,
            controller: controller,
            padding: const EdgeInsets.only(bottom: 300),
            marks: const <MapMark>[_a, _b],
          ),
        ),
      );
      await tester.pumpAndSettle();

      const Rect free = Rect.fromLTWH(0, 0, 390, 300);
      for (final String id in <String>['a', 'b']) {
        final Rect mark = tester.getRect(find.byKey(MapMark.keyOf(id)));
        expect(free.contains(mark.bottomCenter), isTrue);
      }
    });

    testWidgets('a new padding keeps the place in the middle of what is left', (
      WidgetTester tester,
    ) async {
      Widget app(double bottom) => mapApp(
        MagicMap(
          position: _centre,
          marks: const <MapMark>[_a],
          padding: EdgeInsets.only(bottom: bottom),
        ),
      );
      await tester.pumpWidget(app(0));
      expect(
        tester.getRect(find.byKey(MapMark.keyOf('a'))).bottom,
        closeTo(300, 0.01),
      );

      await tester.pumpWidget(app(200));
      expect(
        tester.getRect(find.byKey(MapMark.keyOf('a'))).bottom,
        closeTo(200, 0.01),
      );
    });

    testWidgets('a controller can be swapped and outlives its map', (
      WidgetTester tester,
    ) async {
      final MagicMapController first = MagicMapController();
      final MagicMapController second = MagicMapController();
      Widget app(MagicMapController controller) =>
          mapApp(MagicMap(position: _centre, controller: controller));
      await tester.pumpWidget(app(first));
      expect(first.view, isNotNull);

      await tester.pumpWidget(app(second));
      expect(first.view, isNull);
      expect(second.view, isNotNull);

      await tester.pumpWidget(const SizedBox());
      expect(second.view, isNull);
      second.moveTo(_north);
    });
  });

  group('inside something that scrolls', () {
    Future<double> dragInList(
      WidgetTester tester, {
      required bool claims,
    }) async {
      final ScrollController scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        mapApp(
          SingleChildScrollView(
            controller: scroll,
            child: Column(
              children: <Widget>[
                SizedBox(
                  height: 400,
                  child: MagicMap(position: _centre, claimsGestures: claims),
                ),
                const SizedBox(height: 1000),
              ],
            ),
          ),
        ),
      );
      await tester.timedDragFrom(
        const Offset(195, 300),
        const Offset(0, -200),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();

      return scroll.offset;
    }

    testWidgets('the page takes a vertical drag', (WidgetTester tester) async {
      expect(await dragInList(tester, claims: false), greaterThan(100));
    });

    testWidgets('unless the map claims it', (WidgetTester tester) async {
      expect(await dragInList(tester, claims: true), 0);
    });
  });

  group('the marks', () {
    testWidgets('a picture gets its size, its anchor and the selection', (
      WidgetTester tester,
    ) async {
      final List<bool> drawn = <bool>[];
      await tester.pumpWidget(
        mapApp(
          MagicMap(
            position: _centre,
            marks: <MapMark>[
              MapMark(
                id: 'badge',
                position: _centre,
                label: 'Badge',
                selected: true,
                size: const Size(44, 30),
                anchor: Alignment.topLeft,
                builder: (_, bool selected) {
                  drawn.add(selected);

                  return const ColoredBox(color: Color(0xFFFF0000));
                },
              ),
            ],
          ),
        ),
      );

      expect(drawn, everyElement(isTrue));
      expect(find.byType(PlainPin), findsNothing);
      final Rect box = tester.getRect(find.byKey(MapMark.keyOf('badge')));
      expect(box.left, closeTo(195, 0.01));
      expect(box.top, closeTo(300, 0.01));
      expect(box.size, const Size(44, 30));
    });

    testWidgets('the selected one lies on top', (WidgetTester tester) async {
      final List<String> taps = <String>[];
      await tester.pumpWidget(
        mapApp(
          MagicMap(
            position: _centre,
            marks: const <MapMark>[
              MapMark(
                id: 'top',
                position: _centre,
                label: 'Top',
                selected: true,
              ),
              _a,
            ],
            onMarkTap: taps.add,
          ),
        ),
      );

      await tester.tapAt(_centreOf(tester, 'a'));

      expect(taps, <String>['top']);
    });

    testWidgets('two marks with one id are a mistake', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        mapApp(const MagicMap(position: _centre, marks: <MapMark>[_a, _a])),
      );

      expect(tester.takeException(), isAssertionError);
    });
  });

  group('a screen reader', () {
    testWidgets('reaches every mark in reading order, also outside the view', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final List<String> taps = <String>[];
      await tester.pumpWidget(
        mapApp(
          MagicMap(
            position: _centre,
            zoom: 14,
            marks: const <MapMark>[
              MapMark(
                id: 'south',
                position: MapPosition(39, 29),
                label: 'South',
              ),
              MapMark(
                id: 'middle',
                position: _centre,
                label: 'Middle',
                selected: true,
              ),
              MapMark(
                id: 'north',
                position: MapPosition(43, 29),
                label: 'North',
              ),
            ],
            onMarkTap: taps.add,
          ),
        ),
      );

      expect(
        tester.semantics
            .simulatedAccessibilityTraversal()
            .map((SemanticsNode node) => node.label)
            .where((String label) => label.isNotEmpty),
        <String>['North', 'Middle', 'South'],
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Middle')),
        isSemantics(isSelected: true, isButton: true, hasTapAction: true),
      );

      tester.semantics.tap(find.semantics.byLabel('South'));
      expect(taps, <String>['south']);
      handle.dispose();
    });

    testWidgets('hears nothing where the host has a list', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        mapApp(
          const MagicMap(
            position: _centre,
            marks: <MapMark>[_a],
            excludeFromSemantics: true,
          ),
        ),
      );

      expect(find.semantics.byLabel('First'), findsNothing);
      handle.dispose();
    });
  });

  group('the ground', () {
    Future<List<int>> pixels(
      WidgetTester tester,
      MapPosition position, {
      Brightness brightness = Brightness.light,
    }) async {
      final GlobalKey key = GlobalKey();
      await tester.pumpWidget(
        mapApp(
          RepaintBoundary(
            key: key,
            child: MagicMap(position: position, zoom: 13.5),
          ),
          brightness: brightness,
        ),
      );

      return (await tester.runAsync(() async {
        final ui.Image image =
            await (key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        final List<int> bytes = (await image.toByteData())!.buffer
            .asUint8List();
        image.dispose();

        return bytes;
      }))!;
    }

    testWidgets('one place always looks the same, another one differs', (
      WidgetTester tester,
    ) async {
      final List<int> once = await pixels(tester, _centre);
      final List<int> other = await pixels(tester, _far);
      final List<int> again = await pixels(tester, _centre);

      expect(again, once);
      expect(other, isNot(once));
      expect(once.toSet().length, greaterThan(3), reason: 'more than a colour');
    });

    testWidgets('follows the brightness of the app, or the one named', (
      WidgetTester tester,
    ) async {
      Color ground() =>
          (tester
                      .widgetList<CustomPaint>(find.byType(CustomPaint))
                      .map((CustomPaint paint) => paint.painter)
                      .firstWhere((CustomPainter? p) => p is PretendedGround)!
                  as PretendedGround)
              .colors
              .ground;

      await tester.pumpWidget(
        mapApp(const MagicMap(position: _centre), brightness: Brightness.dark),
      );
      expect(ground(), MapColors.dark.ground);

      await tester.pumpWidget(
        mapApp(
          const MagicMap(position: _centre, brightness: Brightness.light),
          brightness: Brightness.dark,
        ),
      );
      expect(ground(), MapColors.light.ground);
    });
  });
}
