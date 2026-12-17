import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../data/repository.dart';
import 'interactive_map.dart';

export 'package:material_ui/material_ui.dart';
export 'package:flutter_riverpod/flutter_riverpod.dart';
export 'package:go_router/go_router.dart';

export '../data/repository.dart';
export 'interactive_map.dart';

const blue = Color(0xff0055ff),
    navy = Color(0xff101d40),
    ground = Color(0xfff5f7fb),
    line = Color(0xffe2e8f0);
const heading = TextStyle(
  fontFamily: 'Jakarta',
  fontWeight: FontWeight.w700,
  color: navy,
  fontSize: 17,
  height: 22 / 17,
  letterSpacing: -.1,
);
const mono = TextStyle(
  fontFamily: 'Mono',
  fontSize: 12,
  color: Color(0xff505f76),
);
(Color, IconData) categoryStyle(String category) => switch (category) {
  'Gap' => (const Color(0xffc66a13), Icons.fence),
  'Damage' => (const Color(0xff8545c7), Icons.warning_amber_rounded),
  'Breach' => (const Color(0xffdc2626), Icons.gpp_maybe_outlined),
  _ => (const Color(0xff59697e), Icons.more_horiz),
};

class CategoryIcon extends StatelessWidget {
  final String category;
  final Color? color;
  final double size;
  const CategoryIcon(this.category, {super.key, this.color, this.size = 20});
  @override
  Widget build(BuildContext context) {
    final style = categoryStyle(category);
    return Icon(style.$2, color: color ?? style.$1, size: size);
  }
}

String issueCount(int n) => '$n ${n == 1 ? 'issue' : 'issues'}';
Widget countedTitle(String label, int count) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Flexible(child: title(label)),
    const SizedBox(width: 6),
    CircleAvatar(
      radius: 13,
      backgroundColor: const Color(0xffdfedff),
      child: Text(
        '$count',
        style: const TextStyle(
          color: blue,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
  ],
);
Widget metrics(Stretch s) => Wrap(
  spacing: 10,
  children: [
    for (final entry in [
      (Icons.straighten, s.km),
      (Icons.report_outlined, issueCount(s.issues.length)),
    ])
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(entry.$1, size: 14, color: Colors.blueGrey),
          const SizedBox(width: 4),
          Flexible(child: Text(entry.$2, style: mono)),
        ],
      ),
  ],
);
Duration motion(BuildContext c, [int ms = 200]) =>
    Duration(milliseconds: MediaQuery.disableAnimationsOf(c) ? 0 : ms);
const systemBars = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  systemNavigationBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  systemNavigationBarIconBrightness: Brightness.dark,
);
ThemeData theme() => ThemeData(
  useMaterial3: true,
  fontFamily: 'Instrument',
  colorScheme: ColorScheme.fromSeed(seedColor: blue).copyWith(
    primary: blue,
    secondary: navy,
    onSurfaceVariant: const Color(0xff505f76),
    outlineVariant: line,
    primaryContainer: const Color(0xffdcebff),
    surface: Colors.white,
    onSurface: navy,
  ),
  scaffoldBackgroundColor: ground,
  chipTheme: ChipThemeData(
    shape: const StadiumBorder(),
    selectedColor: blue,
    backgroundColor: Colors.white,
    side: const BorderSide(color: line),
    checkmarkColor: blue,
  ),
  navigationBarTheme: const NavigationBarThemeData(
    backgroundColor: Colors.white,
    indicatorColor: Color(0xffdcebff),
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: Colors.white,
    foregroundColor: navy,
    centerTitle: false,
    surfaceTintColor: Colors.transparent,
    systemOverlayStyle: systemBars,
    titleTextStyle: TextStyle(
      fontFamily: 'Jakarta',
      fontSize: 20,
      fontWeight: FontWeight.w700,
      color: navy,
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: line),
    ),
  ),
  bottomSheetTheme: const BottomSheetThemeData(
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
  ),
);

class Panel extends StatelessWidget {
  final List<Widget> children;
  const Panel(this.children, {super.key});
  @override
  Widget build(BuildContext c) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        elevation: 1,
        shadowColor: const Color(0x220f2844),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: children,
          ),
        ),
      ),
    );
  }
}

