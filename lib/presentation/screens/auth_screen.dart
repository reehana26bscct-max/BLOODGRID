import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../widgets/app_widgets.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    required this.firebaseReady,
    this.firebaseError,
    required this.onGuest,
    required this.onAuthenticated,
    super.key,
  });
  final bool firebaseReady;
  final String? firebaseError;
  final VoidCallback onGuest;
  final Future<void> Function() onAuthenticated;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

enum _AuthMode { signIn, register, forgot }

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  _AuthMode _mode = _AuthMode.signIn;
  bool _busy = false;
  bool _obscure = true;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!widget.firebaseReady) {
      showMessage(context, 'Add your Firebase app configuration to enable secure sign-in.');
      return;
    }
    setState(() => _busy = true);
    try {
      switch (_mode) {
        case _AuthMode.signIn:
          await FirebaseAuth.instance.signInWithEmailAndPassword(
            email: _email.text.trim(),
            password: _password.text,
          );
          await widget.onAuthenticated();
        case _AuthMode.register:
          final credential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
            email: _email.text.trim(),
            password: _password.text,
          );
          await credential.user?.updateDisplayName(_name.text.trim());
          await widget.onAuthenticated();
        case _AuthMode.forgot:
          await FirebaseAuth.instance.sendPasswordResetEmail(email: _email.text.trim());
          if (mounted) showMessage(context, 'Password reset link sent. Check your email.');
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) showMessage(context, error.message ?? 'Authentication failed (${error.code}).');
    } catch (error) {
      if (mounted) showMessage(context, 'Could not complete the request: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _title => switch (_mode) {
    _AuthMode.signIn => 'Welcome back',
    _AuthMode.register => 'Create your account',
    _AuthMode.forgot => 'Reset your password',
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(26, 24, 26, 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(color: AppTheme.paleBlue, borderRadius: BorderRadius.circular(23)),
                      child: const Icon(Icons.favorite_rounded, color: AppTheme.blue, size: 38),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(_title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 9),
                  Text(
                    _mode == _AuthMode.forgot
                        ? 'We’ll email you a secure password reset link.'
                        : 'Simple, thoughtful health tracking for you and your loved ones.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.muted),
                  ),
                  if (!widget.firebaseReady) ...[
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: const Color(0xFFFFF5E5), borderRadius: BorderRadius.circular(16)),
                      child: const Text(
                        'Firebase is not configured yet. You can continue in private, on-device mode; cloud sign-in becomes available after setup.',
                        style: TextStyle(color: Color(0xFF805A20), height: 1.4),
                      ),
                    ),
                    if (widget.firebaseError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Firebase initialization failed: ${widget.firebaseError}',
                        style: const TextStyle(color: Color(0xFF9A3D45), fontSize: 12),
                      ),
                    ],
                  ],
                  const SizedBox(height: 27),
                  if (_mode == _AuthMode.register) ...[
                    TextFormField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Your name', prefixIcon: Icon(Icons.person_outline)),
                      validator: (value) => value == null || value.trim().isEmpty ? 'Enter your name.' : null,
                    ),
                    const SizedBox(height: 13),
                  ],
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(labelText: 'Email address', prefixIcon: Icon(Icons.mail_outline)),
                    validator: (value) {
                      final email = value?.trim() ?? '';
                      return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)
                          ? null
                          : 'Enter a valid email address.';
                    },
                  ),
                  if (_mode != _AuthMode.forgot) ...[
                    const SizedBox(height: 13),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscure,
                      autofillHints: _mode == _AuthMode.signIn
                          ? const [AutofillHints.password]
                          : const [AutofillHints.newPassword],
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _obscure = !_obscure),
                          icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        ),
                      ),
                      validator: (value) => value == null || value.length < 8
                          ? 'Use at least 8 characters.'
                          : null,
                    ),
                  ],
                  if (_mode == _AuthMode.signIn)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => setState(() => _mode = _AuthMode.forgot),
                        child: const Text('Forgot password?'),
                      ),
                    ),
                  const SizedBox(height: 11),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(width: 23, height: 23, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(switch (_mode) {
                            _AuthMode.signIn => 'Sign in',
                            _AuthMode.register => 'Create account',
                            _AuthMode.forgot => 'Send reset link',
                          }),
                  ),
                  const SizedBox(height: 12),
                  if (_mode != _AuthMode.forgot)
                    TextButton(
                      onPressed: () => setState(() {
                        _mode = _mode == _AuthMode.signIn ? _AuthMode.register : _AuthMode.signIn;
                      }),
                      child: Text(_mode == _AuthMode.signIn
                          ? 'New to BLOODGRID? Create account'
                          : 'Already have an account? Sign in'),
                    ),
                  if (_mode == _AuthMode.forgot)
                    TextButton(
                      onPressed: () => setState(() => _mode = _AuthMode.signIn),
                      child: const Text('Back to sign in'),
                    ),
                  if (_mode != _AuthMode.forgot) ...[
                    const SizedBox(height: 8),
                    Row(children: const [
                      Expanded(child: Divider()),
                      Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('OR')),
                      Expanded(child: Divider()),
                    ]),
                    const SizedBox(height: 9),
                    OutlinedButton.icon(
                      onPressed: widget.onGuest,
                      icon: const Icon(Icons.phone_android_rounded),
                      label: const Text('Continue on this device'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  const Text(
                    'Health records are for personal tracking and are not a substitute for medical advice.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.muted, fontSize: 12),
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
