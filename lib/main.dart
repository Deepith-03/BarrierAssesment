import 'features/control/control.dart';

import 'package:path_provider/path_provider.dart';

import 'package:flutter/services.dart';

import 'shared/ui.dart';
import 'shared/location.dart';
import 'features/account/account.dart';
import 'features/stretches/home.dart';
import 'features/issues/issues.dart';
import 'features/assessment/assessment.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(systemBars);
  final dir = await getApplicationSupportDirectory();
  final store = LocalStore(dir.path);
  runApp(
    ProviderScope(
      overrides: [repository.overrideWith((ref) => MockRepository(store))],
      child: const BarrierApp(),
    ),
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  GoRoute route(
    String path,
    Widget Function(GoRouterState) build, {
    List<RouteBase> routes = const [],
  }) => GoRoute(
    path: path,
    routes: routes,
    pageBuilder: (c, state) => CustomTransitionPage(
      key: state.pageKey,
      child: build(state),
      transitionDuration: motion(c, path == '/issues' ? 380 : 200),
      reverseTransitionDuration: motion(c, 180),
      transitionsBuilder: (c, animation, secondary, child) {
        if (MediaQuery.disableAnimationsOf(c)) return child;
        final route = ModalRoute.of(c);
        if (Theme.of(c).platform == TargetPlatform.android &&
            route is PageRoute) {
          return const PredictiveBackPageTransitionsBuilder().buildTransitions(
            route,
            c,
            animation,
            secondary,
            child,
          );
        }
        final eased = animation.drive(CurveTween(curve: Curves.easeOutCubic));
        return SlideTransition(
          position: eased.drive(
            Tween(begin: const Offset(.055, 0), end: Offset.zero),
          ),
          child: FadeTransition(opacity: eased, child: child),
        );
      },
    ),
  );
  final router = GoRouter(
    redirect: (c, state) {
      final role = ref.read(repository).role;
      if (role.isEmpty && state.uri.path != '/') return '/';
      if (role == 'Control Room' &&
          !(state.uri.path == '/control' ||
              state.uri.path.startsWith('/control/'))) {
        return '/control';
      }
      if (role == 'Field Officer' &&
          (state.uri.path == '/' || state.uri.path.startsWith('/control'))) {
        return '/home';
      }
      final code = state.pathParameters['code'];
      if (role == 'Field Officer' && code != null) {
        final stretch = ref
            .read(repository)
            .assignedStretches
            .where((s) => s.code == code)
            .firstOrNull;
        if (stretch == null) return '/home';
        final stage = state.pathParameters['stage'];
        if (stretch.submitted.isEmpty &&
            ['barricade', 'review'].contains(stage)) {
          if (stretch.issuesError != null) return '/home/stretch/$code/active';
          if (stage == 'review' && stretch.barricadeError() != null) {
            return '/home/stretch/$code/barricade';
          }
        }
      }
      return null;
    },
    routes: [
      route('/', (_) => const Login()),
      route(
        '/control',
        (_) => const ControlHome(0),
        routes: [
          route('new', (_) => const ImportStretch()),
          route(
            'stretch/:code',
            (s) => ControlDetails(s.pathParameters['code']!, false),
          ),
          route(
            'submissions',
            (_) => const ControlHome(1),
            routes: [
              route(
                ':code',
                (s) => ControlDetails(s.pathParameters['code']!, true),
              ),
            ],
          ),
          route(
            'users',
            (_) => const ControlHome(2),
            routes: [
              route('new', (_) => const UserForm()),
              route('edit/:id', (s) => UserForm(id: s.pathParameters['id']!)),
            ],
          ),
          route('profile', (_) => const ControlHome(3)),
        ],
      ),
      route('/issues', (_) => const MyIssues()),
      route('/profile', (_) => const Account()),
      route(
        '/home',
        (_) => const Home(),
        routes: [
          route(
            'stretch/:code/:stage',
            (state) => Consumer(
              builder: (c, ref, _) {
                final repo = ref.watch(repository),
                    s = repo.stretches.firstWhere(
                      (s) => s.code == state.pathParameters['code'],
                    );
                if (s.submitted.isNotEmpty) return Submitted(s);
                return switch (state.pathParameters['stage']) {
                  'active' => Active(s),
                  'record' => RecordIssue(s),
                  'barricade' => Barricade(s),
                  'review' => Review(s),
                  _ => Active(s),
                };
              },
            ),
          ),
          route(
            'stretch/:code/issue/:id',
            (state) => Consumer(
              builder: (c, ref, _) {
                final s = ref
                    .watch(repository)
                    .stretches
                    .firstWhere((s) => s.code == state.pathParameters['code']);
                return IssueDetails(
                  s,
                  s.issues[int.parse(state.pathParameters['id']!)],
                );
              },
            ),
          ),
        ],
      ),
    ],
  );
  final repo = ref.read(repository);
  final location = ref.read(assessmentLocation);
  void syncTracking() {
    final segments = router.routerDelegate.currentConfiguration.isEmpty
        ? const <String>[]
        : router.state.uri.pathSegments;
    final eligible =
        repo.role == 'Field Officer' &&
        segments.length == 4 &&
        segments[0] == 'home' &&
        segments[1] == 'stretch' &&
        ['active', 'record', 'barricade', 'review'].contains(segments[3]) &&
        repo.assignedStretches.any(
          (s) => s.code == segments[2] && s.progress > 0 && s.submitted.isEmpty,
        );
    location.select(eligible ? segments[2] : null);
  }

  repo.addListener(syncTracking);
  router.routerDelegate.addListener(syncTracking);
  ref.onDispose(() {
    repo.removeListener(syncTracking);
    router.routerDelegate.removeListener(syncTracking);
    router.dispose();
  });
  return router;
});

class BarrierApp extends ConsumerWidget {
  const BarrierApp({super.key});
  @override
  Widget build(BuildContext c, WidgetRef ref) => MaterialApp.router(
    title: 'Barrier Assessment',
    debugShowCheckedModeBanner: false,
    theme: theme(),
    routerConfig: ref.watch(routerProvider),
  );
}
