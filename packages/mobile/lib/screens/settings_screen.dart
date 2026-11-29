import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/types.dart';
import '../services/preferences_service.dart';
import '../state/vault_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _apiUrl = TextEditingController();
  final _apiUrlFocus = FocusNode();
  final _workspaceName = TextEditingController();
  final _displayName = TextEditingController();
  final _displayNameFocus = FocusNode();
  final _memberEmail = TextEditingController();

  bool _busy = false;
  String? _error;
  String? _health;
  String? _lastBaseUrl;
  String? _lastDisplayName;

  String _themeMode = 'dark';
  int _autoLockMinutes = 15;
  int _shareTtlHours = 168;

  List<ApiMember> _members = [];
  String? _membersWorkspace;
  bool _loadingMembers = false;
  String? _membersError;
  String _newMemberRole = 'member';

  static const _profiles = [
    'PERFORMANCE',
    'STANDARD',
    'BALANCED',
    'STRONG',
    'PQ_STRONG',
    'MAXIMUM',
  ];
  static const _roles = ['owner', 'admin', 'member', 'viewer'];
  static const _themes = ['dark', 'light', 'system'];
  static const _autoLockOptions = [0, 1, 5, 15, 30, 60];
  static const _shareTtlOptions = [1, 24, 72, 168, 720];

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  @override
  void dispose() {
    _apiUrl.dispose();
    _apiUrlFocus.dispose();
    _workspaceName.dispose();
    _displayName.dispose();
    _displayNameFocus.dispose();
    _memberEmail.dispose();
    super.dispose();
  }

  Future<void> _loadPreferences() async {
    final theme = await PreferencesService.getThemeMode();
    final autoLock = await PreferencesService.getAutoLockMinutes();
    final ttl = await PreferencesService.getShareTtlHours();
    if (!mounted) return;
    setState(() {
      _themeMode = theme;
      _autoLockMinutes = autoLock;
      _shareTtlHours = ttl;
    });
  }

  /// Keep text fields in sync with provider data without clobbering edits.
  void _syncControllers(VaultProvider v) {
    final url = v.api.baseUrl;
    if (_lastBaseUrl != url) {
      _lastBaseUrl = url;
      if (!_apiUrlFocus.hasFocus) _apiUrl.text = url;
    }
    final name = v.user?.displayName ?? '';
    if (_lastDisplayName != name) {
      _lastDisplayName = name;
      if (!_displayNameFocus.hasFocus) _displayName.text = name;
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  bool _canManageMembers(VaultProvider v) {
    final workspaceRole = v.currentWorkspace?.role.toLowerCase();
    if (workspaceRole == 'owner' || workspaceRole == 'admin') return true;
    return v.user?.role.toLowerCase() == 'admin';
  }

  bool _isSelf(VaultProvider v, ApiMember member) =>
      v.user?.id != null && member.userId == v.user!.id;

  Future<void> _loadMembers(VaultProvider v, {bool force = false}) async {
    final ws = v.currentWorkspace?.id;
    if (ws == null) {
      if (mounted) {
        setState(() {
          _members = [];
          _membersWorkspace = null;
          _membersError = null;
        });
      }
      return;
    }
    if (!force && (_loadingMembers || _membersWorkspace == ws)) return;
    _loadingMembers = true;
    if (mounted) setState(() => _membersError = null);
    try {
      final members = await v.api.listWorkspaceMembers(ws);
      if (!mounted) return;
      setState(() {
        _members = members;
        _membersWorkspace = ws;
      });
    } catch (e) {
      if (mounted) setState(() => _membersError = e.toString());
    } finally {
      _loadingMembers = false;
    }
  }

  Future<void> _refresh(VaultProvider v) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await v.refresh();
      await _loadPreferences();
      await _loadMembers(v, force: true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkHealth(VaultProvider v) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final health = await v.api.health();
      final ready = await v.api.ready();
      if (mounted) {
        setState(() {
          _health =
              'health → ${health['status'] ?? 'ok'} · '
              'ready → ${ready['status'] ?? 'ok'}';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveUrl(VaultProvider v) async {
    if (_apiUrl.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await v.setApiUrl(_apiUrl.text.trim());
      await v.refresh();
      _snack('Server URL updated');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createWorkspace(VaultProvider v) async {
    final name = _workspaceName.text.trim();
    if (name.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ws = await v.api.createWorkspace(name);
      await v.refresh();
      v.selectWorkspace(ws.id);
      _workspaceName.clear();
      _snack('Created workspace ${ws.name}');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveProfile(VaultProvider v) async {
    final name = _displayName.text.trim();
    if (name.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await v.api.updateMe({'display_name': name});
      await v.refresh();
      _snack('Profile updated');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setDefaultProfile(VaultProvider v, String profile) async {
    if (_busy || profile == v.user?.defaultProfile) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await v.api.updateMe({'default_profile': profile});
      await v.refresh();
      _snack('Default profile updated');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setTheme(String value) async {
    if (value == _themeMode) return;
    setState(() => _themeMode = value);
    await PreferencesService.setThemeMode(value);
    _snack('Theme preference saved');
  }

  Future<void> _setAutoLock(int minutes) async {
    if (minutes == _autoLockMinutes) return;
    setState(() => _autoLockMinutes = minutes);
    await PreferencesService.setAutoLockMinutes(minutes);
    _snack(
      minutes == 0 ? 'Auto-lock disabled' : 'Auto-lock set to $minutes min',
    );
  }

  Future<void> _setShareTtl(int hours) async {
    if (hours == _shareTtlHours) return;
    setState(() => _shareTtlHours = hours);
    await PreferencesService.setShareTtlHours(hours);
    _snack('Default share expiry set to $hours h');
  }

  Future<void> _addMember(VaultProvider v) async {
    final ws = v.currentWorkspace?.id;
    final email = _memberEmail.text.trim();
    if (ws == null || email.isEmpty || !_canManageMembers(v)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await v.api.addWorkspaceMember(ws, email, _newMemberRole);
      _memberEmail.clear();
      await _loadMembers(v, force: true);
      _snack('Member added');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeRole(
    VaultProvider v,
    ApiMember member,
    String role,
  ) async {
    final ws = v.currentWorkspace?.id;
    if (ws == null || role == member.role || _isSelf(v, member)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await v.api.updateWorkspaceMember(ws, member.userId, role);
      await _loadMembers(v, force: true);
      _snack('Role updated');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeMember(VaultProvider v, ApiMember member) async {
    final ws = v.currentWorkspace?.id;
    if (ws == null || _isSelf(v, member)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove member?'),
        content: Text('Remove ${member.email} from this workspace?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await v.api.removeWorkspaceMember(ws, member.userId);
      await _loadMembers(v, force: true);
      _snack('Member removed');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _kv(String key, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 130,
          child: Text(key, style: const TextStyle(color: Colors.white60)),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );

  Widget _memberRow(VaultProvider v, ApiMember member, bool canManage) {
    final self = _isSelf(v, member);
    final enabled = canManage && !_busy && !self;
    final role = _roles.contains(member.role) ? member.role : 'viewer';
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Row(
          children: [
            const Icon(Icons.person_outline, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(member.email, overflow: TextOverflow.ellipsis),
                  Text(
                    '${member.displayName}${self ? ' · you' : ''}',
                    style: const TextStyle(fontSize: 11, color: Colors.white60),
                  ),
                ],
              ),
            ),
            Semantics(
              label: 'Role for ${member.email}',
              child: DropdownButton<String>(
                value: role,
                items: [
                  for (final r in _roles)
                    DropdownMenuItem(value: r, child: Text(r)),
                ],
                onChanged: enabled
                    ? (val) {
                        if (val != null) _changeRole(v, member, val);
                      }
                    : null,
              ),
            ),
            Semantics(
              label: 'Remove member',
              child: IconButton(
                icon: const Icon(Icons.person_remove_outlined),
                tooltip: self ? 'Cannot remove yourself' : 'Remove member',
                onPressed: enabled ? () => _removeMember(v, member) : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final v = context.watch<VaultProvider>();
    _syncControllers(v);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _busy) return;
      _loadMembers(v);
    });

    final ws = v.currentWorkspace;
    final canManage = _canManageMembers(v);
    final currentProfile = v.user?.defaultProfile;
    final profile =
        (currentProfile != null && _profiles.contains(currentProfile))
        ? currentProfile
        : 'BALANCED';
    final theme = _themes.contains(_themeMode) ? _themeMode : 'dark';
    final autoLock = _autoLockOptions.contains(_autoLockMinutes)
        ? _autoLockMinutes
        : 15;
    final ttl = _shareTtlOptions.contains(_shareTtlHours)
        ? _shareTtlHours
        : 168;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _error!,
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Account',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(v.user?.email ?? ''),
                  Text(
                    'Role: ${v.user?.role ?? '?'} · Default profile: '
                    '${v.user?.defaultProfile ?? '?'}',
                    style: const TextStyle(fontSize: 12, color: Colors.white60),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _displayName,
                    focusNode: _displayNameFocus,
                    decoration: const InputDecoration(
                      labelText: 'Display name',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Semantics(
                    label: 'Save profile',
                    child: FilledButton(
                      onPressed: _busy ? null : () => _saveProfile(v),
                      child: const Text('Save profile'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Semantics(
                    label: 'Default profile',
                    child: DropdownButtonFormField<String>(
                      initialValue: profile,
                      decoration: const InputDecoration(
                        labelText: 'Default encryption profile',
                      ),
                      items: [
                        for (final p in _profiles)
                          DropdownMenuItem(value: p, child: Text(p)),
                      ],
                      onChanged: _busy
                          ? null
                          : (val) {
                              if (val != null) _setDefaultProfile(v, val);
                            },
                    ),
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
                    'Preferences',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Semantics(
                    label: 'Theme mode',
                    child: DropdownButtonFormField<String>(
                      initialValue: theme,
                      decoration: const InputDecoration(
                        labelText: 'Theme mode',
                      ),
                      items: [
                        for (final t in _themes)
                          DropdownMenuItem(value: t, child: Text(t)),
                      ],
                      onChanged: (val) {
                        if (val != null) _setTheme(val);
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Semantics(
                    label: 'Auto-lock',
                    child: DropdownButtonFormField<int>(
                      initialValue: autoLock,
                      decoration: const InputDecoration(labelText: 'Auto-lock'),
                      items: [
                        for (final m in _autoLockOptions)
                          DropdownMenuItem(
                            value: m,
                            child: Text(m == 0 ? 'Off' : '$m min'),
                          ),
                      ],
                      onChanged: (val) {
                        if (val != null) _setAutoLock(val);
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Semantics(
                    label: 'Default share TTL',
                    child: DropdownButtonFormField<int>(
                      initialValue: ttl,
                      decoration: const InputDecoration(
                        labelText: 'Default share expiry',
                      ),
                      items: [
                        for (final h in _shareTtlOptions)
                          DropdownMenuItem(
                            value: h,
                            child: Text(h == 1 ? '1 hour' : '$h hours'),
                          ),
                      ],
                      onChanged: (val) {
                        if (val != null) _setShareTtl(val);
                      },
                    ),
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
                    'Workspaces',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  if (v.workspaces.isEmpty)
                    const Text(
                      'No workspaces yet.',
                      style: TextStyle(color: Colors.white60),
                    ),
                  for (final workspace in v.workspaces)
                    ListTile(
                      leading: const Icon(Icons.folder_outlined),
                      title: Text(workspace.name),
                      subtitle: Text(
                        '${workspace.role} · ${workspace.defaultProfile}',
                      ),
                      selected:
                          v.currentWorkspaceId == workspace.id ||
                          (v.currentWorkspaceId == null &&
                              v.workspaces.first == workspace),
                      onTap: () => v.selectWorkspace(workspace.id),
                    ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _workspaceName,
                    decoration: const InputDecoration(
                      labelText: 'New workspace name',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Semantics(
                    label: 'Create workspace',
                    child: FilledButton(
                      onPressed: _busy ? null : () => _createWorkspace(v),
                      child: const Text('Create workspace'),
                    ),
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
                    'Workspace members',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  if (ws == null)
                    const Text(
                      'Select or create a workspace to manage members.',
                      style: TextStyle(color: Colors.white60),
                    )
                  else ...[
                    Text(
                      'Your role here: ${ws.role} · '
                      '${canManage ? 'You can manage members' : 'Owner/admin role required'}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white60,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _memberEmail,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Member email',
                              hintText: 'teammate@example.com',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        DropdownButton<String>(
                          value: _newMemberRole,
                          items: [
                            for (final r in _roles)
                              DropdownMenuItem(value: r, child: Text(r)),
                          ],
                          onChanged: (_busy || !canManage)
                              ? null
                              : (val) => setState(() {
                                  _newMemberRole = val ?? _newMemberRole;
                                }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Semantics(
                      label: 'Add member',
                      child: FilledButton.icon(
                        onPressed:
                            (_busy ||
                                !canManage ||
                                _memberEmail.text.trim().isEmpty)
                            ? null
                            : () => _addMember(v),
                        icon: const Icon(Icons.person_add_outlined),
                        label: const Text('Add member'),
                      ),
                    ),
                    if (_membersError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _membersError!,
                          style: const TextStyle(
                            color: Colors.redAccent,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    if (_loadingMembers && _members.isEmpty)
                      const LinearProgressIndicator()
                    else if (_members.isEmpty)
                      const Text(
                        'No members found.',
                        style: TextStyle(color: Colors.white60),
                      )
                    else
                      for (final member in _members)
                        _memberRow(v, member, canManage),
                  ],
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
                    'Connection',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _apiUrl,
                    focusNode: _apiUrlFocus,
                    decoration: const InputDecoration(
                      labelText: 'API / site URL',
                      hintText: 'https://cryptavault.dhruvmulani.com',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Semantics(
                        label: 'Save URL',
                        child: FilledButton(
                          onPressed: _busy ? null : () => _saveUrl(v),
                          child: const Text('Save URL'),
                        ),
                      ),
                      Semantics(
                        label: 'Check health',
                        child: OutlinedButton(
                          onPressed: _busy ? null : () => _checkHealth(v),
                          child: const Text('Check health'),
                        ),
                      ),
                      Semantics(
                        label: 'Refresh',
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : () => _refresh(v),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Refresh'),
                        ),
                      ),
                    ],
                  ),
                  if (_health != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _health!,
                      style: const TextStyle(color: Colors.greenAccent),
                    ),
                  ],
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
                    'Session diagnostics',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  _kv('Email', v.user?.email ?? '-'),
                  _kv('User ID', v.user?.id ?? '-'),
                  _kv('Workspace', ws?.name ?? '-'),
                  _kv('API URL', v.api.baseUrl),
                  FutureBuilder<String?>(
                    future: v.api.storage.getToken(),
                    builder: (context, snapshot) => _kv(
                      'Token present',
                      snapshot.connectionState == ConnectionState.done
                          ? ((snapshot.data ?? '').isNotEmpty ? 'yes' : 'no')
                          : 'checking…',
                    ),
                  ),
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
                    'Zero-knowledge boundary',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Your passphrase and master key never leave this device. '
                    'The server only sees ciphertext, wrapped keys, and encrypted '
                    'metadata. Lock the vault to clear the master key from memory.',
                    style: TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Semantics(
                        label: 'Lock',
                        child: OutlinedButton.icon(
                          onPressed: v.lock,
                          icon: const Icon(Icons.lock_outline),
                          label: const Text('Lock'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Semantics(
                        label: 'Sign out',
                        child: FilledButton.icon(
                          onPressed: v.logout,
                          icon: const Icon(Icons.logout),
                          label: const Text('Sign out'),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.redAccent,
                          ),
                        ),
                      ),
                    ],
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
}