Widget title(String label) => Text(label, style: heading);
Widget info(String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 5),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: Text(label)),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    ],
  ),
);
Widget action(
  String label,
  VoidCallback? onTap, [
  IconData icon = Icons.arrow_forward,
]) => SizedBox(
  width: double.infinity,
  child: FilledButton.icon(
    onPressed: onTap,
    icon: Icon(icon),
    label: Text(label, textAlign: TextAlign.center),
  ),
);
Widget chips(
  List<String> options,
  String selected,
  ValueChanged<String> choose,
) => Wrap(
  spacing: 6,
  runSpacing: 4,
  children: [
    for (final v in options)
      ChoiceChip(
        showCheckmark: false,
        avatar: categories.contains(v)
            ? CategoryIcon(
                v,
                color: selected == v ? Colors.white : null,
                size: 17,
              )
            : null,
        chipAnimationStyle: ChipAnimationStyle(
          selectAnimation: const AnimationStyle(
            duration: Duration(milliseconds: 280),
            curve: Curves.easeInOutCubic,
          ),
          avatarDrawerAnimation: const AnimationStyle(
            duration: Duration(milliseconds: 280),
            curve: Curves.easeInOutCubic,
          ),
        ),
        label: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeInOutCubic,
          style: TextStyle(color: selected == v ? Colors.white : navy),
          child: Text(v),
        ),
        selected: selected == v,
        onSelected: (_) {
          if (v != selected) choose(v);
        },
      ),
  ],
);
Widget terrain({BoxFit fit = BoxFit.cover, bool overview = false}) =>
    SvgPicture.asset(
      overview ? 'assets/art/terrain.svg' : 'assets/art/map.svg',
      fit: fit,
      semanticsLabel: 'Illustrative forest route',
    );
Widget routePreview(
  Stretch stretch,
  bool layers, {
  bool details = false,
  Issue? only,
}) {
  if (stretch.geometry.isNotEmpty) {
    return ImportedRoutePreview(stretch, layers, details, only);
  }
  // Sample locations on the cubic route in the 393 by 440 terrain artwork.
  const anchors = [
    Offset(113, 304),
    Offset(201, 244),
    Offset(280, 190),
    Offset(156, 277),
  ];
  Offset position(Issue issue) {
    final i = coordinates.indexOf(issue.position);
    return anchors[(i < 0 ? stretch.issues.indexOf(issue) : i) %
        anchors.length];
  }

  return LayoutBuilder(
    builder: (context, box) {
      // Fit the route itself in short viewports while terrain fills the frame.
      final scale = box.maxWidth / 393;
      final height = box.maxHeight;
      final focus = only == null ? const Offset(196.5, 231) : position(only);
      final sx = only == null ? scale : scale * 1.8;
      final sy = (height / 300).clamp(.1, sx);
      final offset = Offset(
        box.maxWidth / 2 - focus.dx * sx,
        height * .58 - focus.dy * sy,
      );
      Offset point(Issue i) {
        final p = position(i);
        return Offset(p.dx * sx, p.dy * sy) + offset;
      }

      return Stack(
        fit: StackFit.expand,
        children: [
          terrain(overview: true),
          Positioned(
            left: offset.dx,
            top: offset.dy,
            width: 393 * sx,
            height: 440 * sy,
            child: terrain(fit: BoxFit.fill),
          ),
          if (layers)
            for (final issue in only == null ? stretch.issues : [only])
              Positioned(
                left: point(issue).dx - 22,
                top: point(issue).dy - 44,
                child: IssuePin(issue, stretch, details: details),
              ),
        ],
      );
    },
  );
}

Widget photo(int n, {double? height, double? width}) => ClipRRect(
  borderRadius: BorderRadius.circular(12),
  child: SvgPicture.asset(
    'assets/art/field$n.svg',
    height: height,
    width: width,
    fit: BoxFit.cover,
    semanticsLabel: 'Illustrative field image',
  ),
);

Widget listEntrance(BuildContext context, int index, Widget child) {
  final animation = ModalRoute.of(context)?.animation;
  if (animation == null || MediaQuery.disableAnimationsOf(context)) {
    return child;
  }
  // Share the route clock so scrolling and filtering cannot restart the entrance.
  final start = index.clamp(0, 3) * .08;
  return FadeTransition(
    opacity: animation.drive(
      CurveTween(curve: Interval(start, 1, curve: Curves.easeOut)),
    ),
    child: child,
  );
}

Widget filteredResults(BuildContext c, Object selection, Widget child) =>
    AnimatedSwitcher(
      duration: motion(c, 330),
      switchInCurve: Curves.easeInOutCubic,
      switchOutCurve: Curves.easeInOutCubic,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topLeft,
        children: [
          if (previous.isNotEmpty)
            IgnorePointer(
              child: ExcludeSemantics(
                child: HeroMode(enabled: false, child: previous.last),
              ),
            ),
          ?current,
        ],
      ),
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: a.drive(
            Tween(begin: const Offset(0, .016), end: Offset.zero),
          ),
          child: child,
        ),
      ),
      child: KeyedSubtree(key: ValueKey(selection), child: child),
    );

