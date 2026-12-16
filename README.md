# Barrier Assessment

A native Flutter Android frontend for forest barricade inspections. The application starts at a local demo sign-in. Choose Field Officer or Control Room, enter a valid email and any nonempty demo password. The demo does not store the password.

## Run

```sh
flutter pub get
flutter run
```

North Boundary Sector has a resumable assessment. East Ridge Perimeter starts blank, and West Valley Corridor has a submitted assessment. Tap a stretch card to select its map preview, or use its action button to open it. Drag the assigned stretches sheet to reveal more cards.

Assessment data is held in memory until the app restarts. Capture and gallery controls select bundled field illustrations, and location capture uses sample coordinates from the Stitch designs. The fonts and vector artwork are bundled for offline use.

## Verify

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug
```

The Android build writes `build/app/outputs/flutter-apk/app-debug.apk`. The original Stitch exports are in `stitch_barrier_assessment_mobile_app/`.
