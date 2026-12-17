import 'package:barrier_assessment/main.dart';
import 'package:barrier_assessment/shared/ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> boot(WidgetTester t) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(const ProviderScope(child: BarrierApp()));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String label) async {
    final f = find.text(label).last;
    await t.ensureVisible(f);
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> login(WidgetTester t) async {
    await t.enterText(find.byType(TextFormField).last, 'sample');
    await tap(t, 'Sign in');
  }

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
        await t.pumpAndSettle();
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
      await t.pumpAndSettle();
      await tap(t, 'Keep editing');
      expect(find.text('Record Issue'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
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
    await t.pumpAndSettle();
    expect(find.text('No matching stretches'), findsOneWidget);
    await tap(t, 'My Issues');
    await t.enterText(find.byType(TextField), 'missing issue');
    await t.pumpAndSettle();
    expect(find.text('No matching issues'), findsOneWidget);
    await t.enterText(find.byType(TextField), '');
    await t.pumpAndSettle();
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
    await t.pumpAndSettle();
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
    await t.pumpAndSettle();
    await tap(t, 'Submissions');
    await tap(t, 'Review');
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
      await t.pumpAndSettle();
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
      await t.pumpAndSettle();
      expect(find.text('My Issues   2'), findsOneWidget);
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
      await t.pumpAndSettle();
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
      await t.pumpAndSettle();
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
      await t.pumpAndSettle();
      expect(find.text('Barricade Details'), findsOneWidget);
    },
  );
}
