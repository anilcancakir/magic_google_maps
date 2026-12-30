# magic_google_maps example

A map in the upper part and a sheet with the same places over the lower one. A tap on a mark or on a row selects the place and moves the map there, a tap beside the marks selects nothing, "All" fits every place into the part of the map the sheet leaves free, and the button at the top switches between light and dark. The row of the selected place shows it on a small still map.

```bash
cd example
flutter create --platforms=android,ios .
flutter run -d flutter-tester
```

`flutter create` adds the platform folders once; it leaves `lib/` and `pubspec.yaml` as they are. On `flutter-tester` the map is the pretended one and needs no key. For Google's map on a phone, give the native files a key as the [installation page](../doc/getting-started/installation.md) says, then `flutter run`.
