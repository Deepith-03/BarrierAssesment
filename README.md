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

## Phase 2B.1 damage selection

The bundled Stitch Record Issue mockup shows the category but no endpoint workflow. Portion selection is optional. GPS capture and a photo remain required. Tap twice in either direction on one KML LineString. Separate LineStrings are treated as independent even when they touch. At a tie, choose the section or segment. The second tap must snap to the same section. S and E mark the endpoints. Adjust either endpoint, undo or reset, then confirm. Back cancels edits.

Lengths follow the original vertices using the Phase 2A spherical distance model. Distances rounding to zero at centimetre precision are rejected. Portions stay in memory with the issue, separate from GPS and manual pins. Edit saved portions in Active Assessment or through the existing Control Room edit form.
