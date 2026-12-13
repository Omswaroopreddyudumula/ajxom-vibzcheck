import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(
    const VibzCheckApp()l
  );
 
}
class VibzCheckApp extends StatelessWidget {
  const VibzCheckApp({
    super.key,
  });
  @override
  Widget build(
    BuildContext context,
  ) {
    return MaterialApp(
      title: 'Science Quiz',
      theme: ThemeData(
        colorSchemeSeed: const Color.fromARGB(255, 160, 101, 13),
        useMaterial3: true,
      ),
      home:const SignInScreen(),
    );
  }

}

