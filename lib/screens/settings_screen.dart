import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../data/booking_store.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  final String userName;
  const SettingsScreen({super.key, required this.userName});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool notifications = true;
  bool reminders = false;
  bool _signingOut = false;
  String? _signOutError;
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: const Text('Settings',
              style: TextStyle(fontWeight: FontWeight.w700))),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                border: Border.all(color: AppColors.line),
                borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              _row('Signed in as', widget.userName),
              _row('Cinema', 'Crimson Cinemas, Saddar'),
              _row('Language', 'English')
            ])),
        const SizedBox(height: 16),
        SwitchListTile(
            title: const Text('Booking notifications'),
            value: notifications,
            activeThumbColor: AppColors.red,
            onChanged: (v) => setState(() => notifications = v)),
        SwitchListTile(
            title: const Text('Show time reminders'),
            value: reminders,
            activeThumbColor: AppColors.red,
            onChanged: (v) => setState(() => reminders = v)),
        const SizedBox(height: 18),
        if (_signOutError != null)
          Text(_signOutError!,
              style: const TextStyle(color: AppColors.redDark)),
        OutlinedButton(
            onPressed: _signingOut ? null : _confirmSignOut,
            child: Text(_signingOut ? 'Signing out…' : 'Sign out'))
      ]));

  Future<void> _confirmSignOut() async {
    final shouldSignOut = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign out'),
        content: const Text('you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Yes'),
          ),
        ],
      ),
    );

    if (!mounted || shouldSignOut != true) return;
    setState(() {
      _signingOut = true;
      _signOutError = null;
    });
    try {
      await FirebaseAuth.instance.signOut();
      if (!kIsWeb) {
        try {
          await GoogleSignIn.instance.signOut();
        } catch (_) {}
      }
      bookingStore.disconnect();
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (mounted) setState(() => _signOutError = 'Could not sign out. Please try again.');
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  Widget _row(String a, String b) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(a, style: const TextStyle(color: AppColors.muted)),
        Flexible(
            child: Text(b,
                textAlign: TextAlign.right,
                style: const TextStyle(fontWeight: FontWeight.w600)))
      ]));
}
