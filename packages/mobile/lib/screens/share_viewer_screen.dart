import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../models/types.dart';
import '../services/crypto_service.dart' as crypto;
import '../services/preferences_service.dart';
import '../services/share_link.dart';
import '../state/vault_provider.dart';

class _ImportedBundle {
  final String name;
  final String? type;
  final int? size;
  final String? hash;
  final String kdf;
  final String? saltB64;
  final int? iterations;
  final String containerB64;
  final Map<String, dynamic> sealedKey;
  final String? keyB64Url;
  final bool needsPassphrase;

  const _ImportedBundle({
    required this.name,
    this.type,
    this.size,
    this.hash,
    required this.kdf,
    this.saltB64,
    this.iterations,
    required this.containerB64,
    required this.sealedKey,
    this.keyB64Url,
    required this.needsPassphrase,
  });
}

class ShareViewerScreen extends StatefulWidget {
  final String? initialLink;
  const ShareViewerScreen({super.key, this.initialLink});

  @override
  State<ShareViewerScreen> createState() => _ShareViewerScreenState();
}

class _ShareViewerScreenState extends State<ShareViewerScreen> {
  final _link = TextEditingController();
  final _pin = TextEditingController();
  final _password = TextEditingController();
  final _bundlePassphrase = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _stage;
  String? _token;
  String? _keyB64Url;
  String? _fileName;
  String? _fileType;
  String? _fileHash;
  int? _fileSize;
  bool _needsPin = false;
  bool _needsPassword = false;
  Map<String, dynamic>? _info;
  _ImportedBundle? _bundle;

