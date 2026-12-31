import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../theme/app_theme.dart';
import '../widgets/brand_title.dart';
import '../widgets/primary_button.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _resetEmail = TextEditingController();
  String? _error;
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _resetEmail.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    final email = _email.text.trim();
    if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(email)) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }
    if (_password.text.isEmpty) {
      setState(() => _error = 'Enter your password.');
      return;
    }
    await _runAuth(() async {
      final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: _password.text,
      );
      if (credential.user == null) {
        throw StateError('Firebase did not return a valid account.');
      }
    });
  }

  Future<void> _register() async {
    final email = _email.text.trim();
    if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(email)) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }
    if (_password.text.length < 6) {
      setState(() => _error = 'Password must be at least 6 characters.');
      return;
    }
    await _runAuth(() async {
      final credential =
          await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: _password.text,
      );
      if (credential.user == null) {
        throw StateError('Firebase did not return a valid account.');
      }
    });
  }

  Future<void> _googleSignIn() async {
    await _runAuth(() async {
      UserCredential credential;
      if (kIsWeb) {
        credential = await FirebaseAuth.instance.signInWithPopup(
          GoogleAuthProvider(),
        );
      } else {
        final googleUser = await GoogleSignIn.instance.authenticate();
        final googleAuth = googleUser.authentication;
        final idToken = googleAuth.idToken;
        if (idToken == null || idToken.isEmpty) {
          throw StateError(
              'Google sign-in did not return an ID token. Please try again.');
        }
        credential = await FirebaseAuth.instance.signInWithCredential(
          GoogleAuthProvider.credential(idToken: idToken),
        );
      }
      if (credential.user == null) {
        throw StateError('Firebase did not return a valid account.');
      }
    });
  }

  Future<void> _continueAsGuest() async {
    await _runAuth(() async {
      final user = (await FirebaseAuth.instance.signInAnonymously()).user;
      if (user == null || user.uid.trim().isEmpty || !user.isAnonymous) {
        throw StateError('Firebase did not return a valid guest account.');
      }
      if (kDebugMode) {
        debugPrint('Anonymous Firebase sign-in succeeded (UID present).');
      }
    });
  }

  Future<void> _showResetPasswordDialog() async {
    final prefilled = RegExp(r'^\S+@\S+\.\S+$').hasMatch(_email.text.trim())
        ? _email.text.trim()
        : '';
    if (_resetEmail.text != prefilled) {
      _resetEmail.text = prefilled;
    }
    final sent = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        var sending = false;
        String? error;
        return StatefulBuilder(
          builder: (dialogContext, setState) => AlertDialog(
            title: const Text('Reset password'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Enter your account email and we will send you a link to reset your password.',
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _resetEmail,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    hintText: 'you@example.com',
                  ),
                  onChanged: (_) => setState(() => error = null),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: const TextStyle(
                        color: AppColors.redDark, fontSize: 12),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: sending ? null : () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: sending ? null : () async {
                  final email = _resetEmail.text.trim();
                  if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(email)) {
                    setState(() => error = 'Enter a valid email address.');
                    return;
                  }
                  setState(() {
                    sending = true;
                    error = null;
                  });
                  try {
                    await FirebaseAuth.instance.sendPasswordResetEmail(
                        email: email);
                    if (!dialogContext.mounted) return;
                    Navigator.pop(dialogContext, true);
                  } on FirebaseAuthException catch (e) {
                    if (dialogContext.mounted) {
                      setState(() => error = _friendlyAuthError(e));
                    }
                  } catch (e) {
                    debugPrint('Password reset failed: $e');
                    if (dialogContext.mounted) {
                      setState(() => error = _friendlyAuthError(e));
                    }
                  } finally {
                    if (dialogContext.mounted) {
                      setState(() => sending = false);
                    }
                  }
                },
                child: Text(sending ? 'Sending…' : 'Send reset link'),
              ),
            ],
          ),
        );
      },
    );

    if (sent == true && mounted) {
      final email = _resetEmail.text.trim();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Password reset link sent to $email.')),
      );
    }
  }

  String _friendlyAuthError(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'invalid-email':
          return 'Enter a valid email address.';
        case 'invalid-credential':
        case 'user-not-found':
        case 'wrong-password':
          return 'Incorrect email or password. Please try again.';
        case 'email-already-in-use':
          return 'An account already exists for this email. Try signing in instead.';
        case 'weak-password':
          return 'Choose a stronger password with at least 6 characters.';
        case 'too-many-requests':
          return 'Too many attempts. Please wait a moment and try again.';
        case 'network-request-failed':
          return 'Check your internet connection and try again.';
        case 'operation-not-allowed':
          return 'Email/password sign-in is not enabled for this project. Please contact support.';
        case 'account-exists-with-different-credential':
          return 'An account already exists with a different sign-in method. Try that method instead.';
        case 'popup-closed-by-user':
        case 'cancelled-popup-request':
          return 'Google sign-in was cancelled.';
        case 'popup-blocked':
          return 'Allow popups for this site to sign in with Google.';
        case 'provider-unavailable':
          return 'Google sign-in is temporarily unavailable. Please try again.';
        case 'requires-recent-login':
          return 'For your security, please sign in again and continue.';
        case 'user-disabled':
          return 'This account has been disabled. Please contact support.';
        case 'expired-action-code':
          return 'This reset link has expired. Please request a new one.';
        case 'invalid-action-code':
          return 'This reset link is invalid. Please request a new one.';
        case 'missing-email':
          return 'Enter your email address.';
        case 'internal-error':
          return 'Something went wrong on our end. Please try again.';
        default:
          final message = error.message;
          if (message != null && message.trim().isNotEmpty) return message;
          return 'Authentication failed. Please try again.';
      }
    }
    if (error is GoogleSignInException) {
      return 'Google sign-in failed or was cancelled.';
    }
    if (error is StateError) return error.message;
    if (error is ArgumentError) return error.message;
    return 'Something went wrong. Please try again.';
  }

  Future<void> _runAuth(Future<void> Function() action) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      debugPrint('Authentication error: $e');
      if (mounted) setState(() => _error = _friendlyAuthError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: AppColors.red,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: const Icon(Icons.movie, color: Colors.white, size: 36),
                ),
                const SizedBox(height: 22),
                const BrandTitle(fontSize: 38),
                const SizedBox(height: 8),
                const Text(
                  'Sign in to book your seats.',
                  style: TextStyle(color: AppColors.muted, fontSize: 13),
                ),
                const SizedBox(height: 26),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    hintText: 'you@example.com',
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _password,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password'),
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _loading ? null : _showResetPasswordDialog,
                    child: const Text('Forgot password?'),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style:
                        const TextStyle(color: AppColors.redDark, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 18),
                PrimaryButton(
                    label: _loading ? 'Please wait…' : 'Sign in',
                    onPressed: _loading ? null : _signIn),
                const SizedBox(height: 8),
                SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: TextButton(
                      onPressed: _loading ? null : _register,
                      child: const Text('Create account'),
                    )),
                SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: _loading ? null : _googleSignIn,
                      icon: const Icon(Icons.account_circle_outlined),
                      label: const Text('Continue with Google'),
                    )),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton(
                    onPressed: _loading ? null : _continueAsGuest,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.ink,
                      side: const BorderSide(color: AppColors.line),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Continue as guest'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
