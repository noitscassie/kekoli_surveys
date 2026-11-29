# kekoldi_surveys

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Integration tests

End-to-end tests for the critical flows (creating surveys, recording
sightings, and exporting CSVs) live in `integration_test/`. Run them on a
simulator or emulator:

```sh
flutter test integration_test -d <device-id>
```

**Don't run them on a real phone with survey data on it** — each test clears
the app's local storage before it starts.