  @override
  void initState() {
    super.initState();
    if (widget.initialLink != null && widget.initialLink!.trim().isNotEmpty) {
      // Deep links are parsed on mount so the recipient sees the shared file
      // immediately; the Parse button remains available as a manual fallback.
      _link.text = widget.initialLink!.trim();
      _parse(notify: false);
      _rememberLink(_link.text);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _token == null) return;
        _loadInfo(context.read<VaultProvider>());
      });
    }
  }

  @override
  void dispose() {
    _link.dispose();
    _pin.dispose();
    _password.dispose();
    _bundlePassphrase.dispose();
    super.dispose();
  }

  Future<void> _rememberLink(String raw) async {
    final parsed = parseServerShareLink(raw);
    if (parsed.token == raw.trim() ||
        parsed.keyB64Url == null ||
        parsed.keyB64Url!.isEmpty) {
      return;
    }
    await PreferencesService.rememberShareLink(parsed.token, raw.trim());
  }

  void _setStage(String? value) {
    if (!mounted || _stage == value) return;
    setState(() => _stage = value);
  }

  int? _intOrNull(dynamic value) =>
      value is int ? value : int.tryParse(value?.toString() ?? '');

  String? get _pinError => _needsPin && _pin.text.trim().length != 8
      ? 'PIN must be exactly 8 digits.'
      : null;

  String? get _passwordError =>
      _needsPassword && _password.text.isEmpty ? 'Password is required.' : null;

  String? get _bundlePassphraseError =>
      _bundle?.needsPassphrase == true && _bundlePassphrase.text.isEmpty
      ? 'Passphrase is required to unwrap this bundle.'
      : null;

  bool get _canDownload =>
      !_busy &&
      _token != null &&
      _keyB64Url != null &&
      _keyB64Url!.isNotEmpty &&
      _pinError == null &&
      _passwordError == null;

  bool get _canDecryptBundle =>
      !_busy && _bundle != null && _bundlePassphraseError == null;

  void _parse({bool notify = true}) {
    void apply() {
      final raw = _link.text.trim();
      if (raw.isEmpty) {
        _token = null;
        _keyB64Url = null;
        _fileName = null;
        _fileType = null;
        _fileHash = null;
        _fileSize = null;
        _bundle = null;
        _error = 'Paste a share link first.';
        return;
      }
      final parsed = parseServerShareLink(raw);
      _token = parsed.token;
      _keyB64Url = parsed.keyB64Url;
      _fileName = parsed.name;
      _fileType = parsed.type;
      _fileHash = parsed.hash;
      _fileSize = parsed.size;
      _rememberLink(raw);
      _error = null;
      _info = null;
      _bundle = null;
      _needsPin = false;
      _needsPassword = false;
      _stage = null;
    }

    if (notify) {
      setState(apply);
    } else {
      apply();
    }
  }

  Future<void> _loadInfo(VaultProvider v) async {
    if (_token == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final info = await v.api.shareInfo(_token!);
      if (!mounted) return;
      setState(() {
        _info = info;
        _needsPin = info['pin_required'] == true;
        _needsPassword = info['password_protected'] == true;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Shared decrypt/verify/save path for both server links and local bundles.
  Future<void> _saveDecrypted({
    required Uint8List rawKey,
    required crypto.Container container,
    required String? name,
    required String? hash,
    int? size,
    String? fallbackToken,
    bool exactName = false,
  }) async {
    final total = container.chunks.length;
    _setStage('Decrypting chunk 1/$total…');
    final bytes = await crypto.decryptContainer(
      container,
      rawKey,
      onProgress: (fraction) {
        final done = (fraction * total).round().clamp(1, total);
        _setStage('Decrypting chunk $done/$total…');
      },
    );
    _setStage('Verifying hash…');
    if (hash != null && hash.isNotEmpty) {
      final actual = await crypto.sha256Hex(bytes);
      if (actual != hash) {
        throw Exception(
          'Integrity check failed: decrypted file hash does not match.',
        );
      }
    }
    if (size != null && size > 0 && bytes.length != size) {
      throw Exception(
        'Integrity check failed: decrypted file size does not match.',
      );
    }
    _setStage('Saving file…');
    final dir =
        await getDownloadsDirectory() ??
        await getApplicationDocumentsDirectory();
    final tokenPart = fallbackToken != null && fallbackToken.length > 8
        ? fallbackToken.substring(0, 8)
        : (fallbackToken ?? 'bundle');
    final resolved = name != null && name.isNotEmpty
        ? name
        : 'cryptavault-$tokenPart';
    final fileName = exactName && !resolved.contains(RegExp(r'[\\/]'))
        ? resolved
        : safeShareFileName(resolved);
    final out = File('${dir.path}${Platform.pathSeparator}$fileName');
    await out.writeAsBytes(bytes);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved decrypted file to ${out.path}')),
      );
    }
  }

  Future<void> _download(VaultProvider v) async {
    if (_token == null) return;
    if (_keyB64Url == null || _keyB64Url!.isEmpty) {
      setState(
        () => _error =
            'Missing decryption key. The full link must include #...?k=<key>.',
      );
      return;
    }
    final validation = _pinError ?? _passwordError;
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _stage = 'Downloading…';
    });
    try {
      final ciphertext = await v.api.downloadShare(
        _token!,
        password: _password.text.isNotEmpty ? _password.text : null,
        pin: _pin.text.isNotEmpty ? _pin.text.trim() : null,
      );
      _setStage('Reading container…');
      final container = crypto.Container.fromJson(
        Map<String, dynamic>.from(jsonDecode(utf8.decode(ciphertext)) as Map),
      );
      await _saveDecrypted(
        rawKey: crypto.b64UrlToBytes(_keyB64Url!),
        container: container,
        name: _fileName,
        hash: _fileHash,
        size: _fileSize,
        fallbackToken: _token,
      );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _stage = null;
        });
      }
    }
  }

  Future<void> _pickBundle() async {
    if (_busy) return;
    setState(() => _error = null);
    try {
      final pickedFiles = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['cvshare.json', 'cvshare', 'json'],
      );
      if (pickedFiles.isEmpty) return;
      final picked = pickedFiles.first;
      final bytes = await picked.readAsBytes();
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map) throw Exception('Invalid share bundle.');
      final root = Map<String, dynamic>.from(decoded);
      if (root['kind'] != 'cryptavault-share-bundle') {
        throw Exception('Not a CryptaVault share bundle.');
      }
      final rawPayload = root['payload'];
      if (rawPayload is! Map) {
        throw Exception('Share bundle is missing its payload.');
      }
      final payload = Map<String, dynamic>.from(rawPayload);
      final rawKey = payload['key'];
      if (rawKey is! Map) {
        throw Exception('Share bundle is missing its wrapped file key.');
      }
      final containerB64 = payload['containerB64'] as String?;
      if (containerB64 == null || containerB64.isEmpty) {
        throw Exception('Share bundle is missing its container.');
      }
      final kdf = (payload['kdf'] as String? ?? 'raw').toLowerCase();
      final keyB64Url =
          (root['keyB64Url'] as String?) ?? (payload['keyB64Url'] as String?);
      final name = payload['name'] as String?;
      setState(() {
        _bundle = _ImportedBundle(
          name: name != null && name.isNotEmpty ? name : picked.name,
          type: payload['type'] as String?,
          size: _intOrNull(payload['size']),
          hash: payload['hash'] as String?,
          kdf: kdf,
          saltB64: payload['saltB64'] as String?,
          iterations: _intOrNull(payload['iterations']),
          containerB64: containerB64,
          sealedKey: Map<String, dynamic>.from(rawKey),
          keyB64Url: keyB64Url != null && keyB64Url.isNotEmpty
              ? keyB64Url
              : null,
          needsPassphrase:
              kdf == 'pbkdf2' || keyB64Url == null || keyB64Url.isEmpty,
        );
        _bundlePassphrase.text = '';
        _token = null;
        _stage = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _decryptBundle() async {
    final bundle = _bundle;
    if (bundle == null || _busy) return;
    final validation = _bundlePassphraseError;
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _stage = 'Unwrapping share key…';
    });
    try {
      late final Uint8List shareKeyBytes;
      if (bundle.kdf == 'pbkdf2') {
        if (bundle.saltB64 == null || bundle.saltB64!.isEmpty) {
          throw Exception('Share bundle is missing its KDF salt.');
        }
        final derived = await crypto.deriveMasterKey(
          _bundlePassphrase.text,
          crypto.b64ToBytes(bundle.saltB64!),
          iterations: bundle.iterations ?? crypto.kdfIterations,
        );
        shareKeyBytes = Uint8List.fromList(await derived.extractBytes());
      } else if (bundle.keyB64Url != null) {
        shareKeyBytes = crypto.b64UrlToBytes(bundle.keyB64Url!);
      } else if (bundle.saltB64 != null && bundle.saltB64!.isNotEmpty) {
        // Legacy raw bundle without a capability key: derive from the supplied
        // passphrase using the salt recorded in the payload.
        final derived = await crypto.deriveMasterKey(
          _bundlePassphrase.text,
          crypto.b64ToBytes(bundle.saltB64!),
          iterations: bundle.iterations ?? crypto.kdfIterations,
        );
        shareKeyBytes = Uint8List.fromList(await derived.extractBytes());
      } else {
        // Last-resort compatibility: use the passphrase bytes as the raw key.
        final encoded = utf8.encode(_bundlePassphrase.text);
        shareKeyBytes = Uint8List(32);
        shareKeyBytes.setAll(
          0,
          encoded.length > 32 ? encoded.sublist(0, 32) : encoded,
        );
      }
      final shareKey = await crypto.importAesKey(shareKeyBytes);
      final sealed = bundle.sealedKey;
      final rawKey = await crypto.open(
        shareKey,
        Sealed(
          ivB64: sealed['ivB64'] as String,
          ctB64: sealed['ctB64'] as String,
        ),
        aad: 'sharekey:v1',
      );
      _setStage('Reading container…');
      final container = crypto.Container.fromJson(
        Map<String, dynamic>.from(
          jsonDecode(utf8.decode(crypto.b64ToBytes(bundle.containerB64)))
              as Map,
        ),
      );
      await _saveDecrypted(
        rawKey: rawKey,
        container: container,
        name: bundle.name,
        hash: bundle.hash,
        size: bundle.size,
        fallbackToken: 'bundle',
        exactName: true,
      );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _stage = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = context.watch<VaultProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Open share')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Paste the full share link. The key and original file name stay in the link fragment and never go to the server.',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _link,
              decoration: const InputDecoration(
                labelText: 'Share link',
                hintText: 'https://.../#/s/<token>?k=<key>',
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: _parse, child: const Text('Parse link')),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _pickBundle,
              icon: const Icon(Icons.folder_open),
              label: const Text('Import .cvshare bundle'),
            ),
            if (_bundle != null) ...[
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _bundle!.name,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${_bundle!.type ?? 'unknown type'} · ${_bundle!.size ?? '?'} bytes · ${_bundle!.kdf}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white60,
                        ),
                      ),
                      if (_bundle!.needsPassphrase) ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: _bundlePassphrase,
                          decoration: const InputDecoration(
                            labelText: 'Bundle passphrase',
                          ),
                          obscureText: true,
                          onChanged: (_) => setState(() {}),
                        ),
                        if (_bundlePassphraseError != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              _bundlePassphraseError!,
                              style: const TextStyle(
                                color: Colors.orangeAccent,
                                fontSize: 11,
                              ),
                            ),
                          ),
                      ],
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _canDecryptBundle ? _decryptBundle : null,
                        icon: const Icon(Icons.download),
                        label: const Text('Download & decrypt'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (_token != null) ...[
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_fileName != null && _fileName!.isNotEmpty)
                        Text(
                          _fileName!,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      if (_fileType != null && _fileType!.isNotEmpty)
                        Text(
                          '${_fileType!} · ${_fileSize ?? '?'} bytes',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.white60,
                          ),
                        ),
                      SelectableText(
                        'Token: $_token',
                        style: const TextStyle(fontSize: 12),
                      ),
                      Text(
                        'Key fragment: ${_keyB64Url != null ? 'present' : 'MISSING'}',
                        style: TextStyle(
                          color: _keyB64Url != null
                              ? Colors.greenAccent
                              : Colors.redAccent,
                          fontSize: 12,
                        ),
                      ),
                      if (_info != null)
                        Text(
                          'Expires: ${_info!['expires_at'] ?? 'never'} · '
                          'Uses left: ${_info!['remaining_uses'] ?? '?'}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.white60,
                          ),
                        ),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: _busy ? null : () => _loadInfo(v),
                        child: const Text('Check link requirements'),
                      ),
                      if (_needsPin) ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: _pin,
                          decoration: const InputDecoration(
                            labelText: '8-digit PIN',
                          ),
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          maxLength: 8,
                          onChanged: (_) => setState(() {}),
                        ),
                        if (_pinError != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              _pinError!,
                              style: const TextStyle(
                                color: Colors.orangeAccent,
                                fontSize: 11,
                              ),
                            ),
                          ),
                      ],
                      if (_needsPassword) ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: _password,
                          decoration: const InputDecoration(
                            labelText: 'Password',
                          ),
                          obscureText: true,
                          onChanged: (_) => setState(() {}),
                        ),
                        if (_passwordError != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              _passwordError!,
                              style: const TextStyle(
                                color: Colors.orangeAccent,
                                fontSize: 11,
                              ),
                            ),
                          ),
                      ],
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _canDownload ? () => _download(v) : null,
                        icon: const Icon(Icons.download),
                        label: const Text('Download & decrypt'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Colors.redAccent)),
            ],
            if (_stage != null) ...[
              const SizedBox(height: 12),
              Text(_stage!, style: const TextStyle(color: Color(0xFF00D4FF))),
              const SizedBox(height: 6),
              const LinearProgressIndicator(minHeight: 2),
            ],
            if (_busy && _stage == null) ...[
              const SizedBox(height: 16),
              const Center(child: CircularProgressIndicator()),
            ],
          ],
        ),
      ),
    );
  }
}
