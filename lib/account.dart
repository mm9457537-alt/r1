import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'models.dart';
import 'restaurant_store.dart';
import 'ui.dart';

class AccountForm extends StatefulWidget {
  const AccountForm({required this.auth, this.register = false, super.key});
  final FirebaseAuth auth;
  final bool register;

  @override
  State<AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<AccountForm> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  bool obscure = true;
  String? error;

  String? validateEmail(String? value) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value?.trim() ?? '')
      ? null
      : 'Enter a valid email address.';

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (widget.register) {
        await widget.auth.createUserWithEmailAndPassword(
          email: email.text.trim(),
          password: password.text,
        );
      } else {
        await widget.auth.signInWithEmailAndPassword(
          email: email.text.trim(),
          password: password.text,
        );
      }
    } catch (failure) {
      if (mounted) setState(() => error = errorText(failure));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> reset() async {
    if (validateEmail(email.text) != null) {
      setState(
        () => error = 'Enter your email address to reset your password.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.auth.sendPasswordResetEmail(email: email.text.trim());
      if (mounted) {
        message(
          context,
          'If this address has an account, check your inbox for a reset link.',
        );
      }
    } on FirebaseAuthException catch (failure) {
      if (mounted) setState(() => error = errorText(failure));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Wordmark()),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Form(
              key: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xfff1ddcb),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Icon(
                        Icons.ramen_dining_rounded,
                        color: orange,
                        size: 36,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    widget.register ? 'Create your account' : 'Welcome back',
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.register
                        ? 'Sign up to order from Cairo Table.'
                        : 'Sign in to browse the menu and track your orders.',
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: email,
                    enabled: !busy,
                    validator: validateEmail,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                      labelText: 'Email address',
                      prefixIcon: Icon(Icons.mail_outline),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: password,
                    enabled: !busy,
                    obscureText: obscure,
                    validator: (value) => (value?.length ?? 0) < 6
                        ? 'Use at least six characters.'
                        : null,
                    autofillHints: [
                      widget.register
                          ? AutofillHints.newPassword
                          : AutofillHints.password,
                    ],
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
                  ),
                  if (!widget.register)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: busy ? null : reset,
                        child: const Text('Forgot password?'),
                      ),
                    ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: busy ? null : submit,
                    child: Text(
                      busy
                          ? 'Please wait…'
                          : widget.register
                          ? 'Create account'
                          : 'Sign in',
                    ),
                  ),
                  if (!widget.register)
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => openPage(
                              context,
                              AccountForm(auth: widget.auth, register: true),
                            ),
                      child: const Text('Create an account'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    required this.auth,
    required this.store,
    required this.user,
    required this.profile,
    super.key,
  });
  final FirebaseAuth auth;
  final RestaurantStore store;
  final User user;
  final Data profile;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(
    text: widget.profile['name'] as String,
  );
  bool busy = false;

  Future<void> perform(
    Future<void> Function() action, {
    String? success,
  }) async {
    setState(() => busy = true);
    try {
      await action();
      if (mounted && success != null) message(context, success);
    } catch (failure) {
      if (mounted) message(context, errorText(failure));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profile')),
    body: SafeArea(
      child: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Icon(Icons.account_circle_outlined, size: 60, color: ink),
            const SizedBox(height: 14),
            Text(
              widget.user.email ?? '',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              widget.profile['role'] == 'staff'
                  ? 'Restaurant staff'
                  : 'Customer',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: name,
              enabled: !busy,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (value) => requiredText(value, 'your name', 80),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: busy
                  ? null
                  : () {
                      if (form.currentState!.validate()) {
                        perform(
                          () => widget.store.users.doc(widget.user.uid).update({
                            'name': name.text.trim(),
                          }),
                          success: 'Profile saved.',
                        );
                      }
                    },
              child: Text(busy ? 'Please wait…' : 'Save profile'),
            ),
            OutlinedButton(
              onPressed: busy ? null : () => perform(widget.auth.signOut),
              child: const Text('Sign out'),
            ),
          ],
        ),
      ),
    ),
  );
}
