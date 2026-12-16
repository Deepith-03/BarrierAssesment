import 'package:flutter_svg/flutter_svg.dart';

import '../../shared/ui.dart';

class Login extends ConsumerStatefulWidget {
  const Login({super.key});
  @override
  ConsumerState<Login> createState() => _Login();
}

class _Login extends ConsumerState<Login> {
  final form = GlobalKey<FormState>();
  String email = 'arjun.nair@forestdept.gov.in', role = 'Field Officer';
  bool hidden = true;
  @override
  Widget build(BuildContext c) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            SvgPicture.asset('assets/art/login.svg', height: 144),
            const SizedBox(height: 16),
            const Center(
              child: CircleAvatar(
                radius: 27,
                backgroundColor: blue,
                child: Icon(Icons.forest, color: Colors.white, size: 32),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Barrier Assessment',
              textAlign: TextAlign.center,
              style: heading.copyWith(fontSize: 24),
            ),
            const Text(
              'Forest Barricade Monitoring & Field Inspection',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            TextFormField(
              key: ValueKey(role),
              initialValue: email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Work email',
                prefixIcon: Icon(Icons.mail_outline),
              ),
              onChanged: (v) => email = v.trim(),
              validator: (v) =>
                  RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                      .hasMatch(v?.trim() ?? '')
                  ? null
                  : 'Enter a valid work email',
            ),
            const SizedBox(height: 16),
            TextFormField(
              obscureText: hidden,
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: hidden ? 'Show password' : 'Hide password',
                  icon: Icon(hidden ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => hidden = !hidden),
                ),
              ),
              validator: (v) =>
                  v == null || v.isEmpty ? 'Enter a demo password' : null,
            ),
            const SizedBox(height: 16),
            title('Demo role'),
            chips(
              ['Field Officer', 'Control Room'],
              role,
              (v) => setState(() {
                role = v;
                final demo = ref
                    .read(repository)
                    .staff
                    .where(
                      (u) =>
                          u.role ==
                              (v == 'Control Room'
                                  ? controlStaff
                                  : fieldStaff) &&
                          u.status == 'Active',
                    )
                    .firstOrNull;
                if (demo != null) email = demo.email;
              }),
            ),
            const Text('Use any password for this offline demo.'),
            const SizedBox(height: 20),
            action('Sign in', () {
              if (form.currentState!.validate()) {
                ref.read(repository).login(email, role);
                c.go(role == 'Control Room' ? '/control' : '/home');
              }
            }, Icons.login),
            const SizedBox(height: 24),
            const Center(child: Text('Forestry Perimeter Operations')),
          ],
        ),
      ),
    ),
  );
}

class Account extends ConsumerWidget {
  const Account({super.key});
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final repo = ref.watch(repository);
    return Screen(
      'Profile',
      content([
        Panel([
          const Center(
            child: CircleAvatar(radius: 38, child: Icon(Icons.person)),
          ),
          Center(child: title(repo.currentStaff?.name ?? repo.email)),
          Center(child: Text(repo.email)),
          const Center(child: Chip(label: Text('Field Officer'))),
        ]),
        Panel([
          title('Assignment details'),
          info('Employee ID', repo.currentStaff?.id ?? '?'),
          info('Work email', repo.email),
          info('Assigned role', 'Field Officer'),
          info('Assigned stretches', '${repo.assignedStretches.length}'),
        ]),
        OutlinedButton.icon(
          onPressed: () {
            repo.logout();
            c.go('/');
          },
          icon: const Icon(Icons.logout),
          label: const Text('Sign out'),
        ),
      ]),
      tab: 2,
    );
  }
}
