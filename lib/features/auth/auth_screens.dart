import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/repo.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

class _AuthShell extends StatelessWidget {
  const _AuthShell({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(20)),
                    child: const Icon(Icons.inventory_2_rounded, color: Colors.white, size: 40),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('StockWise', textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                const Text('Manage Stock. Grow Business.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
                const SizedBox(height: 28),
                Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                ...children,
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

String? _req(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;
String? _validEmail(String? v) => (v == null || !v.contains('@') || !v.contains('.')) ? 'Enter a valid email' : null;

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false;
  bool _hide = true;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email.text.trim(), password: _pass.text).timeout(const Duration(seconds: 20));
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthShell(title: 'Sign in', children: [
      Form(
        key: _form,
        child: Column(children: [
          TextFormField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: dec('Email', icon: Icons.email_outlined), validator: _validEmail),
          const SizedBox(height: 12),
          TextFormField(
            controller: _pass,
            obscureText: _hide,
            decoration: dec('Password', icon: Icons.lock_outline).copyWith(
              suffixIcon: IconButton(icon: Icon(_hide ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => _hide = !_hide)),
            ),
            validator: _req,
          ),
        ]),
      ),
      const SizedBox(height: 16),
      FilledButton(onPressed: _busy ? null : _submit, child: Padding(padding: const EdgeInsets.all(12), child: Text(_busy ? 'Signing in…' : 'Sign in'))),
      TextButton(onPressed: () => context.push('/forgot'), child: const Text('Forgot password?')),
      TextButton(onPressed: () => context.push('/register'), child: const Text('Create a new account')),
    ]);
  }
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _biz = TextEditingController();
  final _code = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _join = false;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _biz, _code, _email, _pass]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await Repo.register(
        name: _name.text.trim(),
        email: _email.text.trim(),
        password: _pass.text,
        businessName: _biz.text.trim(),
        joinCode: _join ? _code.text : null,
      );
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthShell(title: 'Create account', children: [
      Form(
        key: _form,
        child: Column(children: [
          TextFormField(controller: _name, decoration: dec('Your name', icon: Icons.person_outline), validator: _req),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Join an existing business as staff'),
            value: _join,
            onChanged: (v) => setState(() => _join = v),
          ),
          if (_join)
            TextFormField(controller: _code, decoration: dec('Business code', icon: Icons.vpn_key_outlined, hint: 'Ask your admin'), validator: _req)
          else
            TextFormField(controller: _biz, decoration: dec('Business name', icon: Icons.store_outlined), validator: _req),
          const SizedBox(height: 12),
          TextFormField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: dec('Email', icon: Icons.email_outlined), validator: _validEmail),
          const SizedBox(height: 12),
          TextFormField(
            controller: _pass,
            obscureText: true,
            decoration: dec('Password (min 6 characters)', icon: Icons.lock_outline),
            validator: (v) => (v == null || v.length < 6) ? 'At least 6 characters' : null,
          ),
        ]),
      ),
      const SizedBox(height: 16),
      FilledButton(onPressed: _busy ? null : _submit, child: Padding(padding: const EdgeInsets.all(12), child: Text(_busy ? 'Creating…' : 'Create account'))),
      TextButton(onPressed: () => context.pop(), child: const Text('Back to sign in')),
    ]);
  }
}

class ForgotScreen extends StatefulWidget {
  const ForgotScreen({super.key});
  @override
  State<ForgotScreen> createState() => _ForgotScreenState();
}

class _ForgotScreenState extends State<ForgotScreen> {
  final _email = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_validEmail(_email.text) != null) {
      toast(context, 'Enter a valid email address.');
      return;
    }
    setState(() => _busy = true);
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: _email.text.trim());
      if (mounted) toast(context, 'Password reset email sent. Check your inbox.');
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthShell(title: 'Reset password', children: [
      TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: dec('Email', icon: Icons.email_outlined)),
      const SizedBox(height: 16),
      FilledButton(onPressed: _busy ? null : _send, child: const Padding(padding: EdgeInsets.all(12), child: Text('Send reset link'))),
      TextButton(onPressed: () => context.pop(), child: const Text('Back to sign in')),
    ]);
  }
}

/// Shown when the user is signed in but has no (readable) profile in Firestore.
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});
  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: FirebaseAuth.instance.currentUser?.displayName ?? '');
  final _biz = TextEditingController();
  final _code = TextEditingController();
  bool _join = false;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _biz, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _create() async {
    if (!_form.currentState!.validate()) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() => _busy = true);
    try {
      await Repo.createProfile(user, name: _name.text.trim(), businessName: _biz.text.trim(), joinCode: _join ? _code.text : null)
          .timeout(const Duration(seconds: 20));
      ref.invalidate(profileProvider);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final err = ref.watch(profileProvider).error;
    return _AuthShell(title: 'Finish setting up', children: [
      if (err != null)
        Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.orange.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
          child: Text('Could not load your profile: ${errText(err)}\nMake sure Firestore is created and the security rules are published in Firebase.'),
        )
      else
        const Padding(padding: EdgeInsets.only(bottom: 14), child: Text('Your account has no business profile yet. Create one to continue.')),
      Form(
        key: _form,
        child: Column(children: [
          TextFormField(controller: _name, decoration: dec('Your name', icon: Icons.person_outline), validator: _req),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Join an existing business as staff'),
            value: _join,
            onChanged: (v) => setState(() => _join = v),
          ),
          if (_join)
            TextFormField(controller: _code, decoration: dec('Business code', icon: Icons.vpn_key_outlined), validator: _req)
          else
            TextFormField(controller: _biz, decoration: dec('Business name', icon: Icons.store_outlined), validator: _req),
        ]),
      ),
      const SizedBox(height: 16),
      FilledButton(onPressed: _busy ? null : _create, child: Padding(padding: const EdgeInsets.all(12), child: Text(_busy ? 'Creating…' : 'Continue'))),
      TextButton(onPressed: () => ref.invalidate(profileProvider), child: const Text('Retry')),
      TextButton(onPressed: () => FirebaseAuth.instance.signOut(), child: const Text('Sign out')),
    ]);
  }
}
