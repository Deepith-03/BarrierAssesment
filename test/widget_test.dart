import 'package:flutter_map/flutter_map.dart';
import 'package:barrier_assessment/features/control/forms.dart';

import 'dart:async';

import 'package:barrier_assessment/main.dart';
import 'package:barrier_assessment/shared/location.dart';
import 'package:geolocator/geolocator.dart';
import 'package:barrier_assessment/shared/ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  mapTilesEnabled = false;
  Future<void> settle(WidgetTester t) async {
    await t.pump();
    // A visible stretch marker has an intentional continuous pulse.
    await t.pump(const Duration(milliseconds: 450));
    if (find.byType(InteractiveMap).evaluate().isEmpty) await t.pumpAndSettle();
  }

  Future<void> boot(WidgetTester t, [FakeLocation? gps]) async {
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          deviceLocation.overrideWithValue(
            DeviceLocation(gps ?? FakeLocation()),
          ),
        ],
        child: const BarrierApp(),
      ),
    );
    await settle(t);
  }

  Future<void> tap(WidgetTester t, String label) async {
    final f = find.text(label).last;
    await t.ensureVisible(f);
    await t.tap(f);
    await settle(t);
  }

  Future<void> login(WidgetTester t) async {
    await t.enterText(find.byType(TextFormField).last, 'sample');
    await tap(t, 'Sign in');
  }

  testWidgets(
    'Control map pans, pinches, recenters and stops pulsing off route',
    (t) async {
      await boot(t);
      final scope = ProviderScope.containerOf(
        t.element(find.byType(BarrierApp)),
      );
      final repo = scope.read(repository);
      repo.stretches[1] = parseRoute(
        'NTR-S-009.kml',
        '<kml><Placemark><name>East Ridge Perimeter</name><LineString><coordinates>76,11 76,11.029</coordinates></LineString></Placemark></kml>',
      );
      repo.login(
        repo.staff.firstWhere((s) => s.role == controlStaff).email,
        'Control Room',
      );
      final router = scope.read(routerProvider);
      router.go('/control');
      await settle(t);
      final viewer = find.byType(FlutterMap);
      final controller = t.widget<FlutterMap>(viewer).mapController!;
      final marker = find.byKey(const ValueKey('marker-NTR-S-009'));
      expect(t.getCenter(marker).dx, closeTo(t.getCenter(viewer).dx, 10));
      await t.tap(marker);
      await settle(t);
      expect(find.text('NTR-S-009 · 3.2 km'), findsOneWidget);
      await t.tapAt(t.getTopLeft(viewer) + const Offset(180, 90));
      await settle(t);
      expect(find.text('NTR-S-009 · 3.2 km'), findsNothing);
      final sheet = t
          .widget<DraggableScrollableSheet>(
            find.byType(DraggableScrollableSheet),
          )
          .controller!;
      final height = t.getSize(viewer).height;
      sheet.jumpTo(.65);
      await settle(t);
      expect(t.getSize(viewer).height, lessThan(height));
      sheet.jumpTo(.54);
      await settle(t);
      final initial = controller.camera;
      final origin = t.getTopLeft(viewer) + const Offset(160, 160);
      await t.dragFrom(origin, const Offset(32, 28));
      await settle(t);
      expect(
        controller.camera.center.longitude,
        isNot(initial.center.longitude),
      );
      final left = await t.startGesture(origin - const Offset(30, 0));
      final right = await t.startGesture(origin + const Offset(30, 0));
      await left.moveBy(const Offset(-30, 0));
      await right.moveBy(const Offset(30, 0));
      await t.pump();
      await left.up();
      await right.up();
      expect(controller.camera.zoom, greaterThan(initial.zoom));
      expect(find.byTooltip('Zoom in').hitTestable(), findsNothing);
      await t.tap(find.byTooltip('Map controls'));
      await settle(t);
      expect(
        t.getCenter(find.byTooltip('Zoom in')).dy,
        greaterThan(t.getCenter(find.byTooltip('Map controls')).dy),
      );
      await t.tap(find.byTooltip('Recenter'));
      await settle(t);
      expect(controller.camera.zoom, closeTo(initial.zoom, .001));
      await t.tap(find.byTooltip('Zoom in'));
      await settle(t);
      expect(controller.camera.zoom, greaterThan(initial.zoom));
      await t.tap(find.byTooltip('Map controls'));
      await settle(t);
      expect(find.byTooltip('Zoom in').hitTestable(), findsNothing);
      await t.ensureVisible(find.widgetWithText(ChoiceChip, 'Submitted'));
      await t.tap(find.widgetWithText(ChoiceChip, 'Submitted'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('East Ridge Perimeter'), findsOneWidget);
      await settle(t);
      expect(find.text('East Ridge Perimeter'), findsNothing);
      router.push('/control/new');
      await t.pumpAndSettle();
      expect(t.binding.transientCallbackCount, 0);
    },
  );

  testWidgets('Other fields validate and retain their custom descriptions', (
    t,
  ) async {
    await boot(t);
    await login(t);
    await tap(t, 'Resume');
    await tap(t, 'Add issue');
    await tap(t, 'Other');
    await tap(t, 'Barricade type');
    await tap(t, 'Any other type');
    // InputDecorator exposes the label even when its field is empty.
    Finder input(String label) => find.ancestor(
      of: find.text(label).first,
      matching: find.byType(TextFormField),
    );
    await t.enterText(input('Specify issue type'), '  ');
    await tap(t, 'Save issue');
    expect(
      t.state<FormFieldState<String>>(input('Specify issue type')).hasError,
      isTrue,
    );
    expect(
      t.state<FormFieldState<String>>(input('Specify barricade type')).hasError,
      isTrue,
    );
    await t.enterText(input('Specify issue type'), 'Loose footing');
    await t.enterText(input('Specify barricade type'), 'Timber rail');
    await tap(t, 'Get location');
    await tap(t, 'Demo capture');
    final measure = find.byType(TextFormField).last;
    await t.ensureVisible(measure);
    await t.enterText(measure, 'Secure footing');
    await tap(t, 'Save issue');
    final saved = ProviderScope.containerOf(t.element(find.byType(BarrierApp)))
        .read(repository)
        .stretches
        .first
        .issues
        .last;
    expect(saved.category, 'Other');
    expect(saved.title, 'Loose footing');
    expect(saved.barrier, barriers.last);
    expect(saved.displayBarrier, 'Timber rail');
    expect(
      find.byWidgetPredicate((w) => w is CategoryIcon && w.category == 'Other'),
      findsOneWidget,
    );
  });
  for (final size in [
    const Size(320, 640),
    const Size(393, 852),
    const Size(800, 1280),
  ]) {
    testWidgets('Both role layouts at ${size.width} logical pixels', (t) async {
      await boot(t);
      t.view.physicalSize = size;
      final scope = ProviderScope.containerOf(
        t.element(find.byType(BarrierApp)),
      );
      final repo = scope.read(repository);
      final router = scope.read(routerProvider);
      Future<void> visit(String path) async {
        router.go(path);
        await settle(t);
        expect(router.routerDelegate.currentConfiguration.uri.path, path);
        expect(t.takeException(), isNull, reason: path);
      }

      await visit('/');
      repo.login('arjun.nair@forestdept.gov.in', 'Field Officer');
      final prefix = '/home/stretch/${repo.assignedStretches.first.code}';
      for (final path in [
        '/home',
        '/issues',
        '/profile',
        '$prefix/active',
        '$prefix/record',
        '$prefix/barricade',
        '$prefix/review',
        '$prefix/issue/0',
      ]) {
        await visit(path);
      }
      repo.submit(repo.assignedStretches.first);
      await visit('$prefix/submitted');
      repo.login(
        repo.staff.firstWhere((u) => u.role == controlStaff).email,
        'Control Room',
      );
      for (final path in [
        '/control',
        '/control/new',
        '/control/stretch/NTR-S-0020',
        '/control/submissions',
        '/control/submissions/NTR-S-0020',
        '/control/users',
        '/control/users/new',
        '/control/profile',
      ]) {
        await visit(path);
      }
    });
  }

  testWidgets(
    'Back from a changed issue allows keeping or discarding the draft',
    (t) async {
      await boot(t);
      await login(t);
      await tap(t, 'Resume');
      await tap(t, 'Add issue');
      await tap(t, 'Get location');
      await t.binding.handlePopRoute();
      await settle(t);
      await tap(t, 'Keep editing');
      expect(find.text('Record Issue'), findsOneWidget);
      await t.binding.handlePopRoute();
      await settle(t);
      await tap(t, 'Discard');
      expect(find.text('Recorded issues (3)'), findsOneWidget);
    },
  );

  test('Repeated submissions and review decisions notify only once each', () {
    final repo = MockRepository();
    final s = repo.stretches.first;
    var updates = 0;
    repo.addListener(() => updates++);
    repo.submit(s);
    repo.submit(s);
    repo.decide(s, 'Approved');
    repo.decide(s, 'Rejected');
    expect(updates, 2);
    expect(s.decision, 'Approved');
    repo.dispose();
  });
  testWidgets('Empty search states recover when the officer clears the query', (
    t,
  ) async {
    await boot(t);
    await login(t);
    await t.enterText(find.byType(TextField), 'missing route');
    await settle(t);
    expect(find.text('No matching stretches'), findsOneWidget);
    await tap(t, 'My Issues');
    await t.enterText(find.byType(TextField), 'missing issue');
    await settle(t);
    expect(find.text('No matching issues'), findsOneWidget);
    await t.enterText(find.byType(TextField), '');
    await settle(t);
    expect(find.text('No matching issues'), findsNothing);
    expect(find.byType(Hero), findsWidgets);
  });
  testWidgets('Login validates input and supports Control Room logout', (
    t,
  ) async {
    await boot(t);
    await tap(t, 'Sign in');
    expect(find.text('Enter a demo password'), findsOneWidget);
    await tap(t, 'Control Room');
    await login(t);
    expect(find.textContaining('Stretch Register'), findsOneWidget);
    await tap(t, 'Users');
    await tap(t, 'Add User');
    expect(find.text('Personal information'), findsOneWidget);
    await t.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Anita Rao',
    );
    await t.enterText(
      find.widgetWithText(TextFormField, 'Employee ID'),
      'FD-TEST',
    );
    await t.enterText(
      find.widgetWithText(TextFormField, 'Work email'),
      'anita@example.org',
    );
    await tap(t, 'NTR-S-009');
    await tap(t, 'Save User');
    await t.enterText(find.byType(TextField), 'Anita');
    await settle(t);
    await tap(t, 'Manage');
    expect(find.text('Anita Rao'), findsOneWidget);
    await t.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Anita Menon',
    );
    await tap(t, 'Save User');
    expect(find.text('Anita Menon'), findsOneWidget);
    await tap(t, 'Manage');
    await t.binding.handlePopRoute();
    await settle(t);
    await tap(t, 'Submissions');
    await tap(t, 'Review');
    expect(
      t.getTopLeft(find.widgetWithText(OutlinedButton, 'Reject')).dy -
          t.getBottomLeft(find.widgetWithText(FilledButton, 'Approve')).dy,
      closeTo(14, .01),
    );
    await tap(t, 'Reject');
    await tap(t, 'Cancel');
    await tap(t, 'Approve');
    await tap(t, 'confirm approve');
    expect(find.text('Approved'), findsOneWidget);
    await tap(t, 'Profile');
    await tap(t, 'Sign out');
    expect(find.text('Sign in'), findsOneWidget);
  });
  testWidgets(
    'Field officer records, reviews, submits and inspects the shared issue log',
    (t) async {
      await boot(t);
      await login(t);
      await tap(t, 'Resume');
      await tap(t, 'Add issue');
      await t.tap(find.widgetWithText(ChoiceChip, 'Damage'));
      await settle(t);
      await tap(t, 'Get location');
      await tap(t, 'Demo capture');
      final measure = find.byType(TextFormField).last;
      await t.ensureVisible(measure);
      await t.enterText(measure, 'Replace damaged insulator');
      await tap(t, 'Save issue');
      expect(find.text('Recorded issues (4)'), findsOneWidget);
      await tap(t, 'Continue to barricade details');
      await tap(t, 'Save barricade details');
      expect(find.text('Review & Submit'), findsOneWidget);
      await t.scrollUntilVisible(
        find.text(
          'I have assessed the complete stretch and all issues are saved.',
        ),
        350,
        scrollable: find.byType(Scrollable).last,
      );
      await tap(
        t,
        'I have assessed the complete stretch and all issues are saved.',
      );
      await tap(t, 'Final Submit');
      expect(find.text('Barricade & repair details'), findsOneWidget);
      await tap(t, 'My Issues');
      await t.tap(find.widgetWithText(ChoiceChip, 'Damage'));
      await settle(t);
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('2')),
        findsOneWidget,
      );
      await tap(t, 'Railway barricade');
      expect(find.text('Issue Details'), findsOneWidget);
      await tap(t, 'Profile');
      expect(find.text('FD-NTR-1042'), findsOneWidget);
      await tap(t, 'Sign out');
      await tap(t, 'Control Room');
      await login(t);
      await tap(t, 'Submissions');
      expect(find.text('North Boundary Sector'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'North Boundary');
      await settle(t);
      await tap(t, 'With gaps');
      await tap(t, 'Review');
      await tap(t, 'Reject');
      await tap(t, 'confirm reject');
      expect(find.text('Rejected'), findsOneWidget);
      await tap(t, 'Profile');
      await tap(t, 'Sign out');
      expect(find.text('Sign in'), findsOneWidget);
    },
  );
  testWidgets(
    'Search, start an intact stretch, validate barriers and add a construction year',
    (t) async {
      await boot(t);
      await login(t);
      await t.enterText(find.byType(TextField), 'East Ridge');
      await settle(t);
      expect(find.text('Resume'), findsNothing);
      await tap(t, 'Start');
      await tap(t, 'No, barrier is intact');
      await tap(t, 'Continue to barricade details');
      await tap(t, 'Save barricade details');
      expect(find.textContaining('Select a barrier and year'), findsOneWidget);
      await tap(t, 'Solar fence');
      await tap(t, 'Add year');
      await tap(t, DateTime.now().year.toString());
      await tap(t, 'Save barricade details');
      expect(find.text('Review & Submit'), findsOneWidget);
      expect(find.text('Barrier is intact'), findsOneWidget);
      await t.binding.handlePopRoute();
      await settle(t);
      expect(find.text('Barricade Details'), findsOneWidget);
    },
  );

  test('GPS authorization and capture use real platform results', () async {
    final gps = FakeLocation()..enabled = false;
    final device = DeviceLocation(gps);
    await expectLater(
      device.capture(),
      throwsA(isA<LocationServiceDisabledException>()),
    );
    expect(gps.requests, 0);
    gps.enabled = true;
    gps.permission = LocationPermission.denied;
    await expectLater(
      device.capture(),
      throwsA(
        predicate(
          (Object error) =>
              locationError(error).contains('permission is required'),
        ),
      ),
    );
    expect(gps.requests, 1);
    gps.permission = LocationPermission.deniedForever;
    await expectLater(
      device.capture(),
      throwsA(
        predicate(
          (Object error) => locationError(error).contains('app settings'),
        ),
      ),
    );
    expect(gps.requests, 1);
    gps.permission = LocationPermission.whileInUse;
    gps.captureFailure = TimeoutException('test timeout');
    await expectLater(device.capture(), throwsA(isA<TimeoutException>()));
    expect(gps.captureSettings?.timeLimit, const Duration(seconds: 20));
    expect(gps.captureSettings?.accuracy, LocationAccuracy.high);
    gps.captureFailure = null;
    final fix = await device.capture();
    expect(fix.latitude, gps.position.latitude);
    expect(fix.longitude, gps.position.longitude);
    expect(fix.accuracy, gps.position.accuracy);
    expect(fix.timestamp, gps.position.timestamp);
  });

  testWidgets('Manual placement still requires capture and survives it', (
    t,
  ) async {
    await boot(t);
    await login(t);
    await tap(t, 'Resume');
    await tap(t, 'Add issue');
    await t.tap(find.widgetWithText(ChoiceChip, 'Damage'));
    await settle(t);
    await tap(t, 'Add on map');
    await t.tapAt(
      t.getCenter(find.byType(FlutterMap).last) + const Offset(20, 0),
    );
    await settle(t);
    await t.pump();
    await tap(t, 'Confirm location');
    await tap(t, 'Demo capture');
    await t.enterText(find.byType(TextFormField).last, 'Repair');
    await tap(t, 'Save issue');
    expect(find.textContaining('Capture a GPS location'), findsOneWidget);
    await tap(t, 'Get location');
    await tap(t, 'Save issue');
    final saved = ProviderScope.containerOf(t.element(find.byType(BarrierApp)))
        .read(repository)
        .stretches
        .first
        .issues
        .last;
    expect(saved.manual, isNotNull);
    expect(saved.gps!.latitude, 11.123456);
    expect(saved.point, saved.manual);
  });
  testWidgets('Failed GPS recapture retains the last successful fix', (
    t,
  ) async {
    final gps = FakeLocation()
      ..captureFailure = TimeoutException('test timeout');
    await boot(t, gps);
    await login(t);
    await tap(t, 'Resume');
    await tap(t, 'Add issue');
    await tap(t, 'Get location');
    expect(find.textContaining('GPS timed out'), findsOneWidget);
    expect(find.text('11.123456, 76.654321'), findsNothing);
    gps.captureFailure = null;
    await tap(t, 'Retry GPS capture');
    expect(find.text('11.123456, 76.654321'), findsOneWidget);
    gps.enabled = false;
    await tap(t, 'Recapture GPS location');
    expect(find.textContaining('Turn on device location'), findsOneWidget);
    expect(find.text('11.123456, 76.654321'), findsOneWidget);
  });

  testWidgets(
    'Live GPS has one subscription and follows the assessment lifecycle',
    (t) async {
      final gps = FakeLocation();
      await boot(t, gps);
      await login(t);
      expect(gps.starts, 0);
      await tap(t, 'Resume');
      expect(gps.starts, 1);
      expect(gps.trackSettings?.distanceFilter, 8);
      expect(gps.trackSettings?.accuracy, LocationAccuracy.medium);
      gps.updates.add(gps.position);
      await settle(t);
      expect(find.text('11.123456, 76.654321'), findsOneWidget);
      expect(find.text('Accuracy 4.5 m'), findsOneWidget);
      await tap(t, 'Barricade');
      expect(gps.starts, 1);
      expect(gps.stops, 0);
      void background() {
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      }

      void foreground() {
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      }

      background();
      await t.pump();
      expect(gps.stops, 1);
      foreground();
      await settle(t);
      expect(gps.starts, 2);
      final scope = ProviderScope.containerOf(
        t.element(find.byType(BarrierApp)),
      );
      final repo = scope.read(repository);
      final router = scope.read(routerProvider);
      router.go('/home');
      await settle(t);
      expect(gps.stops, 2);
      await tap(t, 'Resume');
      expect(gps.starts, 3);
      repo.logout();
      await settle(t);
      expect(gps.stops, 3);
      repo.login('arjun.nair@forestdept.gov.in', 'Field Officer');
      router.go('/home');
      await settle(t);
      await tap(t, 'Resume');
      expect(gps.starts, 4);
      repo.submit(repo.assignedStretches.first);
      await settle(t);
      expect(gps.stops, 4);
      background();
      foreground();
      await settle(t);
      expect(gps.starts, 4);
    },
  );

  testWidgets(
    'Step navigation preserves drafts and revalidates earlier changes',
    (t) async {
      await boot(t);
      await login(t);
      await tap(t, 'Resume');
      await tap(t, 'Submit');
      expect(find.text('Review & Submit'), findsOneWidget);
      await tap(t, 'Barricade');
      expect(find.text('Barricade Details'), findsOneWidget);
      await tap(t, 'Solar fence');
      await tap(t, 'Submit');
      expect(find.textContaining('Select a barrier and year'), findsOneWidget);
      await tap(t, 'Issues');
      await tap(t, 'No, barrier is intact');
      await tap(t, 'Clear issues');
      await tap(t, 'Yes, record issues');
      await tap(t, 'Barricade');
      expect(
        find.text('Record at least one issue to continue.'),
        findsOneWidget,
      );
      await tap(t, 'No, barrier is intact');
      await tap(t, 'Barricade');
      expect(
        t
            .widget<CheckboxListTile>(
              find.widgetWithText(CheckboxListTile, 'Solar fence'),
            )
            .value,
        isTrue,
      );
      final solar = find.widgetWithText(CheckboxListTile, 'Solar fence');
      await t.ensureVisible(solar);
      await t.tap(solar);
      await settle(t);
      await tap(t, 'Submit');
      expect(find.text('Review & Submit'), findsOneWidget);
      expect(find.text('Barrier is intact'), findsOneWidget);
    },
  );
}

class FakeLocation extends GeolocatorPlatform {
  bool enabled = true;
  LocationPermission permission = LocationPermission.whileInUse;
  Object? captureFailure;
  int starts = 0, stops = 0, requests = 0;
  LocationSettings? captureSettings, trackSettings;

  late StreamController<Position> updates;

  final position = Position(
    latitude: 11.123456,
    longitude: 76.654321,
    timestamp: DateTime.utc(2026, 12, 17),
    accuracy: 4.5,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );

  @override
  Future<bool> isLocationServiceEnabled() async => enabled;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    requests++;
    return permission;
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    captureSettings = locationSettings;
    if (captureFailure case final failure?) throw failure;
    return position;
  }

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) {
    starts++;
    trackSettings = locationSettings;
    updates = StreamController<Position>(
      onCancel: () async {
        stops++;
      },
    );
    return updates.stream;
  }
}
