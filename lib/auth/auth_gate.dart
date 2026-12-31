import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../data/booking_store.dart';
import '../data/firestore_service.dart';
import '../screens/home_screen.dart';
import '../screens/login_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final StreamSubscription<User?> _subscription;
  User? _user;
  String? _profileError;

  @override
  void initState() {
    super.initState();
    _user = FirebaseAuth.instance.currentUser;
    if (_user != null) {
      bookingStore.connect(_user!.uid);
      _syncProfile(_user!);
    }
    _subscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user == null) {
        bookingStore.disconnect();
      } else {
        bookingStore.connect(user.uid);
        _syncProfile(user);
      }
      if (mounted) setState(() => _user = user);
    });
  }

  void _syncProfile(User user) {
    FirestoreService.instance.saveUserProfile(user).then((_) {
      if (!mounted) return;
      if (_profileError != null) setState(() => _profileError = null);
    }).catchError((Object error) {
      if (!mounted) return;
      setState(() => _profileError = 'Profile sync failed: $error');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Signed in, but your profile could not be updated. You can still use the app.'),
        ),
      );
    });
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = _user;
    if (user == null) return const LoginScreen();
    final name = user.displayName?.trim();
    final displayName =
        (name == null || name.isEmpty) ? (user.email?.split('@').first ?? 'Guest') : name;
    return KeyedSubtree(
      key: ValueKey('home-${user.uid}'),
      child: HomeScreen(userName: displayName, uid: user.uid),
    );
  }
}