class Tabs extends StatelessWidget {
  final int index;
  const Tabs(this.index, {super.key});
  @override
  Widget build(BuildContext c) => NavigationBar(
    selectedIndex: index,
    animationDuration: motion(c),
    onDestinationSelected: (i) => c.go(['/home', '/issues', '/profile'][i]),
    destinations: const [
      NavigationDestination(icon: Icon(Icons.map_outlined), label: 'Stretches'),
      NavigationDestination(
        icon: Icon(Icons.warning_amber),
        label: 'My Issues',
      ),
      NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
    ],
  );
}

class DraftGuard extends StatelessWidget {
  final bool dirty;
  final String draft;
  final Widget child;
  const DraftGuard({
    required this.dirty,
    required this.draft,
    required this.child,
    super.key,
  });

  @override
  Widget build(BuildContext c) => PopScope<Object?>(
    canPop: !dirty,
    onPopInvokedWithResult: (popped, _) async {
      if (popped || !dirty || ModalRoute.of(c)?.isCurrent != true) return;
      final discard = await showDialog<bool>(
        context: c,
        builder: (dialog) => AlertDialog(
          title: Text('Discard $draft?'),
          content: const Text('Your unsaved changes will be lost.'),
          actions: [
            TextButton(
              onPressed: () => dialog.pop(false),
              child: const Text('Keep editing'),
            ),
            FilledButton(
              onPressed: () => dialog.pop(true),
              child: const Text('Discard'),
            ),
          ],
        ),
      );
      if (discard == true && c.mounted && ModalRoute.of(c)?.isCurrent == true) {
        Navigator.of(c).pop();
      }
    },
    child: child,
  );
}

Widget statusChip(String status) {
  final (fill, ink, icon) = switch (status) {
    'Approved' || 'Submitted' => (
      const Color(0xffdcfce7),
      const Color(0xff005320),
      Icons.check_circle_outline,
    ),
    'Rejected' => (
      const Color(0xfffee2e2),
      const Color(0xff93000b),
      Icons.cancel_outlined,
    ),
    'In progress' => (
      const Color(0xfffef3c7),
      const Color(0xff653e00),
      Icons.timelapse,
    ),
    _ => (ground, navy, Icons.radio_button_unchecked),
  };
  return Chip(
    key: ValueKey(status),
    avatar: Icon(icon, color: ink, size: 16),
    label: Text(
      status,
      style: TextStyle(color: ink, fontWeight: FontWeight.w600),
    ),
    backgroundColor: fill,
  );
}

class Screen extends StatelessWidget {
  final String name;
  final Stretch? stretch;
  final Widget body;
  final Widget? footer;
  final int? tab, count;
  const Screen(
    this.name,
    this.body, {
    this.stretch,
    this.footer,
    this.tab,
    this.count,
    super.key,
  });
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      toolbarHeight: stretch == null ? 56 : 80,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (count != null)
            countedTitle(name, count!)
          else
            Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
          if (stretch != null) ...[
            Text(
              stretch!.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14),
            ),
            Text('${stretch!.code}  •  ${stretch!.km}', style: mono),
          ],
        ],
      ),
    ),
    body: SafeArea(top: false, child: body),
    bottomNavigationBar: footer != null
        ? SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
              child: footer,
            ),
          )
        : tab == null
        ? null
        : Tabs(tab!),
  );
}

Widget content(List<Widget> children) => SingleChildScrollView(
  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
  padding: const EdgeInsets.all(16),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  ),
);
Widget progressSteps(int step) => Panel([
  Row(
    children: [
      for (final (i, v) in ['Issues', 'Barricade', 'Submit'].indexed)
        Expanded(
          child: Column(
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: i <= step ? blue : line,
                child: Text(
                  i < step ? '✓' : '${i + 1}',
                  style: TextStyle(
                    color: i <= step ? Colors.white : navy,
                    fontSize: 13,
                  ),
                ),
              ),
              Text(v),
            ],
          ),
        ),
    ],
  ),
  Builder(
    builder: (c) => TweenAnimationBuilder<double>(
      duration: motion(c),
      tween: Tween(begin: 0, end: (step + 1) / 3),
      builder: (_, v, _) => LinearProgressIndicator(value: v),
    ),
  ),
]);
Widget issueTile(BuildContext c, Stretch s, Issue i) => ListTile(
  contentPadding: EdgeInsets.zero,
  leading: CategoryIcon(i.category),
  title: Text(i.title),
  subtitle: Text('${i.displayBarrier} • ${i.position}'),
  trailing: const Icon(Icons.chevron_right),
  onTap: () => c.push('/home/stretch/${s.code}/issue/${s.issues.indexOf(i)}'),
);
