import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../domain/models.dart';
import '../state/app_controller.dart';
import '../ui/common.dart';
import '../ui/download_manager.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with AsyncActions<ProfileScreen> {
  final form = GlobalKey<FormState>(), name = TextEditingController();
  final selected = <String>{};
  bool initialized = false, notifications = false, dark = false;
  double? upload;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final p = AppScope.of(context).profile;
    if (!initialized && p != null) {
      initialized = true;
      name.text = p.name;
      selected.addAll(p.moods);
      notifications = p.notifications;
      dark = p.darkMode;
    }
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> photo() async {
    final repo = AppScope.of(context).repository;
    await act(() async {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() => upload = 0);
      try {
        await repo.uploadAvatar(bytes, file.mimeType ?? 'image/jpeg', (v) {
          if (mounted) setState(() => upload = v);
        });
      } finally {
        if (mounted) setState(() => upload = null);
      }
    });
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    final app = AppScope.of(context);
    final profile = app.profile!;
    final ok = await act(() async {
      if (notifications && !profile.notifications && !app.repository.isDemo) {
        final permission = await FirebaseMessaging.instance.requestPermission();
        if (permission.authorizationStatus != AuthorizationStatus.authorized &&
            permission.authorizationStatus != AuthorizationStatus.provisional) {
          throw const ServiceFailure(
            'Notifications are disabled in device settings. Your preference was not changed.',
          );
        }
      }
      await app.repository.updateProfile(
        profile.copyWith(
          name: name.text.trim(),
          moods: selected.toList(),
          notifications: notifications,
          darkMode: dark,
        ),
      );
      await app.repository.event('profile_saved');
    });
    if (ok && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile saved.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).profile;
    return SessionPage(
      child: Scaffold(
        appBar: AppBar(title: const Text('Profile & settings')),
        body: PageBody(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundImage: p?.photoUrl != null
                      ? NetworkImage(p!.photoUrl!)
                      : null,
                  child: p?.photoUrl == null
                      ? const Icon(Icons.person_outline, size: 34)
                      : null,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    p?.name ?? 'Listener',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: busy ? null : photo,
                  icon: const Icon(Icons.upload),
                  label: const Text('Upload photo'),
                ),
              ],
            ),
            if (upload != null) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(value: upload),
              Text('Uploading ${(upload! * 100).round()}%'),
            ],
            const SizedBox(height: 24),
            Form(
              key: form,
              child: TextFormField(
                key: const Key('profile-name'),
                controller: name,
                enabled: !busy,
                maxLength: 60,
                decoration: const InputDecoration(labelText: 'Display name'),
                validator: (v) => validateName(v ?? ''),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Preferred moods',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            MoodPicker(
              selected: selected,
              changed: (tag) {
                if (!busy) {
                  setState(
                    () => selected.contains(tag)
                        ? selected.remove(tag)
                        : selected.add(tag),
                  );
                }
              },
            ),
            const SizedBox(height: 24),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Room notifications'),
              subtitle: const Text(
                'Updates about invitations, tracks and room activity',
              ),
              value: notifications,
              onChanged: busy ? null : (v) => setState(() => notifications = v),
            ),
            const Divider(),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Dark mode'),
              value: dark,
              onChanged: busy ? null : (v) => setState(() => dark = v),
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.download_outlined),
              title: const Text('Saved previews'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const DownloadManager()),
              ),
            ),
            FailureNotice(failure),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: busy ? null : save,
              child: Text(busy ? 'Saving…' : 'Save profile'),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: busy
                  ? null
                  : () async {
                      if (await confirm(
                        context,
                        'Sign out?',
                        'Your saved rooms and messages remain with your account.',
                      )) {
                        if (context.mounted) {
                          await act(AppScope.of(context).repository.signOut);
                        }
                      }
                    },
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}
