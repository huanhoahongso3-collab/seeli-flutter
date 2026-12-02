import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/app_store.dart';
import '../../core/l10n.dart';
import '../components.dart';
import '../social_buttons.dart';
import '../theme.dart';

class LoginScreen extends StatefulWidget {
  final VoidCallback onSignUp;
  const LoginScreen({super.key, required this.onSignUp});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _loading = false;
  String? _error;

  Future<void> _submit() async {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    if (email.isEmpty || pass.isEmpty) {
      setState(() => _error = l10n('auth.error.missing'));
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiClient.shared.login(email: email, password: pass);
      await AppStore.shared.handleAuthSuccess(res);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _google() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await SocialAuthHelper.signInWithGoogle();
      if (res != null) {
        await AppStore.shared.handleAuthSuccess(res);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _apple() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await SocialAuthHelper.signInWithApple();
      if (res != null) {
        await AppStore.shared.handleAuthSuccess(res);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    return SeeliScreen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          const Row(
            children: [
              EyeLogo(size: 36),
              SizedBox(width: 10),
              Text(
                'SEELI',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n('app.tagline'),
            style: SeeliTheme.mincho(context, size: 15, color: c.muted),
          ),
          const SizedBox(height: 28),
          SocialButtons(
            loading: _loading,
            onGoogle: _google,
            onApple: _apple,
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(child: HairLine()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  l10n('auth.or'),
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
              ),
              const Expanded(child: HairLine()),
            ],
          ),
          const SizedBox(height: 20),
          LabeledField(
            label: l10n('auth.email'),
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            hint: 'you@example.com',
          ),
          const SizedBox(height: 14),
          LabeledField(
            label: l10n('auth.password'),
            controller: _passCtrl,
            obscure: true,
          ),
          ErrorText(_error),
          const SizedBox(height: 20),
          PrimaryButton(
            label: l10n('auth.login'),
            loading: _loading,
            onPressed: _submit,
          ),
          const SizedBox(height: 12),
          SoftButton(
            label: l10n('auth.create_account'),
            onPressed: _loading ? null : widget.onSignUp,
          ),
          const SizedBox(height: 28),
          const Center(child: LanguageSwitch()),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class SignUpScreen extends StatefulWidget {
  final VoidCallback onBack;
  const SignUpScreen({super.key, required this.onBack});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _nameCtrl = TextEditingController();
  final _handleCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _loading = false;
  String? _error;

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final handle = _handleCtrl.text.trim().toLowerCase();
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;

    if (name.isEmpty || handle.isEmpty || email.isEmpty || pass.isEmpty) {
      setState(() => _error = l10n('auth.error.missing'));
      return;
    }
    if (!RegExp(r'^[a-z0-9._-]{2,30}$').hasMatch(handle)) {
      setState(() => _error = l10n('auth.error.handle'));
      return;
    }
    if (pass.length < 8) {
      setState(() => _error = l10n('auth.error.password_short'));
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiClient.shared.signUp(
        name: name,
        handle: handle,
        email: email,
        password: pass,
      );
      await AppStore.shared.handleAuthSuccess(res, showWelcome: true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _handleCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SeeliScreen(
      title: l10n('auth.signup.title'),
      onBack: widget.onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          LabeledField(
            label: l10n('auth.name'),
            controller: _nameCtrl,
          ),
          const SizedBox(height: 14),
          LabeledField(
            label: l10n('auth.handle'),
            controller: _handleCtrl,
            hint: 'tunna',
          ),
          const SizedBox(height: 14),
          LabeledField(
            label: l10n('auth.email'),
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 14),
          LabeledField(
            label: l10n('auth.password'),
            controller: _passCtrl,
            obscure: true,
          ),
          ErrorText(_error),
          const SizedBox(height: 24),
          PrimaryButton(
            label: l10n('auth.create_account'),
            loading: _loading,
            onPressed: _submit,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class AccountCreatedScreen extends StatefulWidget {
  final VoidCallback onContinue;
  const AccountCreatedScreen({super.key, required this.onContinue});

  @override
  State<AccountCreatedScreen> createState() => _AccountCreatedScreenState();
}

class _AccountCreatedScreenState extends State<AccountCreatedScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..forward();
  late final CurvedAnimation _scaleAnim = CurvedAnimation(
    parent: _ctrl,
    curve: Curves.easeOutBack,
  );

  @override
  void dispose() {
    _scaleAnim.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    return SeeliScreen(
      scrollable: false,
      child: Center(
        child: ScaleTransition(
          scale: _scaleAnim,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const EyeLogo(size: 56),
              const SizedBox(height: 20),
              Text(
                l10n('auth.welcome.title'),
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: c.ink,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                l10n('auth.welcome.body'),
                style: SeeliTheme.mincho(context, size: 15, color: c.muted),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              PrimaryButton(
                label: l10n('auth.welcome.cta'),
                onPressed: widget.onContinue,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
