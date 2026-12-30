import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_google_maps/magic_google_maps.dart';
import 'package:magic_google_maps/src/marks/mark_figure.dart';
import 'package:magic_google_maps/src/marks/mark_look.dart';
import 'package:magic_google_maps/src/marks/mark_pictures.dart';

void main() {
  /// The look of a mark with a picture, as a page would draw it.
  Future<MarkLook Function(Object? key, {String id, bool selected, Size size})>
  looks(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    final BuildContext context = tester.element(find.byType(SizedBox));

    return (
      Object? key, {
      String id = 'a',
      bool selected = false,
      Size size = const Size(40, 40),
    }) => MarkLook(
      MarkFigure.of(
        context,
        MapMark(
          id: id,
          position: const MapPosition(41, 29),
          label: id,
          selected: selected,
          size: size,
          cacheKey: key,
          builder: (_, _) => const SizedBox(),
        ),
      ),
      brightness: Brightness.light,
      ratio: 2,
    );
  }

  testWidgets('marks share a look by their key, or have one of their own', (
    WidgetTester tester,
  ) async {
    final look = await looks(tester);

    expect(look('x', id: 'a'), look('x', id: 'b'));
    expect(look(null, id: 'a'), isNot(look(null, id: 'b')));
    // An id is not mistaken for a key of the same text.
    expect(look(null, id: 'x'), isNot(look('x')));
    expect(look('x'), isNot(look('x', selected: true)));
    expect(look('x'), isNot(look('x', size: const Size(41, 40))));
  });

  testWidgets('keeps what is worn and the youngest of the rest', (
    WidgetTester tester,
  ) async {
    final look = await looks(tester);
    final MarkPictures<int> pictures = MarkPictures<int>(capacity: 2);
    for (int index = 0; index < 5; index++) {
      pictures.store(look(index), index, isLast: true);
    }

    // The oldest is worn; of the other four the two oldest go.
    pictures.trim(<MarkLook>{look(0)});

    expect(pictures[look(0)], 0);
    expect(pictures[look(1)], isNull);
    expect(pictures[look(2)], isNull);
    expect(pictures[look(3)], 3);
    expect(pictures[look(4)], 4);
    expect(pictures.isFinished(look(1)), isFalse);

    // What was worn last goes last.
    pictures
      ..store(look(5), 5, isLast: true)
      ..trim(const <MarkLook>{});
    expect(pictures[look(0)], isNotNull, reason: 'worn after 3 and 4');
    expect(pictures[look(5)], 5);
    expect(pictures[look(3)], isNull);
  });

  testWidgets('a picture that waits for its photo is not finished', (
    WidgetTester tester,
  ) async {
    final look = await looks(tester);
    final MarkPictures<int> pictures = MarkPictures<int>()
      ..store(look('x'), 1, isLast: false);
    expect(pictures[look('x')], 1);
    expect(pictures.isFinished(look('x')), isFalse);

    pictures.store(look('x'), 2, isLast: true);
    expect(pictures[look('x')], 2);
    expect(pictures.isFinished(look('x')), isTrue);
  });
}
