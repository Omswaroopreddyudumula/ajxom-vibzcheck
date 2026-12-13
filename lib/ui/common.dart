import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../state/app_controller.dart';

const purple = Color(0xff6945c5);
const moods = ['Chill', 'Focus', 'Energy', 'Happy', 'Calm'];
String errorText(Object error) => error is ServiceFailure
    ? error.message
    : 'Could not complete this action. Please try again.';

mixin AsyncActions<T extends StatefulWidget> on State<T> {
  bool busy = false;
  String? failure;
  Future<bool> act(Future<void> Function() work) async {
    if (busy) return false;
    setState(() {
      busy = true;
      failure = null;
    });
    try {
      await work();
      return true;
    } catch (e) {
      if (mounted) setState(() => failure = errorText(e));
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}

class FailureNotice extends StatelessWidget {
  const FailureNotice(this.message, {super.key, this.retry});
  final String? message;
  final VoidCallback? retry;
  @override
  Widget build(BuildContext context) {
    if (message == null) return const SizedBox.shrink();
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline),
            const SizedBox(width: 10),
            Expanded(child: Text(message!)),
            if (retry != null)
              TextButton(onPressed: retry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.width = 640});
  final List<Widget> children;
  final double width;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: ListView(padding: const EdgeInsets.all(24), children: children),
      ),
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.body,
    this.icon = Icons.queue_music,
    this.action,
  });
  final String title, body;
  final IconData icon;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 48, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 16),
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(body, textAlign: TextAlign.center),
        if (action != null) ...[const SizedBox(height: 20), action!],
      ],
    ),
  );
}

class TrackArtwork extends StatelessWidget {
  const TrackArtwork(this.url, {super.key, this.size = 52});
  final String? url;
  final double size;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: SizedBox(
      width: size,
      height: size,
      child: url == null
          ? ColoredBox(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: const Icon(Icons.music_note),
            )
          : Image.network(
              url!,
              fit: BoxFit.cover,
              errorBuilder: (_, e, s) => const Icon(Icons.music_note),
            ),
    ),
  );
}

Future<bool> confirm(BuildContext context, String title, String body) =>
    showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    ).then((v) => v ?? false);

class MoodPicker extends StatelessWidget {
  const MoodPicker({super.key, required this.selected, required this.changed});
  final Set<String> selected;
  final ValueChanged<String> changed;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final tag in moods)
        FilterChip(
          label: Text(tag),
          selected: selected.contains(tag),
          onSelected: (_) => changed(tag),
        ),
    ],
  );
}

class SessionPage extends StatelessWidget {
  const SessionPage({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => AppScope.of(context).profile == null
      ? const Scaffold(
          body: Center(child: Text('Your session ended. Return to sign in.')),
        )
      : child;
}
