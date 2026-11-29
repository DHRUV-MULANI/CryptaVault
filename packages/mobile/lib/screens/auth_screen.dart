import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/vault_provider.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static const _profiles = <String>[
    'PERFORMANCE',
    'STANDARD',
    'BALANCED',
    'STRONG',
    'PQ_STRONG',
    'MAXIMUM',
  ];
  static const _reservedEmailDomains = <String>{'example.invalid'};
  static const _publicDomainError =
      'Use a public email address; test, reserved, and local domains are not allowed.';

  bool register = false;
  bool busy = false;
  String? error;
  bool _attempted = false;
  bool _obscurePassphrase = true;
  String _profile = 'BALANCED';

  final email = TextEditingController();
  final pass = TextEditingController();
  final confirm = TextEditingController();
  final name = TextEditingController();
  final apiUrl = TextEditingController();

  @override
  void dispose() {
    email.dispose();
    pass.dispose();
    confirm.dispose();
    name.dispose();
    apiUrl.dispose();
    super.dispose();
  }

  String? _emailError(String value) {
    final normalized = value.trim().toLowerCase();
    if (normalized.isEmpty) return 'Email is required.';
    final parts = normalized.split('@');
    if (parts.length != 2) {
      return 'Enter a valid email address with a single @.';
    }
    final local = parts.first;
    final domain = parts.last;
    if (local.isEmpty || domain.isEmpty) return 'Enter a valid email address.';
    if (!RegExp(r'^[a-z0-9._%+-]+$').hasMatch(local)) {
      return 'Enter a valid email address.';
    }

    final localHost =
        domain == 'localhost' ||
        domain.endsWith('.localhost') ||
        domain.endsWith('.local') ||
        domain.startsWith('127.') ||
        !domain.contains('.');
    final reserved =
        _reservedEmailDomains.contains(domain) ||
        domain.endsWith('.test') ||
        domain.endsWith('.invalid') ||
        domain.endsWith('.example');
    if (localHost || reserved) return _publicDomainError;
    if (!RegExp(r'^[a-z0-9-]+(\.[a-z0-9-]+)+$').hasMatch(domain)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  String? _passphraseError(String value, {required bool locked}) {
    if (value.trim().isEmpty) return 'Passphrase is required.';
    if (!locked && value.length < 10) {
      return 'Passphrase must be at least 10 characters.';
    }
    return null;
  }

  String? _confirmError(String value) {
    if (value.isEmpty) return 'Confirm your passphrase.';
    if (value != pass.text) return 'Passphrases do not match.';
    return null;
  }

  int _strengthScore(String value) {
    var score = 0;
    if (value.length >= 10) score++;
    if (value.length >= 16) score++;
    if (value.contains(RegExp(r'[a-z]')) && value.contains(RegExp(r'[A-Z]'))) {
      score++;
    }
    if (value.contains(RegExp(r'[0-9]'))) score++;
    if (value.contains(RegExp(r'[^A-Za-z0-9]'))) score++;
    return score;
  }

  String _strengthLabel(int score) => score <= 2
      ? 'Weak'
      : score == 3
      ? 'Fair'
      : 'Strong';

  Color _strengthColor(int score) => score <= 2
      ? Colors.redAccent
      : score == 3
      ? Colors.amberAccent
      : Colors.tealAccent;

  Widget _visibilityToggle() => Semantics(
    label: _obscurePassphrase ? 'Show passphrase' : 'Hide passphrase',
    button: true,
    child: IconButton(
      icon: Icon(_obscurePassphrase ? Icons.visibility : Icons.visibility_off),
      tooltip: _obscurePassphrase ? 'Show passphrase' : 'Hide passphrase',
      onPressed: () => setState(() => _obscurePassphrase = !_obscurePassphrase),
    ),
  );

  Future<void> _submit(VaultProvider v) async {
    final locked = v.status == VaultStatus.locked;
    if (!locked) email.text = email.text.trim().toLowerCase();
    setState(() {
      busy = true;
      error = null;
      _attempted = true;
    });

    if (!locked) {
      final emailProblem = _emailError(email.text);
      final passProblem = _passphraseError(pass.text, locked: locked);
      final confirmProblem = register ? _confirmError(confirm.text) : null;
      if (emailProblem != null ||
          passProblem != null ||
          confirmProblem != null) {
        setState(() {
          busy = false;
          error = 'Please correct the highlighted fields.';
        });
        return;
      }
    } else {
      final passProblem = _passphraseError(pass.text, locked: locked);
      if (passProblem != null) {
        setState(() {
          busy = false;
          error = 'Please correct the highlighted fields.';
        });
        return;
      }
    }

    try {
      if (apiUrl.text.trim().isNotEmpty) await v.setApiUrl(apiUrl.text.trim());
      if (locked) {
        await v.unlock(pass.text);
      } else if (register) {
        await v.register(
          email.text,
          pass.text,
          name.text,
          defaultProfile: _profile,
        );
      } else {
        await v.login(email.text, pass.text);
      }
    } catch (e) {
      setState(() {
        error = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = context.watch<VaultProvider>();
    final locked = v.status == VaultStatus.locked;
    final emailProblem = locked ? null : _emailError(email.text);
    final passProblem = _passphraseError(pass.text, locked: locked);
    final confirmProblem = register && !locked
        ? _confirmError(confirm.text)
        : null;
    final strength = _strengthScore(pass.text);

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(
                      Icons.shield_outlined,
                      size: 48,
                      color: Color(0xFF00D4FF),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      locked
                          ? 'Unlock Vault'
                          : (register ? 'Create Account' : 'Sign In'),
                      style: Theme.of(context).textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      locked
                          ? 'Enter your passphrase to decrypt your master key locally.'
                          : 'Zero-knowledge encryption. Your passphrase never leaves this device.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 20),
                    if (!locked) ...[
                      TextField(
                        controller: email,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        onChanged: (_) {
                          if (_attempted) setState(() {});
                        },
                        decoration: InputDecoration(
                          labelText: 'Email',
                          hintText: 'you@example.com',
                          errorText: (_attempted || email.text.isNotEmpty)
                              ? emailProblem
                              : null,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (register) ...[
                        TextField(
                          controller: name,
                          decoration: const InputDecoration(
                            labelText: 'Display name (optional)',
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ] else ...[
                      Text(
                        'Account: ${v.user?.email ?? ''}',
                        style: const TextStyle(color: Colors.white70),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: pass,
                      obscureText: _obscurePassphrase,
                      onChanged: (_) {
                        if (_attempted) setState(() {});
                      },
                      decoration: InputDecoration(
                        labelText: 'Passphrase',
                        hintText: register && !locked
                            ? 'At least 10 characters'
                            : 'Enter passphrase',
                        errorText: (_attempted || pass.text.isNotEmpty)
                            ? passProblem
                            : null,
                        suffixIcon: _visibilityToggle(),
                      ),
                    ),
                    if (!locked && pass.text.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Semantics(
                        label:
                            'Passphrase strength: ${_strengthLabel(strength)}',
                        child: Row(
                          children: [
                            Expanded(
                              child: LinearProgressIndicator(
                                value: strength / 5.0,
                                minHeight: 4,
                                backgroundColor: Colors.white12,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  _strengthColor(strength),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Strength: ${_strengthLabel(strength)}',
                              style: TextStyle(
                                color: _strengthColor(strength),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (register && !locked) ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: confirm,
                        obscureText: _obscurePassphrase,
                        onChanged: (_) {
                          if (_attempted) setState(() {});
                        },
                        decoration: InputDecoration(
                          labelText: 'Confirm passphrase',
                          errorText: (_attempted || confirm.text.isNotEmpty)
                              ? confirmProblem
                              : null,
                          suffixIcon: _visibilityToggle(),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Semantics(
                        label: 'Default encryption profile',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Default encryption profile',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                for (final profile in _profiles)
                                  ChoiceChip(
                                    label: Text(profile),
                                    selected: _profile == profile,
                                    onSelected: (_) =>
                                        setState(() => _profile = profile),
                                    backgroundColor: Colors.white.withValues(
                                      alpha: 0.06,
                                    ),
                                    selectedColor: const Color(0xFF00D4FF)
                                        .withValues(alpha: 0.25),
                                    side: BorderSide(color: Colors.white24),
                                    visualDensity: VisualDensity.compact,
                                    labelStyle: TextStyle(
                                      fontSize: 12,
                                      color: _profile == profile
                                          ? Colors.white
                                          : Colors.white70,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    ExpansionTile(
                      title: const Text(
                        'Server settings',
                        style: TextStyle(fontSize: 14),
                      ),
                      children: [
                        TextField(
                          controller: apiUrl,
                          decoration: InputDecoration(
                            labelText: 'API URL',
                            hintText: v.api.baseUrl,
                          ),
                        ),
                      ],
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        error!,
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: busy ? null : () => _submit(v),
                      child: busy
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              locked
                                  ? 'Unlock'
                                  : (register ? 'Create account' : 'Sign in'),
                            ),
                    ),
                    if (!locked)
                      TextButton(
                        onPressed: () => setState(() => register = !register),
                        child: Text(
                          register
                              ? 'Have an account? Sign in'
                              : 'Need an account? Register',
                        ),
                      ),
                    if (locked)
                      TextButton(
                        onPressed: busy ? null : v.logout,
                        child: const Text('Use different account'),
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
