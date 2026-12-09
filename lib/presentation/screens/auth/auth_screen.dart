import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../state/app_cubit.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

enum _AuthMode { signIn, signUp, resetPassword }

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  _AuthMode _mode = _AuthMode.signIn;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final cubit = context.read<AppCubit>();
    if (_mode == _AuthMode.signIn) {
      await cubit.signIn(_emailCtrl.text, _passwordCtrl.text);
    } else if (_mode == _AuthMode.signUp) {
      await cubit.signUp(
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
        displayName: _nameCtrl.text,
      );
    } else {
      await cubit.resetPassword(_emailCtrl.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocConsumer<AppCubit, AppState>(
      listener: (context, state) {
        if (state.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage!),
              backgroundColor: AppColors.overdue,
            ),
          );
          context.read<AppCubit>().clearMessages();
        } else if (state.infoMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.infoMessage!)),
          );
          context.read<AppCubit>().clearMessages();
        }
      },
      builder: (context, state) {
        final user = state.user;
        final needsVerification =
            user != null && !user.emailVerified && !user.isDemo;

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: Text(l10n.appName),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'en', label: Text('EN')),
                    ButtonSegment(value: 'mr', label: Text('मराठी')),
                  ],
                  selected: {state.locale.languageCode},
                  onSelectionChanged: (s) =>
                      context.read<AppCubit>().setLanguage(s.first),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card(
                        color: AppColors.primary,
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Row(
                            children: [
                              const CircleAvatar(
                                radius: 28,
                                backgroundColor: Colors.white,
                                child: Icon(
                                  Icons.agriculture,
                                  size: 32,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.appName,
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineSmall
                                          ?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      l10n.t('tagline'),
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (needsVerification)
                        _EmailVerificationCard(
                          email: user.email,
                          onResend: () =>
                              context.read<AppCubit>().sendVerificationEmail(),
                          onCheck: () =>
                              context.read<AppCubit>().checkEmailVerified(),
                          onSignOut: () => context.read<AppCubit>().signOut(),
                        )
                      else
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  SegmentedButton<_AuthMode>(
                                    segments: [
                                      ButtonSegment(
                                        value: _AuthMode.signIn,
                                        label: Text(l10n.t('sign_in')),
                                      ),
                                      ButtonSegment(
                                        value: _AuthMode.signUp,
                                        label: Text(l10n.t('sign_up')),
                                      ),
                                    ],
                                    selected: {
                                      _mode == _AuthMode.resetPassword
                                          ? _AuthMode.signIn
                                          : _mode
                                    },
                                    onSelectionChanged: (sel) {
                                      setState(() => _mode = sel.first);
                                    },
                                  ),
                                  const SizedBox(height: 18),
                                  if (_mode == _AuthMode.signUp) ...[
                                    TextFormField(
                                      controller: _nameCtrl,
                                      decoration: InputDecoration(
                                        labelText: l10n.t('full_name'),
                                        prefixIcon:
                                            const Icon(Icons.person_outline),
                                      ),
                                      textInputAction: TextInputAction.next,
                                      validator: (v) =>
                                          (v == null || v.trim().isEmpty)
                                              ? 'Enter your name'
                                              : null,
                                    ),
                                    const SizedBox(height: 14),
                                  ],
                                  TextFormField(
                                    controller: _emailCtrl,
                                    keyboardType: TextInputType.emailAddress,
                                    decoration: InputDecoration(
                                      labelText: l10n.t('email'),
                                      prefixIcon:
                                          const Icon(Icons.email_outlined),
                                    ),
                                    textInputAction:
                                        _mode == _AuthMode.resetPassword
                                            ? TextInputAction.done
                                            : TextInputAction.next,
                                    validator: (v) {
                                      if (v == null || !v.contains('@')) {
                                        return 'Enter a valid email';
                                      }
                                      return null;
                                    },
                                  ),
                                  if (_mode != _AuthMode.resetPassword) ...[
                                    const SizedBox(height: 14),
                                    TextFormField(
                                      controller: _passwordCtrl,
                                      obscureText: _obscurePassword,
                                      decoration: InputDecoration(
                                        labelText: l10n.t('password'),
                                        prefixIcon:
                                            const Icon(Icons.lock_outline),
                                        suffixIcon: IconButton(
                                          onPressed: () => setState(() =>
                                              _obscurePassword =
                                                  !_obscurePassword),
                                          icon: Icon(_obscurePassword
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined),
                                        ),
                                      ),
                                      onFieldSubmitted: (_) => _submit(),
                                      validator: (v) {
                                        if (v == null || v.length < 6) {
                                          return 'Minimum 6 characters';
                                        }
                                        return null;
                                      },
                                    ),
                                  ],
                                  const SizedBox(height: 18),
                                  SizedBox(
                                    height: 48,
                                    child: FilledButton(
                                      onPressed: state.loading ? null : _submit,
                                      child: state.loading
                                          ? const SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : Text(
                                              _mode == _AuthMode.signIn
                                                  ? l10n.t('sign_in')
                                                  : (_mode == _AuthMode.signUp
                                                      ? l10n.t('sign_up')
                                                      : l10n.t(
                                                          'reset_password')),
                                            ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  TextButton(
                                    onPressed: () {
                                      setState(() {
                                        _mode = _mode == _AuthMode.resetPassword
                                            ? _AuthMode.signIn
                                            : _AuthMode.resetPassword;
                                      });
                                    },
                                    child: Text(
                                      _mode == _AuthMode.resetPassword
                                          ? 'Back to Sign In'
                                          : l10n.t('reset_password'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 14),
                      Card(
                        color: AppColors.primaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                l10n.t('explore_demo'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: AppColors.onPrimaryContainer,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l10n.t('demo_subtitle'),
                                style: const TextStyle(
                                  color: AppColors.onPrimaryContainer,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: state.loading
                                    ? null
                                    : () =>
                                        context.read<AppCubit>().enterDemoMode(),
                                icon: const Icon(Icons.play_circle_outline),
                                label: Text(l10n.t('explore_demo')),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _EmailVerificationCard extends StatelessWidget {
  const _EmailVerificationCard({
    required this.email,
    required this.onResend,
    required this.onCheck,
    required this.onSignOut,
  });

  final String email;
  final VoidCallback onResend;
  final VoidCallback onCheck;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              Icons.mark_email_unread_outlined,
              size: 48,
              color: AppColors.primary,
            ),
            const SizedBox(height: 12),
            Text(
              l10n.t('verify_email'),
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'We sent a verification link to $email. Please verify your email before setting up your farm.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 48,
              child: FilledButton.icon(
                onPressed: onCheck,
                icon: const Icon(Icons.verified_outlined),
                label: const Text('I Have Verified My Email'),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: onResend,
              child: const Text('Resend Verification Email'),
            ),
            TextButton(
              onPressed: onSignOut,
              child: Text(l10n.t('sign_out')),
            ),
          ],
        ),
      ),
    );
  }
}
