# Barrier Assessment

A native Flutter Android frontend for forest barricade inspections. The application starts at a local demo sign-in. Choose Field Officer or Control Room, enter a valid email and any nonempty demo password. The demo does not store the password.

## Run

```sh
flutter pub get
flutter run
```

North Boundary Sector has a resumable assessment. East Ridge Perimeter starts blank, and West Valley Corridor has a submitted assessment. Tap a stretch card to select its map preview, or use its action button to open it. Drag the assigned stretches sheet to reveal more cards.

Android stores field records and drafts in a versioned SQLite database in app-private support storage. Initial records are seeded once. Camera and gallery photos are copied into the photos directory and linked from the issue. Sample issues retain their bundled illustrations. Signing out keeps local data. Clearing app data or uninstalling removes it. Authentication is still a demo and there is no server backup.

## Offline maps

Select an assigned stretch and use the download icon in Search stretches. Import a licensed raster MBTiles file or enter a direct HTTPS URL for one complete package. The app downloads no tile grids. Use indexed TMS tiles with PNG, JPEG or WebP and metadata including format and attribution. Choose coverage and zoom levels for your route. The app uses the installed package first even online. Uncovered areas remain blank, with vector lines and GPS still available. Removing the package restores online tiles without changing field records.

## Verify

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug
```

The Android build writes `build/app/outputs/flutter-apk/app-debug.apk`. The original Stitch exports are in `stitch_barrier_assessment_mobile_app/`.

## Phase 2B.1 damage selection

The bundled Stitch Record Issue mockup shows the category but no endpoint workflow. Portion selection is optional. GPS capture and a photo remain required. Tap twice in either direction on one KML LineString. Separate LineStrings are treated as independent even when they touch. At a tie, choose the section or segment. The second tap must snap to the same section. S and E mark the endpoints. Long-press and drag either endpoint, undo or reset, then confirm. Back cancels edits.

Lengths follow the original vertices using the Phase 2A spherical distance model. Distances rounding to zero at centimetre precision are rejected. Portions are saved in SQLite with the issue, separate from GPS and manual pins. Edit saved portions in Active Assessment or through the existing Control Room edit form.
