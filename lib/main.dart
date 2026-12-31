import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'auth/auth_gate.dart';
import 'firebase_options.dart';
import 'screens/ticket_screen.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  const useEmulator = bool.fromEnvironment('USE_FIREBASE_EMULATOR');
  if (kDebugMode && useEmulator) {
    const emulatorHost = String.fromEnvironment(
      'FIREBASE_EMULATOR_HOST',
      defaultValue: '127.0.0.1',
    );
    const authPort = int.fromEnvironment(
      'FIREBASE_AUTH_EMULATOR_PORT',
      defaultValue: 9099,
    );
    const firestorePort = int.fromEnvironment(
      'FIRESTORE_EMULATOR_PORT',
      defaultValue: 8080,
    );
    await FirebaseAuth.instance.useAuthEmulator(
      emulatorHost,
      authPort,
      automaticHostMapping: false,
    );
    FirebaseFirestore.instance.useFirestoreEmulator(
      emulatorHost,
      firestorePort,
      automaticHostMapping: false,
    );
    debugPrint(
      'Connected to Firebase Emulators at $emulatorHost '
      '(auth:$authPort, firestore:$firestorePort)',
    );
  }
  if (!kIsWeb) {
    await GoogleSignIn.instance.initialize();
  }
  runApp(const CrimsonApp());
}

class CrimsonApp extends StatelessWidget {
  const CrimsonApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Crimson Cinemas',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const AuthGate(),
      routes: {
        '/ticket': (_) => const TicketScreen(),
      },
    );
  }
}
