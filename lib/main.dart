import 'features/control/control.dart';

import 'package:flutter/services.dart';

import 'shared/ui.dart';
import 'features/account/account.dart';
import 'features/stretches/home.dart';
import 'features/issues/issues.dart';
import 'features/assessment/assessment.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(systemBars);
  runApp(const ProviderScope(child: BarrierApp()));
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
      if (role == 'Field Officer' &&
          state.pathParameters.containsKey('code') &&
          !ref
              .read(repository)
              .assignedStretches
              .any((s) => s.code == state.pathParameters['code'])) {
        return '/home';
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
  ref.onDispose(router.dispose);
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
