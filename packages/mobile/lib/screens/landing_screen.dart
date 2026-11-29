import 'package:flutter/material.dart';

import 'auth_screen.dart';

class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  static const Color _accent = Color(0xFF00D4FF);
  static const Color _background = Color(0xFF080B11);

  static const List<_Highlight> _highlights = <_Highlight>[
    _Highlight(
      Icons.visibility_off_outlined,
      'Zero-knowledge by design',
      'Your passphrase derives keys on the client. The server stores ciphertext, encrypted metadata, and auth verifiers — never plaintext.',
    ),
    _Highlight(
      Icons.file_copy_outlined,
      'Client-side encryption',
      'Files are encrypted before upload with AES-GCM chunked containers. Keys stay in memory and are cleared on lock.',
    ),
    _Highlight(
      Icons.share_outlined,
      'Secure sharing',
      'Create capability links with expiry, max uses, password, and revocation. Decryption keys travel in URL fragments, not to the server.',
    ),
    _Highlight(
      Icons.groups_outlined,
      'Workspaces & collaboration',
      'Organize encrypted files into workspaces. Manage access, roles, and storage targets from one dynamic control plane.',
    ),
    _Highlight(
      Icons.tune,
      'Crypto-agile profiles',
      'Profile-driven cryptography with modern ciphers, KDFs, integrity checks, and a path to post-quantum readiness.',
    ),
    _Highlight(
      Icons.storage_outlined,
      'Multi-target storage',
      'Store encrypted blobs on local, S3-compatible, or other configured targets. Metadata stays managed; plaintext stays yours.',
    ),
  ];

  void _openAuth(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const AuthScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.shield_outlined, color: _accent),
            SizedBox(width: 8),
            Text('CryptaVault'),
          ],
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.shield_outlined,
                            size: 56,
                            color: _accent,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'CryptaVault',
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'ZERO-KNOWLEDGE STORAGE',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                              letterSpacing: 2.4,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'Your files. Your keys. Your vault.',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: _accent,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'CryptaVault is a zero-knowledge storage framework that '
                            'encrypts data in your browser before it ever leaves '
                            'your device. Share securely, manage workspaces, and '
                            'stay in control — even from the cloud.',
                            style: TextStyle(
                              color: Colors.white70,
                              height: 1.45,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'End-to-end encrypted. Crypto-agile. Built for the real web.',
                            style: TextStyle(color: _accent, fontSize: 12),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton(
                                  onPressed: () => _openAuth(context),
                                  child: const Text('Sign in'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: FilledButton.tonal(
                                  onPressed: () => _openAuth(context),
                                  child: const Text('Create account'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: const [
                      _QuickPoint('AES-GCM encrypted'),
                      _QuickPoint('Passphrase-derived keys'),
                      _QuickPoint('Share with expiry & revocation'),
                      _QuickPoint('Workspace-ready'),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Text(
                    'Everything a modern encrypted vault needs',
                    style: theme.textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'CryptaVault combines client-side cryptography, dynamic '
                    'workspaces, secure sharing, and admin controls into one '
                    'zero-knowledge platform.',
                    style: TextStyle(color: Colors.white60, height: 1.4),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  for (final highlight in _highlights)
                    _HighlightCard(highlight: highlight),
                  const SizedBox(height: 20),
                  const Text(
                    'CryptaVault — Zero-knowledge storage framework',
                    style: TextStyle(color: Colors.white38, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Highlight {
  const _Highlight(this.icon, this.title, this.description);

  final IconData icon;
  final String title;
  final String description;
}

class _HighlightCard extends StatelessWidget {
  const _HighlightCard({required this.highlight});

  final _Highlight highlight;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(highlight.icon, color: const Color(0xFF00D4FF)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    highlight.title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    highlight.description,
                    style: const TextStyle(
                      color: Colors.white60,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickPoint extends StatelessWidget {
  const _QuickPoint(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.check_circle_outline,
          size: 14,
          color: Colors.tealAccent,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    );
  }
}
