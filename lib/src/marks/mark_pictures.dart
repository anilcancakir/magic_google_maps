import 'mark_look.dart';

/// The bitmaps of a map's marks, one for each look, as [T].
///
/// It keeps [capacity] looks that no mark wears any more, so that choosing a
/// place back and forth, or going back on the map, draws nothing again.
class MarkPictures<T> {
  /// An empty store.
  MarkPictures({this.capacity = 64});

  /// How many looks without a mark stay.
  final int capacity;

  final Map<MarkLook, T> _pictures = <MarkLook, T>{};
  final Set<MarkLook> _finished = <MarkLook>{};

  /// The bitmap of [look], or null while it was not drawn.
  T? operator [](MarkLook look) => _pictures[look];

  /// Whether [look] has its last bitmap. One that still waits for its images
  /// has a bitmap and is not finished.
  bool isFinished(MarkLook look) => _finished.contains(look);

  /// Keeps [picture] for [look], its last one when [isLast].
  void store(MarkLook look, T picture, {required bool isLast}) {
    _pictures[look] = picture;
    if (isLast) _finished.add(look);
  }

  /// Drops the oldest looks that are not in [worn] and exceed [capacity].
  void trim(Set<MarkLook> worn) {
    // A worn look moves to the end, so that the front is the longest unused.
    for (final MarkLook look in worn) {
      final T? picture = _pictures.remove(look);
      if (picture != null) _pictures[look] = picture;
    }

    final int spare =
        _pictures.length - worn.where(_pictures.containsKey).length;
    if (spare <= capacity) return;
    for (final MarkLook look
        in _pictures.keys
            .where((MarkLook look) => !worn.contains(look))
            .take(spare - capacity)
            .toList()) {
      _pictures.remove(look);
      _finished.remove(look);
    }
  }
}
