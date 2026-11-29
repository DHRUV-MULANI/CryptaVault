import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../models/types.dart';
import '../services/api_service.dart';
import '../services/crypto_service.dart' as crypto;
import '../state/vault_provider.dart';

class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key, this.onShare});

  final VoidCallback? onShare;

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  final _search = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _folderFilter;
  bool _showTrashed = false;
  String? _uploadProgress;
  List<ApiFile> _files = [];
  final Map<String, FileMeta?> _metaCache = {};
  final Set<String> _pendingMeta = {};
  String? _attemptedWorkspace;
  String? _filterWorkspace;

  static const _profiles = [
    'PERFORMANCE',
    'STANDARD',
    'BALANCED',
    'STRONG',
    'PQ_STRONG',
    'MAXIMUM',
  ];

  static const Map<String, int> _chunkSizes = {
    'PERFORMANCE': 4 * 1024 * 1024,
    'STANDARD': 2 * 1024 * 1024,
    'BALANCED': 1 * 1024 * 1024,
    'STRONG': 512 * 1024,
    'PQ_STRONG': 256 * 1024,
    'MAXIMUM': 256 * 1024,
  };

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load(VaultProvider v, {bool force = false}) async {
    final ws = v.currentWorkspace?.id;
    if (ws == null || v.masterKey == null) return;
    // Mark the workspace as attempted up front: a failed load must not be
    // retried by the post-frame callback on every rebuild. Explicit refresh
    // still passes force: true and bypasses this guard.
    if (!force && _attemptedWorkspace == ws) return;
    _attemptedWorkspace = ws;
    final workspaceChanged = _filterWorkspace != ws;
    setState(() {
      _busy = true;
      _error = null;
      if (workspaceChanged) {
        _folderFilter = null;
        _filterWorkspace = ws;
        _files = [];
        _metaCache.clear();
        _pendingMeta.clear();
      }
    });
    try {
      final files = await v.api.listFiles(ws, includeDeleted: _showTrashed);
      if (!mounted) return;
      final metas = await Future.wait(files.map((f) => _decryptMeta(v, f)));
      if (!mounted) return;
      final cache = <String, FileMeta?>{};
      for (var i = 0; i < files.length; i++) {
        cache[files[i].id] = metas[i];
      }
      setState(() {
        _files = files;
        _metaCache
          ..clear()
          ..addAll(cache);
        _pendingMeta.clear();
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<FileMeta?> _decryptMeta(VaultProvider v, ApiFile file) async {
    try {
      final json = await crypto.openJson(
        v.masterKey!,
        Sealed(ivB64: file.metaIv, ctB64: file.encryptedMeta),
        aad: 'filemeta:${file.id}',
      );
      return FileMeta.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  FileMeta? _metaFor(VaultProvider v, ApiFile file) {
    if (_metaCache.containsKey(file.id)) return _metaCache[file.id];
    if (_pendingMeta.add(file.id)) {
      _decryptMeta(v, file).then((meta) {
        _pendingMeta.remove(file.id);
        if (!mounted) return;
        setState(() => _metaCache[file.id] = meta);
      });
    }
    return null;
  }

  List<String> _folderOptions() {
    final folders = <String>{};
    for (final meta in _metaCache.values) {
      final folder = meta?.folder?.trim();
      if (folder != null && folder.isNotEmpty) folders.add(folder);
    }
    final current = _folderFilter;
    if (current != null && current.isNotEmpty && !folders.contains(current)) {
      folders.add(current);
    }
    final options = folders.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return options;
  }

  List<ApiFile> _visibleFiles(VaultProvider v) {
    final query = _search.text.trim().toLowerCase();
    return _files.where((file) {
      final meta = _metaFor(v, file);
      final folder = meta?.folder;
      if (_folderFilter != null && folder != _folderFilter) return false;
      if (query.isEmpty) return true;
      final name = (meta?.name ?? file.id).toLowerCase();
      return name.contains(query);
    }).toList();
  }

  Future<void> _upload(VaultProvider v) async {
    final ws = v.currentWorkspace?.id;
    if (ws == null || v.masterKey == null) return;
    // file_picker 13 returns a list from pickFiles and already permits
    // multiple selection on mobile/desktop.
    final pickedFiles = await FilePicker.pickFiles();
    if (pickedFiles.isEmpty || !mounted) return;
    String profile = v.currentWorkspace!.defaultProfile;
    if (!_profiles.contains(profile)) profile = 'BALANCED';
    final folderController = TextEditingController();
    final result = await showDialog<_UploadOptions>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Encrypt & upload'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${pickedFiles.length} file(s) selected',
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 6),
            Text(
              pickedFiles.map((f) => f.name).join(', '),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: profile,
              decoration: const InputDecoration(
                labelText: 'Encryption profile',
              ),
              items: [
                for (final p in _profiles)
                  DropdownMenuItem(value: p, child: Text(p)),
              ],
              onChanged: (val) => profile = val ?? profile,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: folderController,
              decoration: const InputDecoration(
                labelText: 'Folder (optional)',
                hintText: 'e.g. Documents',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              ctx,
              _UploadOptions(profile, folderController.text.trim()),
            ),
            child: const Text('Upload'),
          ),
        ],
      ),
    );
    folderController.dispose();
    if (result == null) return;
    final chunkSize = _chunkSizes[result.profile] ?? _chunkSizes['BALANCED']!;
    setState(() {
      _busy = true;
      _error = null;
      _uploadProgress =
          'Uploading 1/${pickedFiles.length}: ${pickedFiles.first.name}';
    });
    try {
      for (var i = 0; i < pickedFiles.length; i++) {
        final picked = pickedFiles[i];
        if (!mounted) return;
        setState(() {
          _uploadProgress =
              'Uploading ${i + 1}/${pickedFiles.length}: ${picked.name}';
        });
        final bytes = Uint8List.fromList(await picked.readAsBytes());
        final enc = await crypto.encryptFile(
          name: picked.name,
          mime: picked.extension != null
              ? _guessMime(picked.extension!)
              : 'application/octet-stream',
          bytes: bytes,
          profile: result.profile,
          chunkSize: chunkSize,
          folder: result.folder.isEmpty ? null : result.folder,
          onProgress: (_) {
            // Progress is shown per file, not rebuilt for every chunk.
          },
        );
        final meta = await crypto.sealJson(
          v.masterKey!,
          enc.meta.toJson(),
          aad: 'filemeta:${enc.container.fileId}',
        );
        final wrapped = await crypto.wrapRawKey(
          v.masterKey!,
          enc.rawKey,
          'filekey:${enc.container.fileId}',
        );
        final containerBytes = Uint8List.fromList(
          utf8.encode(jsonEncode(enc.container.toJson())),
        );
        final contentTag = await crypto.sha256Hex(bytes);
        await v.api.uploadFile(
          workspaceId: ws,
          fileId: enc.container.fileId,
          encryptedMeta: meta.ctB64,
          metaIv: meta.ivB64,
          wrappedKey: wrapped.ctB64,
          wrappedIv: wrapped.ivB64,
          contentTag: contentTag,
          profile: result.profile,
          ciphertext: containerBytes,
        );
      }
      await _load(v, force: true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _uploadProgress = null;
        });
      }
    }
  }

  Future<void> _download(VaultProvider v, ApiFile file) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final meta =
          await _decryptMeta(v, file) ??
          FileMeta(
            name: file.id,
            type: 'application/octet-stream',
            size: 0,
            hash: '',
            chunkCount: 0,
            compression: 'none',
            profile: file.profile,
            createdAt: '',
          );
      final containerBytes = await v.api.downloadFile(file.id);
      final container = crypto.Container.fromJson(
        Map<String, dynamic>.from(
          jsonDecode(utf8.decode(containerBytes)) as Map,
        ),
      );
      final rawKey = await crypto.unwrapRawKey(
        v.masterKey!,
        Sealed(ivB64: file.wrappedIv, ctB64: file.wrappedKey),
        'filekey:${file.id}',
      );
      final plain = await crypto.decryptContainer(container, rawKey);
      final digest = await crypto.sha256Hex(plain);
      if (meta.hash.isNotEmpty && digest != meta.hash) {
        throw ApiException(0, 'Integrity check failed: hash mismatch');
      }
      final dir =
          await getDownloadsDirectory() ??
          await getApplicationDocumentsDirectory();
      var name = meta.name.replaceAll(RegExp(r'[/\\]'), '_');
      var out = File('${dir.path}${Platform.pathSeparator}$name');
      var counter = 1;
      while (out.existsSync()) {
        final dot = name.lastIndexOf('.');
        final base = dot > 0 ? name.substring(0, dot) : name;
        final ext = dot > 0 ? name.substring(dot) : '';
        out = File('${dir.path}${Platform.pathSeparator}$base ($counter)$ext');
        counter++;
      }
      await out.writeAsBytes(plain);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Saved to ${out.path}')));
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _trash(VaultProvider v, ApiFile file) async {
    setState(() => _busy = true);
    try {
      await v.api.trashFile(file.id);
      await _load(v, force: true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore(VaultProvider v, ApiFile file) async {
    setState(() => _busy = true);
    try {
      await v.api.untrashFile(file.id);
      await _load(v, force: true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(VaultProvider v, ApiFile file) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete permanently?'),
        content: const Text(
          'This removes the ciphertext and all versions. It cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await v.api.deleteFilePermanent(file.id);
      await _load(v, force: true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _guessMime(String ext) {
    switch (ext.toLowerCase()) {
      case 'txt':
      case 'md':
        return 'text/plain';
      case 'json':
        return 'application/json';
      case 'pdf':
        return 'application/pdf';
      case 'png':
        return 'image/png';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      default:
        return 'application/octet-stream';
    }
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  String _formatTimestamp(String value) {
    if (value.isEmpty) return '';
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return value;
    return parsed.toLocal().toString().split('.').first;
  }

  Widget _actionIcon({
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
    Color? color,
  }) {
    return Semantics(
      label: label,
      child: IconButton(
        icon: Icon(icon, color: color),
        tooltip: label,
        onPressed: onPressed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final v = context.watch<VaultProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ws = v.currentWorkspace?.id;
      if (ws != null &&
          v.masterKey != null &&
          !_busy &&
          _attemptedWorkspace != ws) {
        _load(v);
      }
    });
    final folderOptions = _folderOptions();
    final visible = _visibleFiles(v);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _search,
            decoration: const InputDecoration(
              hintText: 'Search files (name decrypted on display)',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              _error!,
              style: const TextStyle(color: Colors.redAccent),
            ),
          ),
        if (_uploadProgress != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _uploadProgress!,
                    style: const TextStyle(
                      color: Color(0xFF00D4FF),
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: _folderFilter,
                  isDense: true,
                  decoration: const InputDecoration(
                    labelText: 'Folder',
                    hintText: 'All folders',
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All folders'),
                    ),
                    for (final folder in folderOptions)
                      DropdownMenuItem<String?>(
                        value: folder,
                        child: Text(folder),
                      ),
                  ],
                  onChanged: (val) => setState(() => _folderFilter = val),
                ),
              ),
              const SizedBox(width: 12),
              Semantics(
                label: 'Show trashed',
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Show trashed', style: TextStyle(fontSize: 12)),
                    Switch(
                      value: _showTrashed,
                      onChanged: _busy
                          ? null
                          : (val) {
                              setState(() => _showTrashed = val == true);
                              _load(v, force: true);
                            },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Flexible(
                child: Text(
                  '${visible.length} file(s)',
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
              ),
              const Spacer(),
              if (_folderFilter != null)
                Flexible(
                  child: TextButton.icon(
                    onPressed: () => setState(() => _folderFilter = null),
                    icon: const Icon(Icons.clear, size: 14),
                    label: Text(
                      'Folder: $_folderFilter',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              _actionIcon(
                label: 'Refresh',
                icon: Icons.refresh,
                onPressed: _busy ? null : () => _load(v, force: true),
              ),
              FilledButton.icon(
                onPressed: _busy ? null : () => _upload(v),
                icon: const Icon(Icons.upload),
                label: const Text('Encrypt & upload'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _busy && _files.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : visible.isEmpty
              ? const Center(
                  child: Text(
                    'No files yet. Upload one to start your encrypted vault.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white60),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                  itemCount: visible.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (ctx, i) {
                    final file = visible[i];
                    final meta = _metaFor(v, file);
                    final shortId = file.id.length > 8
                        ? file.id.substring(0, 8)
                        : file.id;
                    final name = meta?.name ?? shortId;
                    final trashed = file.deletedAt != null;
                    final folder = meta?.folder;
                    final folderPart = (folder != null && folder.isNotEmpty)
                        ? ' · $folder'
                        : '';
                    final created = _formatTimestamp(meta?.createdAt ?? '');
                    final details = <String>[
                      'v${file.currentVersion} · '
                          '${_formatBytes(meta?.size ?? file.ciphertextSize)} plain · '
                          '${_formatBytes(file.ciphertextSize)} stored',
                      '${meta?.profile ?? file.profile}$folderPart',
                      if (created.isNotEmpty) 'created $created',
                      if (file.deletedAt != null)
                        'trashed ${_formatTimestamp(file.deletedAt!)}',
                    ];
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          trashed ? Icons.delete_outline : Icons.lock_outline,
                          color: trashed
                              ? Colors.redAccent
                              : const Color(0xFF00D4FF),
                        ),
                        title: Text(
                          name,
                          style: TextStyle(
                            decoration: trashed
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final line in details)
                              Text(line, style: const TextStyle(fontSize: 11)),
                          ],
                        ),
                        isThreeLine: true,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!trashed) ...[
                              _actionIcon(
                                label: 'Share',
                                icon: Icons.share_outlined,
                                onPressed: _busy
                                    ? null
                                    : () => widget.onShare?.call(),
                              ),
                              _actionIcon(
                                label: 'Download & decrypt',
                                icon: Icons.download_outlined,
                                onPressed: _busy
                                    ? null
                                    : () => _download(v, file),
                              ),
                              _actionIcon(
                                label: 'Trash',
                                icon: Icons.delete_outline,
                                onPressed: _busy ? null : () => _trash(v, file),
                              ),
                            ],
                            if (trashed) ...[
                              _actionIcon(
                                label: 'Restore',
                                icon: Icons.restore,
                                onPressed: _busy
                                    ? null
                                    : () => _restore(v, file),
                              ),
                              _actionIcon(
                                label: 'Delete permanently',
                                icon: Icons.delete_forever,
                                color: Colors.redAccent,
                                onPressed: _busy
                                    ? null
                                    : () => _delete(v, file),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _UploadOptions {
  final String profile;
  final String folder;
  const _UploadOptions(this.profile, this.folder);
}
