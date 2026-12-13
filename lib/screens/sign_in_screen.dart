import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../state/app_controller.dart';
import '../ui/common.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen>
    with AsyncActions<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final email = TextEditingController(),
      password = TextEditingController(),
      name = TextEditingController();
  bool registering = false, obscure = true;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    name.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!_form.currentState!.validate()) return;
    final repo = AppScope.of(context).repository;
    await act(() async {
      if (registering) {
        await repo.register(name.text.trim(), email.text.trim(), password.text);
      } else {
        await repo.signIn(email.text.trim(), password.text);
      }
      await repo.event(registering ? 'sign_up' : 'login', {
        'method': 'password',
      });
    });
  }

  Future<void> reset() async {
    final value = await showDialog<String>(
      context: context,
      builder: (c) => _ResetDialog(initial: email.text),
    );
    if (value == null || !mounted) return;
    final repo = AppScope.of(context).repository;
    final ok = await act(() => repo.resetPassword(value));
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'If an account exists for that email, a reset link has been sent.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Vibzcheck')),
    body: PageBody(
      width: 500,
      children: [
        const SizedBox(height: 28),
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.graphic_eq, size: 42),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Your group.\nYour next track.',
          style: Theme.of(context).textTheme.headlineLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Text(
          registering
              ? 'Create your listener account.'
              : 'Sign in to join a shared room.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 30),
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (registering) ...[
                TextFormField(
                  key: const Key('auth-name'),
                  controller: name,
                  enabled: !busy,
                  decoration: const InputDecoration(labelText: 'Display name'),
                  validator: (v) => validateName(v ?? ''),
                ),
                const SizedBox(height: 16),
              ],
              TextFormField(
                key: const Key('auth-email'),
                controller: email,
                enabled: !busy,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.mail_outline),
                ),
                validator: (v) => validateEmail(v ?? ''),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('auth-password'),
                controller: password,
                enabled: !busy,
                obscureText: obscure,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) => submit(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip: obscure ? 'Show password' : 'Hide password',
                    onPressed: () => setState(() => obscure = !obscure),
                    icon: Icon(
                      obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                validator: (v) => (v ?? '').isEmpty
                    ? 'Enter your password.'
                    : registering && v!.length < 8
                    ? 'Use at least 8 characters.'
                    : null,
              ),
              if (!registering)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: busy ? null : reset,
                    child: const Text('Forgot password?'),
                  ),
                ),
              FailureNotice(failure),
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('auth-submit'),
                onPressed: busy ? null : submit,
                child: Text(
                  busy
                      ? 'Please wait…'
                      : registering
                      ? 'Create account'
                      : 'Sign in',
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: busy
                    ? null
                    : () => act(
                        () =>
                            AppScope.of(context).repository.signInWithGoogle(),
                      ),
                icon: const Icon(Icons.account_circle_outlined),
                label: const Text('Continue with Google'),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        registering = !registering;
                        failure = null;
                        _form.currentState?.reset();
                      }),
                child: Text(
                  registering
                      ? 'Already have an account? Sign in'
                      : 'Create an account',
                ),
              ),
              if (busy)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(child: CircularProgressIndicator()),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ResetDialog extends StatefulWidget {
  const _ResetDialog({required this.initial});
  final String initial;
  @override
  State<_ResetDialog> createState() => _ResetDialogState();
}

class _ResetDialogState extends State<_ResetDialog> {
  late final email = TextEditingController(text: widget.initial);
  final form = GlobalKey<FormState>();
  @override
  void dispose() {
    email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Reset password'),
    content: Form(
      key: form,
      child: TextFormField(
        controller: email,
        keyboardType: TextInputType.emailAddress,
        decoration: const InputDecoration(labelText: 'Email'),
        validator: (v) => validateEmail(v ?? ''),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (form.currentState!.validate()) {
            Navigator.pop(context, email.text.trim());
          }
        },
        child: const Text('Send reset link'),
      ),
    ],
  );
}
