import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vibzcheck/main.dart';
import 'package:vibzcheck/data/demo_repository.dart';

Future<void> launch(WidgetTester tester, DemoRepository repo) async {
  await tester.pumpWidget(VibzcheckApp(repository: repo));
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  final target = find.text(text).last;
  if (find.text(text).evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      find.text(text),
      150,
      scrollable: find.byType(Scrollable).last,
    );
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sign in validates and recovers from a rejected credential', (
    t,
  ) async {
    final repo = DemoRepository();
    addTearDown(repo.dispose);
    await launch(t, repo);
    await tapText(t, 'Sign in');
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('auth-email')), 'om@example.com');
    await t.enterText(find.byKey(const Key('auth-password')), 'wrong');
    await tapText(t, 'Sign in');
    expect(find.text('The email or password is incorrect.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('auth-password')), 'correct-pass');
    await tapText(t, 'Sign in');
    expect(find.text('Welcome, Om'), findsOneWidget);
  });
  testWidgets('create room validates and opens the saved room', (t) async {
    final repo = DemoRepository(signedIn: true);
    addTearDown(repo.dispose);
    await launch(t, repo);
    await tapText(t, 'Create room');
    await t.enterText(find.byKey(const Key('room-form-input')), ' ');
    await tapText(t, 'Create room');
    expect(find.text('Enter a name.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('room-form-input')), 'Sunday Mix');
    await tapText(t, 'Create room');
    expect(find.text('Sunday Mix'), findsOneWidget);
    expect(repo.rooms.any((r) => r.name == 'Sunday Mix'), true);
  });
  testWidgets('invalid invitation keeps dialog open and allows retry', (
    t,
  ) async {
    final repo = DemoRepository(signedIn: true);
    addTearDown(repo.dispose);
    await launch(t, repo);
    await tapText(t, 'Join with code');
    await t.enterText(find.byKey(const Key('room-form-input')), 'BAD123');
    await tapText(t, 'Join room');
    expect(find.text('This invitation is invalid or expired.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('room-form-input')), 'STUDY26');
    await tapText(t, 'Join room');
    expect(find.text('The queue'), findsOneWidget);
  });
  testWidgets('votes refresh without duplication and may be revoked', (
    t,
  ) async {
    final repo = DemoRepository(signedIn: true);
    addTearDown(repo.dispose);
    await launch(t, repo);
    await tapText(t, 'Study Session');
    final vote = find.text('1 vote').first;
    await t.ensureVisible(vote);
    await t.tap(vote);
    await t.pumpAndSettle();
    expect(find.text('2 votes'), findsOneWidget);
    await t.tap(find.text('2 votes'));
    await t.pumpAndSettle();
    expect(
      repo.tracks['study']!.every((x) => !x.voterIds.contains('demo-om')),
      true,
    );
  });
  testWidgets('chat preserves failed draft and retries exactly once', (
    t,
  ) async {
    final repo = DemoRepository(signedIn: true);
    addTearDown(repo.dispose);
    await launch(t, repo);
    await tapText(t, 'Study Session');
    await tapText(t, 'Room chat');
    await t.enterText(find.byKey(const Key('message-input')), 'Hello room');
    repo.failNext = 'Offline. Please retry.';
    await t.tap(find.byTooltip('Send message'));
    await t.pumpAndSettle();
    expect(
      t
          .widget<TextField>(find.byKey(const Key('message-input')))
          .controller!
          .text,
      'Hello room',
    );
    expect(find.text('Offline. Please retry.'), findsOneWidget);
    await t.tap(find.byTooltip('Send message'));
    await t.pumpAndSettle();
    expect(
      repo.messages['study']!.where((m) => m.text == 'Hello room').length,
      1,
    );
    expect(
      t
          .widget<TextField>(find.byKey(const Key('message-input')))
          .controller!
          .text,
      '',
    );
  });
  testWidgets('profile saves name moods and dark mode across navigation', (
    t,
  ) async {
    final repo = DemoRepository(signedIn: true);
    addTearDown(repo.dispose);
    await launch(t, repo);
    await t.tap(find.byTooltip('Profile & settings'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('profile-name')), 'Om Reddy');
    await t.ensureVisible(find.text('Dark mode'));
    await t.tap(find.text('Dark mode'));
    await tapText(t, 'Save profile');
    expect(repo.current!.name, 'Om Reddy');
    expect(repo.current!.darkMode, true);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Welcome, Om Reddy'), findsOneWidget);
  });
  testWidgets('search adds a track and disables the duplicate action', (
    t,
  ) async {
    final repo = DemoRepository(signedIn: true);
    addTearDown(repo.dispose);
    await launch(t, repo);
    await tapText(t, 'Study Session');
    await tapText(t, 'Add tracks');
    await t.enterText(find.byKey(const Key('track-search')), 'Quiet');
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();
    expect(find.text('Quiet Orbit'), findsOneWidget);
    await tapText(t, 'Add');
    expect(find.text('Added'), findsOneWidget);
    expect(
      repo.tracks['study']!.where((e) => e.title == 'Quiet Orbit').length,
      1,
    );
  });
  testWidgets('room queue fits narrow and enlarged text layouts', (t) async {
    t.view.physicalSize = const Size(400, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final repo = DemoRepository(signedIn: true);
    addTearDown(repo.dispose);
    await launch(t, repo);
    await tapText(t, 'Study Session');
    expect(t.takeException(), isNull);
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
  testWidgets(
    'multiple room mood filters require every selected tag and recover from empty results',
    (t) async {
      final repo = DemoRepository(signedIn: true);
      addTearDown(repo.dispose);
      await launch(t, repo);
      await tapText(t, 'Chill');
      await tapText(t, 'Focus');
      expect(find.text('Study Session'), findsOneWidget);
      await tapText(t, 'Energy');
      expect(find.text('Study Session'), findsNothing);
      await tapText(t, 'All');
      expect(find.text('Study Session'), findsOneWidget);
    },
  );
}
