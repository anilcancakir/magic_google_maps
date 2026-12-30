import 'package:flutter/widgets.dart';
import 'package:magic_google_maps/magic_google_maps.dart';

void main() => runApp(const ExampleApp());

/// A place of the example.
class Place {
  const Place(this.id, this.name, this.letter, this.position);

  final String id;
  final String name;
  final String letter;
  final MapPosition position;
}

const List<Place> places = <Place>[
  Place('harbour', 'Harbour', 'H', MapPosition(41.0214, 28.9756)),
  Place('tower', 'Tower', 'T', MapPosition(41.0257, 28.9741)),
  Place('market', 'Market', 'M', MapPosition(41.0106, 28.9681)),
  Place('garden', 'Garden', 'G', MapPosition(41.0131, 28.9805)),
  Place('station', 'Station', 'S', MapPosition(41.0149, 28.9771)),
];

/// The colours of the example in one brightness.
class Palette {
  const Palette._(this.paper, this.ink, this.quiet, this.accent, this.onAccent);

  final Color paper;
  final Color ink;
  final Color quiet;
  final Color accent;
  final Color onAccent;

  static const Palette light = Palette._(
    Color(0xFFFFFFFF),
    Color(0xFF111827),
    Color(0xFF6B7280),
    Color(0xFF4F46E5),
    Color(0xFFFFFFFF),
  );

  static const Palette dark = Palette._(
    Color(0xFF1C1C1E),
    Color(0xFFF9FAFB),
    Color(0xFF9CA3AF),
    Color(0xFFA5B4FC),
    Color(0xFF111827),
  );

  static Palette of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'magic_google_maps example',
    color: Palette.light.accent,
    debugShowCheckedModeBanner: false,
    pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) =>
        PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (BuildContext context, _, _) => builder(context),
        ),
    home: const PlacesPage(),
  );
}

/// The map with a sheet over its lower part.
class PlacesPage extends StatefulWidget {
  const PlacesPage({super.key});

  @override
  State<PlacesPage> createState() => _PlacesPageState();
}

class _PlacesPageState extends State<PlacesPage> {
  static const double _sheet = 380;

  final MagicMapController _controller = MagicMapController();
  Brightness _brightness = Brightness.light;
  String? _selected;
  MapView? _view;

  @override
  void initState() {
    super.initState();
    // The map is not there yet: the controller keeps the move for it.
    _showAll(animated: false);
  }

  void _showAll({bool animated = true}) => _controller.fit(<MapPosition>[
    for (final Place place in places) place.position,
  ], animated: animated);

  void _select(String id) {
    setState(() => _selected = id);
    _controller.moveTo(
      places.firstWhere((Place place) => place.id == id).position,
      zoom: 15,
    );
  }

  static String _where(MapView? view) => view == null
      ? ''
      : ' around ${view.position.latitude.toStringAsFixed(4)}, '
            '${view.position.longitude.toStringAsFixed(4)}';

  MapMark _mark(Place place) => MapMark(
    id: place.id,
    position: place.position,
    label: place.name,
    selected: place.id == _selected,
    size: const Size(44, 44),
    cacheKey: place.letter,
    builder: (BuildContext context, bool selected) => Badge(
      letter: place.letter,
      selected: selected,
      palette: Palette.of(_brightness),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final Palette palette = Palette.of(_brightness);
    final double top = MediaQuery.paddingOf(context).top;

    return DefaultTextStyle(
      style: TextStyle(color: palette.ink, fontSize: 16, height: 1.3),
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: MagicMap(
              position: places.first.position,
              controller: _controller,
              brightness: _brightness,
              marks: places.map(_mark).toList(),
              padding: EdgeInsets.only(top: top + 56, bottom: _sheet),
              onMarkTap: _select,
              onMapTap: (_) => setState(() => _selected = null),
              onMoved: (MapView view) => setState(() => _view = view),
            ),
          ),
          Positioned(
            top: top + 12,
            left: 16,
            right: 16,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Pill(label: 'All', palette: palette, onTap: _showAll),
                Pill(
                  label: _brightness == Brightness.light ? 'Dark' : 'Light',
                  palette: palette,
                  onTap: () => setState(
                    () => _brightness = _brightness == Brightness.light
                        ? Brightness.dark
                        : Brightness.light,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: _sheet,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: palette.paper,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: <Widget>[
                  Text(
                    'Places${_where(_view)}',
                    style: TextStyle(color: palette.quiet, fontSize: 14),
                  ),
                  for (final Place place in places)
                    PlaceRow(
                      place: place,
                      selected: place.id == _selected,
                      brightness: _brightness,
                      onTap: () => _select(place.id),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The picture of a mark: a letter in a circle, filled while it is selected.
class Badge extends StatelessWidget {
  const Badge({
    required this.letter,
    required this.selected,
    required this.palette,
    super.key,
  });

  final String letter;
  final bool selected;
  final Palette palette;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.all(selected ? 0 : 4),
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? palette.accent : palette.paper,
        border: Border.all(color: palette.accent, width: 2),
      ),
      child: Center(
        child: Text(
          letter,
          style: TextStyle(
            color: selected ? palette.onAccent : palette.accent,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ),
  );
}

/// A button on the map.
class Pill extends StatelessWidget {
  const Pill({
    required this.label,
    required this.palette,
    required this.onTap,
    super.key,
  });

  final String label;
  final Palette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: palette.paper,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Text(
          label,
          style: TextStyle(color: palette.ink, fontWeight: FontWeight.w600),
        ),
      ),
    ),
  );
}

/// One place in the list, with a still map while it is the selected one.
class PlaceRow extends StatelessWidget {
  const PlaceRow({
    required this.place,
    required this.selected,
    required this.brightness,
    required this.onTap,
    super.key,
  });

  final Place place;
  final bool selected;
  final Brightness brightness;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette palette = Palette.of(brightness);

    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                place.name,
                style: TextStyle(
                  color: selected ? palette.accent : palette.ink,
                  fontSize: 17,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
              if (selected) ...<Widget>[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    height: 110,
                    // The row above says the same, so a screen reader skips it.
                    child: MagicMap(
                      key: ValueKey<String>(place.id),
                      position: place.position,
                      zoom: 15,
                      interactive: false,
                      brightness: brightness,
                      excludeFromSemantics: true,
                      marks: <MapMark>[
                        MapMark(
                          id: 'here',
                          position: place.position,
                          label: place.name,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
