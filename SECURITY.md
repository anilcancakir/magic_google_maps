# Security Policy

## Supported Versions

Only the latest published version receives fixes.

## Reporting a Vulnerability

Report it through GitHub's private vulnerability reporting:
**[Open a private vulnerability report](https://github.com/anilcancakir/magic_google_maps/security/advisories/new)**

The report stays confidential until a fix is ready. Include the affected version, the platform, and the steps to reproduce.

## Scope

This policy covers the `magic_google_maps` package: the `MagicMap` widget, its drivers and the `maps:install` and `maps:doctor` commands. A way to make a command print a Google Maps key, write one into a file git tracks or into the install record, or say that git leaves a key file out when it does not, is a vulnerability here. A Google Maps key ships inside every app that uses it and can be read there, so protect it with the application restrictions of the Google Cloud console. Issues in `google_maps_flutter`, the Google Maps SDKs and the Flutter SDK belong to their maintainers.
