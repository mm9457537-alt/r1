import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

const ink = Color(0xff24382e);
const cream = Color(0xfff9f5ec);
const orange = Color(0xffaa4226);

void openPage(BuildContext context, Widget page) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
}

String? requiredText(String? value, String label, int max) {
  final input = value?.trim() ?? '';
  if (input.isEmpty) return 'Enter $label.';
  if (input.length > max) return 'Use $max characters or fewer.';
  return null;
}

String errorText(Object error) {
  if (error is StateError) return error.message;
  if (error is FirebaseException) {
    return switch (error.code) {
      'invalid-credential' ||
      'user-not-found' ||
      'wrong-password' => 'That email and password didn’t match.',
      'email-already-in-use' => 'An account already uses that email.',
      'invalid-email' => 'Enter a valid email address.',
      'weak-password' => 'Use at least six characters.',
      'too-many-requests' => 'Too many attempts. Try again in a few minutes.',
      'permission-denied' => 'Your account doesn’t have access to this action.',
      'network-request-failed' || 'unavailable' || 'deadline-exceeded' =>
        'Connection unavailable. Check your internet and try again.',
      _ => 'The request could not be completed. Try again.',
    };
  }
  return 'Something went wrong. Try again.';
}

class Notice extends StatelessWidget {
  const Notice(this.icon, this.title, this.detail, {this.action, super.key});
  final IconData icon;
  final String title;
  final String detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: orange),
          const SizedBox(height: 12),
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(detail, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 12), action!],
        ],
      ),
    ),
  );
}

class Live<T> extends StatefulWidget {
  const Live(this.source, this.content, {super.key});
  final Stream<T> Function() source;
  final Widget Function(T) content;

  @override
  State<Live<T>> createState() => _LiveState<T>();
}

class _LiveState<T> extends State<Live<T>> {
  late Stream<T> stream = widget.source();

  @override
  Widget build(BuildContext context) => StreamBuilder<T>(
    stream: stream,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Notice(
          Icons.cloud_off_outlined,
          'Couldn’t load data',
          errorText(snapshot.error!),
          action: OutlinedButton(
            onPressed: () => setState(() => stream = widget.source()),
            child: const Text('Retry'),
          ),
        );
      }
      if (snapshot.connectionState == ConnectionState.waiting &&
          !snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      return widget.content(snapshot.data as T);
    },
  );
}

Future<bool> confirmDelete(BuildContext context, String name) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Delete $name?'),
        content: const Text('This will remove it from the restaurant menu.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    ) ??
    false;

void message(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key});
  @override
  Widget build(BuildContext context) => const Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.restaurant_rounded, color: orange, size: 24),
      SizedBox(width: 8),
      Text('Cairo Table', style: TextStyle(fontWeight: FontWeight.w800)),
    ],
  );
}

class SummaryBar extends StatelessWidget {
  const SummaryBar({
    required this.total,
    required this.label,
    required this.onPressed,
    super.key,
  });
  final String total;
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(total, style: Theme.of(context).textTheme.titleMedium),
          ),
          FilledButton(onPressed: onPressed, child: Text(label)),
        ],
      ),
    ),
  );
}
