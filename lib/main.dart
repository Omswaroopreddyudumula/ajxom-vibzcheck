import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

import 'firebase_options.dart';
import 'data/demo_repository.dart';
import 'data/firebase_repository.dart';
import 'domain/repository.dart';
import 'state/app_controller.dart';
import 'screens/sign_in_screen.dart';
import 'screens/my_rooms.dart';
import 'screens/room_screen.dart';
import 'services/frontend_services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (const bool.fromEnvironment('VIBZCHECK_DEMO')) {
    runApp(VibzcheckApp(repository: DemoRepository()));
    return;
  }
  await launchFirebase();
}

Future<void> launchFirebase() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    if (!kIsWeb) {
      FlutterError.onError =
          FirebaseCrashlytics.instance.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        return true;
      };
    }
    runApp(
      VibzcheckApp(
        repository: FirebaseVibzRepository(),
        platformServices: true,
      ),
    );
  } catch (_) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off, size: 48),
                    const SizedBox(height: 18),
                    const Text(
                      'Vibzcheck could not connect to its services. Check your connection and try again.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: launchFirebase,
                      child: const Text('Retry'),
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
}

class VibzcheckApp extends StatefulWidget {
  const VibzcheckApp({
    super.key,
    required this.repository,
    this.platformServices = false,
  });
  final VibzRepository repository;
  final bool platformServices;
  @override
  State<VibzcheckApp> createState() => _VibzcheckAppState();
}

class _VibzcheckAppState extends State<VibzcheckApp> {
  late final controller = AppController(widget.repository);
  GlobalKey<NavigatorState> navigation = GlobalKey<NavigatorState>();
  final messenger = GlobalKey<ScaffoldMessengerState>();
  FrontendServices? services;
  String? sessionId;
  String? pendingRoom;
  @override
  void initState() {
    super.initState();
    if (widget.platformServices) {
      services = FrontendServices(
        controller,
        openRoom: openRoom,
        showAlert: (message, room) {
          messenger.currentState?.showSnackBar(
            SnackBar(
              content: Text(message),
              action: room == null
                  ? null
                  : SnackBarAction(
                      label: 'Open room',
                      onPressed: () => openRoom(room),
                    ),
            ),
          );
        },
      );
      unawaited(services!.start());
    }
  }

  void openRoom(String id) {
    if (!mounted) return;
    if (controller.profile == null) {
      pendingRoom = id;
      return;
    }
    navigation.currentState?.push(
      MaterialPageRoute(builder: (_) => RoomScreen(roomId: id)),
    );
  }

  @override
  void dispose() {
    services?.dispose();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppScope(
    controller: controller,
    child: AnimatedBuilder(
      animation: controller,
      builder: (c, _) {
        if (sessionId != controller.profile?.id) {
          sessionId = controller.profile?.id;
          navigation = GlobalKey<NavigatorState>();
        }
        if (controller.profile != null && pendingRoom != null) {
          final id = pendingRoom!;
          pendingRoom = null;
          WidgetsBinding.instance.addPostFrameCallback((_) => openRoom(id));
        }
        final seed = controller.seasonalTheme
            ? const Color(0xff087f74)
            : const Color(0xff6945c5);
        ThemeData theme(Brightness brightness) => ThemeData(
          useMaterial3: true,
          brightness: brightness,
          colorScheme: ColorScheme.fromSeed(
            seedColor: seed,
            brightness: brightness,
          ),
          scaffoldBackgroundColor: brightness == Brightness.light
              ? const Color(0xfff7f6fa)
              : null,
          appBarTheme: const AppBarTheme(centerTitle: false),
          inputDecorationTheme: InputDecorationTheme(
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
          ),
          cardTheme: const CardThemeData(elevation: 0, margin: EdgeInsets.zero),
        );
        return MaterialApp(
          title: 'Vibzcheck',
          debugShowCheckedModeBanner: false,
          navigatorKey: navigation,
          scaffoldMessengerKey: messenger,
          theme: theme(Brightness.light),
          darkTheme: theme(Brightness.dark),
          themeMode: controller.profile?.darkMode == true
              ? ThemeMode.dark
              : ThemeMode.light,
          builder: (c, child) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.repository.isDemo)
                Material(
                  color: const Color(0xffffe9ad),
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 12,
                      ),
                      child: Text(
                        'DEMO MODE · Fictional data · Not connected to Firebase',
                        style: Theme.of(c).textTheme.labelMedium
                            ?.copyWith(color: Colors.black),
                      ),
                    ),
                  ),
                ),
              Expanded(child: child ?? const SizedBox()),
            ],
          ),
          home: !controller.ready
              ? const Scaffold(body: Center(child: CircularProgressIndicator()))
              : controller.profile == null
              ? const SignInScreen()
              : const MyRoomsScreen(),
        );
      },
    ),
  );
}
