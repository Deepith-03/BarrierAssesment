import 'package:barrier_assessment/main.dart';
import 'package:barrier_assessment/shared/ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> settle(WidgetTester t) async {
    await t.pump();
    // A visible stretch marker has an intentional continuous pulse.
    await t.pump(const Duration(milliseconds: 450));
    if (find.byType(InteractiveMap).evaluate().isEmpty) await t.pumpAndSettle();
  }

  Future<void> boot(WidgetTester t) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(const ProviderScope(child: BarrierApp()));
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
      repo.login(
        repo.staff.firstWhere((s) => s.role == controlStaff).email,
        'Control Room',
      );
      final router = scope.read(routerProvider);
      router.go('/control');
      await settle(t);
      final viewer = find.byType(InteractiveViewer);
      final transform = t
          .widget<InteractiveViewer>(viewer)
          .transformationController!;
      final east = repo.stretches.firstWhere((s) => s.code == 'NTR-S-009');
      final path = stretchPaths(east, repo.stretches).single;
      final scene = t.getRect(find.byType(StretchMarkers));
      final expected = Offset(
        scene.left + scene.width * path[1].dx,
        scene.top + scene.height * path[1].dy,
      );
      expect(
        (t.getCenter(find.byKey(ValueKey('marker-${east.code}'))) - expected)
            .distance,
        lessThan(.01),
      );
      final marker = find.byKey(const ValueKey('marker-NTR-S-009'));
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
      final initial = transform.value.clone();
      final origin = t.getTopLeft(viewer) + const Offset(160, 160);
      await t.dragFrom(origin, const Offset(32, 28));
      await settle(t);
      expect(
        transform.value.getTranslation().x,
        isNot(initial.getTranslation().x),
      );
      final left = await t.startGesture(origin - const Offset(30, 0));
      final right = await t.startGesture(origin + const Offset(30, 0));
      await left.moveBy(const Offset(-30, 0));
      await right.moveBy(const Offset(30, 0));
      await t.pump();
      await left.up();
      await right.up();
      expect(
        transform.value.getMaxScaleOnAxis(),
        greaterThan(initial.getMaxScaleOnAxis()),
      );
      expect(find.byTooltip('Zoom in').hitTestable(), findsNothing);
      await t.tap(find.byTooltip('Map controls'));
      await settle(t);
      expect(
        t.getCenter(find.byTooltip('Zoom in')).dy,
        greaterThan(t.getCenter(find.byTooltip('Map controls')).dy),
      );
      await t.tap(find.byTooltip('Recenter'));
      await settle(t);
      expect(transform.value.getMaxScaleOnAxis(), closeTo(1.25, .001));
      await t.tap(find.byTooltip('Zoom in'));
      await settle(t);
      expect(transform.value.getMaxScaleOnAxis(), greaterThan(1.25));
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
    await tap(t, 'Capture mock location');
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
      await tap(t, 'Capture mock location');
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
      await tap(t, 'Capture mock location');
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
}
