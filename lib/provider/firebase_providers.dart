import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

Widget buildFirebaseProviders({
  required Widget child,
}) {
  return MultiProvider(
  providers: [
      Provider<FirebaseAuth>.value(value: FirebaseAuth.instance),
      Provider<FirebaseFirestore>.value(value: FirebaseFirestore.instance),
      StreamProvider<User?>(
        create: (context) {
          return context.read<FirebaseAuth>()
              .authStateChanges();
        },
        initialData: null,
      ),
    ],
    child: child,
  );
}