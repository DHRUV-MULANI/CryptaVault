import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/types.dart';
import '../services/crypto_service.dart' as crypto;
import '../state/vault_provider.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, this.onNavigate});

  final void Function(int index)? onNavigate;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _busy = false;
  bool _loadAttempted = false;
  String? _error;
  Map<String, dynamic>? _dashboard;
  List<String> _recentFiles = [];
  bool _loadingRecent = false;

  Future<void> _load(VaultProvider v) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final dashboard = await v.api.dashboard();
      if (!mounted) return;
      setState(() => _dashboard = dashboard);
      await _loadRecent(v);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadRecent(VaultProvider v) async {
    if (!mounted) return;
    final ws = v.currentWorkspace?.id;
    final mk = v.masterKey;
    if (ws == null || mk == null) {
      if (mounted) setState(() => _recentFiles = []);
      return;
    }
    if (mounted) setState(() => _loadingRecent = true);
    try {
      final files = await v.api.listFiles(ws);
      final recent = files.take(5).toList();
      final names = <String>[];
      for (final file in recent) {
        try {
          final json = await crypto.openJson(
            mk,
            Sealed(ivB64: file.metaIv, ctB64: file.encryptedMeta),
            aad: 'filemeta:${file.id}',
          );
          names.add(FileMeta.fromJson(json).name);
        } catch (_) {
          names.add('Encrypted file ${file.id.substring(0, 8)}');
        }
      }
      if (mounted) setState(() => _recentFiles = names);
    } catch (_) {
      if (mounted) setState(() => _recentFiles = []);
    } finally {
      if (mounted) setState(() => _loadingRecent = false);
    }
  }

  String _bytes(dynamic value) {
    final n = value is int ? value : int.tryParse('$value') ?? 0;
    if (n < 1024) return '$n B';
    if (n < 1024 * 1024) return '${(n / 1024).toStringAsFixed(1)} KB';
    if (n < 1024 * 1024 * 1024) {
      return '${(n / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(n / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  @override
  Widget build(BuildContext context) {
    final v = context.watch<VaultProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_loadAttempted && !_busy && _dashboard == null) {
        _loadAttempted = true;
        _load(v);
      }
    });
    final d = _dashboard ?? {};
    final ws = v.currentWorkspace;
    return RefreshIndicator(
      onRefresh: () => _load(v),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Dashboard',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
              Semantics(
                label: 'Refresh',
                child: IconButton(
                  onPressed: _busy ? null : () => _load(v),
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Refresh',
                ),
              ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _error!,
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
          if (_busy && _dashboard == null)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _stat('Files', '${d['files'] ?? 0}'),
              _stat('Shares', '${d['active_shares'] ?? d['shares'] ?? 0}'),
              _stat('Workspaces', '${d['workspaces'] ?? v.workspaces.length}'),
              _stat('Storage used', _bytes(d['bytes'] ?? d['used_bytes'] ?? 0)),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Quick actions',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: widget.onNavigate == null
                            ? null
                            : () => widget.onNavigate!(2),
                        icon: const Icon(Icons.share_outlined),
                        label: const Text('Shares'),
                      ),
                      OutlinedButton.icon(
                        onPressed: widget.onNavigate == null
                            ? null
                            : () => widget.onNavigate!(3),
                        icon: const Icon(Icons.monitor_heart_outlined),
                        label: const Text('Status'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Session summary',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  _kv('Email', v.user?.email ?? '-'),
                  _kv('Workspace', ws?.name ?? '-'),
                  _kv('API URL', v.api.baseUrl),
                  _kv('Lock status', v.status.name),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Framework status',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  _kv(
                    'Active encryption profile',
                    v.user?.defaultProfile ?? ws?.defaultProfile ?? '-',
                  ),
                  _kv('Workspace default', ws?.defaultProfile ?? '-'),
                  _kv(
                    'Zero-knowledge boundary',
                    'Client-side encryption active',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Recent files',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  if (_loadingRecent)
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_recentFiles.isEmpty)
                    const Text(
                      'No recent files.',
                      style: TextStyle(color: Colors.white60),
                    )
                  else
                    for (final name in _recentFiles)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.description_outlined),
                        title: Text(name, overflow: TextOverflow.ellipsis),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _stat(String label, String value) => SizedBox(
    width: 150,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: Colors.white60),
            ),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontSize: 16)),
          ],
        ),
      ),
    ),
  );

  Widget _kv(String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 150,
          child: Text(k, style: const TextStyle(color: Colors.white60)),
        ),
        Expanded(child: Text(v)),
      ],
    ),
  );
}
