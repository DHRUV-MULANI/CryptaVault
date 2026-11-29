import 'package:flutter/material.dart';

class CatalogScreen extends StatelessWidget {
  const CatalogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Crypto catalog'),
        backgroundColor: const Color(0xFF080B11),
      ),
      body: const _CatalogBrowser(),
    );
  }
}

enum _CatalogCategory { all, symmetric, kdf, hash, container, pq }

class _CatalogEntry {
  const _CatalogEntry({
    required this.name,
    required this.category,
    required this.family,
    required this.description,
    required this.keySize,
    required this.use,
    required this.securityNotes,
    this.wireId = '—',
    this.status = 'production',
    this.aliases = const <String>[],
  });

  final String name;
  final _CatalogCategory category;
  final String family;
  final String description;
  final String keySize;
  final String use;
  final String securityNotes;
  final String wireId;
  final String status;
  final List<String> aliases;

  bool matches(String term) {
    if (term.isEmpty) return true;
    final haystack = <String>[
      name,
      family,
      description,
      keySize,
      use,
      securityNotes,
      wireId,
      status,
      ...aliases,
    ].join(' ').toLowerCase();
    return haystack.contains(term);
  }
}

// Names, wire IDs, statuses, sizes and descriptions mirror the exported web
// catalog (packages/web/src/generated/catalog.json) and AcademyPage.tsx.
const List<_CatalogEntry> _catalogEntries = <_CatalogEntry>[
  _CatalogEntry(
    name: 'AES-GCM (aes-256-gcm)',
    category: _CatalogCategory.symmetric,
    family: 'Symmetric AEAD',
    wireId: '0x0103',
    description:
        'Hardware-accelerated authenticated encryption: key 32 bytes, '
        'nonce 12 bytes, tag 16 bytes; 256-bit classical security.',
    keySize: '32-byte key · 12-byte nonce · 16-byte tag',
    use:
        'The portal encrypts file chunks and manifests with WebCrypto '
        'AES-GCM. It is the symmetric cipher in the PERFORMANCE, STANDARD, '
        'BALANCED, PQ_STRONG and MAXIMUM profiles.',
    securityNotes:
        'Chunk AAD binds the file id, chunk index and final-chunk '
        'flag, so reordering, truncation and cross-file substitution fail '
        'authentication. Production and runtime available.',
    aliases: <String>['aes-gcm', 'aes256gcm'],
  ),
  _CatalogEntry(
    name: 'PBKDF2-SHA256 (pbkdf2-sha256)',
    category: _CatalogCategory.kdf,
    family: 'Key derivation',
    wireId: '0x0302',
    description:
        'Production KDF with 256-bit classical security; catalog '
        'alias pbkdf2, implemented and runtime available.',
    keySize: 'No key size in catalog (KDF; derives the 32-byte master key).',
    use:
        'The web key hierarchy derives the master key with PBKDF2-SHA256 '
        '(210,000 iterations, 16-byte salt).',
    securityNotes:
        'WebCrypto exposes PBKDF2 without a WASM dependency. '
        'Argon2id is stronger against GPU cracking and is the WASM target; '
        'the Python core already supports Argon2id profiles.',
    aliases: <String>['pbkdf2'],
  ),
  _CatalogEntry(
    name: 'Argon2id (argon2id)',
    category: _CatalogCategory.kdf,
    family: 'Key derivation',
    wireId: '0x0301',
    description:
        'Production KDF with 256-bit classical security; catalog '
        'alias argon2, implemented and runtime available.',
    keySize: 'No key size in catalog (KDF; 256-bit classical security).',
    use:
        'KDF binding for all six adaptive profiles in the export '
        '(PERFORMANCE through MAXIMUM); Python core profiles support Argon2id.',
    securityNotes:
        'Stronger against GPU cracking. The browser portal uses '
        'PBKDF2-SHA256 today because WebCrypto exposes it; browser Argon2id '
        'is listed as future work.',
    aliases: <String>['argon2'],
  ),
  _CatalogEntry(
    name: 'SHA-256 (sha256)',
    category: _CatalogCategory.hash,
    family: 'Hash',
    wireId: '0x0201',
    description:
        'Production hash with 256-bit classical security; aliases '
        'sha-256 and sha2-256, implemented and runtime available.',
    keySize: 'No key size (hash function); 256-bit classical security.',
    use:
        'Hash binding for the STANDARD and BALANCED profiles. The manifest '
        'stores the SHA-256 of the plaintext, and share bundles verify it '
        'after decryption.',
    securityNotes:
        'SHA-1 is legacy and verification-only; MD5 and MD4 are '
        'forbidden in the catalog and must be rejected by the engine.',
    aliases: <String>['sha-256', 'sha2-256'],
  ),
  _CatalogEntry(
    name: 'HMAC-SHA256 (hmac-sha256)',
    category: _CatalogCategory.hash,
    family: 'Hash',
    wireId: '0x020b',
    description:
        'Hash-family primitive with alias hmac and 256-bit '
        'classical security; status production.',
    keySize: 'No key size in catalog; 256-bit classical security.',
    use:
        'Catalogued for algorithm discovery; it is not part of the portal’s '
        'current WebCrypto encryption flow.',
    securityNotes:
        'The catalog marks it production but not implemented and '
        'runtime unavailable. Do not assume it is usable until an '
        'implementation is available.',
    aliases: <String>['hmac'],
  ),
  _CatalogEntry(
    name: 'CVW1 container',
    category: _CatalogCategory.container,
    family: 'Container format',
    wireId: '—',
    status: 'Browser format',
    description:
        'JSON container with magic CVW1 and version 1: file id, '
        'creation time, profile, compression, chunk size and per-chunk IVs '
        'with ciphertext.',
    keySize:
        'Uses AES-256-GCM file keys (32 bytes; 12-byte nonce, 16-byte tag).',
    use:
        'The browser portal’s encrypted container. The encrypted manifest '
        'holds name, type, size, sha256, chunk count, profile and compression.',
    securityNotes:
        'AAD = "cryptavault:web:v1:" + fileId + ":" + chunkIndex + '
        '":" + isFinal. Reordering, truncation or cross-file substitution '
        'fails authentication.',
  ),
  _CatalogEntry(
    name: 'XChaCha20-Poly1305 (xchacha20-poly1305)',
    category: _CatalogCategory.symmetric,
    family: 'Symmetric AEAD',
    wireId: '0x0109',
    description:
        '24-byte nonce variant; requires a library exposing '
        'XChaCha20. Key 32 bytes, tag 16 bytes; 256-bit classical security.',
    keySize: '32-byte key · 24-byte nonce · 16-byte tag',
    use:
        'Catalogued symmetric AEAD. Current profiles use '
        'chacha20-poly1305 (STRONG) rather than this variant.',
    securityNotes:
        'Production status but not implemented and runtime '
        'unavailable in the catalog; not quantum resistant.',
  ),
  _CatalogEntry(
    name: 'ML-KEM-768 (ml-kem-768)',
    category: _CatalogCategory.pq,
    family: 'Key encapsulation · PQ',
    wireId: '0x0405',
    description:
        'Post-quantum KEM at NIST PQ level 3; aliases kyber, '
        'kyber768 and mlkem768. Implemented but requires oqs.',
    keySize: 'No key size in catalog; NIST PQ level 3.',
    use:
        'Post-quantum KEM catalogued for hybrid/PQ profiles. The MAXIMUM '
        'profile description names NIST ML-KEM/ML-DSA.',
    securityNotes:
        'Requires oqs (liboqs) and is marked runtime-unavailable '
        'until installed. Hybrid KEMs combine classical and PQ assumptions: '
        'an attacker must break both.',
    aliases: <String>['kyber', 'kyber768', 'mlkem768'],
  ),
  _CatalogEntry(
    name: 'ML-KEM-1024 (ml-kem-1024)',
    category: _CatalogCategory.pq,
    family: 'Key encapsulation · PQ',
    wireId: '0x0406',
    description:
        'Post-quantum KEM at NIST PQ level 5; aliases kyber1024 '
        'and mlkem1024. Implemented but requires oqs.',
    keySize: 'No key size in catalog; NIST PQ level 5.',
    use: 'Higher-level PQ KEM binding available to crypto-agile profiles.',
    securityNotes:
        'Requires oqs (liboqs) and is marked runtime-unavailable '
        'until installed; PQ entries fail closed rather than silently '
        'downgrading.',
    aliases: <String>['kyber1024', 'mlkem1024'],
  ),
];

class _CatalogBrowser extends StatefulWidget {
  const _CatalogBrowser();

  @override
  State<_CatalogBrowser> createState() => _CatalogBrowserState();
}

class _CatalogBrowserState extends State<_CatalogBrowser> {
  final TextEditingController _search = TextEditingController();
  _CatalogCategory _category = _CatalogCategory.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<_CatalogEntry> get _filtered {
    final term = _search.text.trim().toLowerCase();
    return _catalogEntries.where((entry) {
      if (_category != _CatalogCategory.all && entry.category != _category) {
        return false;
      }
      return entry.matches(term);
    }).toList();
  }

  String _categoryLabel(_CatalogCategory category) {
    switch (category) {
      case _CatalogCategory.all:
        return 'All';
      case _CatalogCategory.symmetric:
        return 'Symmetric';
      case _CatalogCategory.kdf:
        return 'KDF';
      case _CatalogCategory.hash:
        return 'Hash';
      case _CatalogCategory.container:
        return 'Container';
      case _CatalogCategory.pq:
        return 'PQ';
    }
  }

  IconData _categoryIcon(_CatalogCategory category) {
    switch (category) {
      case _CatalogCategory.symmetric:
        return Icons.lock_outline;
      case _CatalogCategory.kdf:
        return Icons.key_outlined;
      case _CatalogCategory.hash:
        return Icons.numbers;
      case _CatalogCategory.container:
        return Icons.layers_outlined;
      case _CatalogCategory.pq:
        return Icons.auto_awesome_outlined;
      case _CatalogCategory.all:
        return Icons.abc;
    }
  }

  void _showDetails(_CatalogEntry entry) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0F1523),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                entry.name,
                style: TextStyle(
                  color: const Color(0xFF00D4FF),
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${entry.family} · ${entry.status} · ${entry.wireId}',
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
              _detailRow('Description', entry.description),
              _detailRow('Key size / security level', entry.keySize),
              _detailRow('Use in CryptaVault', entry.use),
              _detailRow('Security notes', entry.securityNotes),
              if (entry.aliases.isNotEmpty)
                _detailRow('Aliases', entry.aliases.join(', ')),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final results = _filtered;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search by id, family, alias, or description',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      tooltip: 'Clear search',
                      onPressed: () {
                        _search.clear();
                        setState(() {});
                      },
                    ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(
            spacing: 6,
            runSpacing: 2,
            children: [
              for (final category in _CatalogCategory.values)
                ChoiceChip(
                  label: Text(_categoryLabel(category)),
                  selected: _category == category,
                  onSelected: (_) => setState(() => _category = category),
                  backgroundColor: Colors.white.withValues(alpha: 0.06),
                  selectedColor: const Color(0xFF00D4FF)
                      .withValues(alpha: 0.25),
                  side: const BorderSide(color: Colors.white24),
                  visualDensity: VisualDensity.compact,
                  labelStyle: TextStyle(
                    color: _category == category
                        ? Colors.white
                        : Colors.white70,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Text(
            'Showing ${results.length} of ${_catalogEntries.length} algorithms',
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
        ),
        Expanded(
          child: results.isEmpty
              ? const Center(
                  child: Text(
                    'No algorithms match this search.',
                    style: TextStyle(color: Colors.white54),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  itemCount: results.length,
                  itemBuilder: (context, index) {
                    final entry = results[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        onTap: () => _showDetails(entry),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                _categoryIcon(entry.category),
                                color: const Color(0xFF00D4FF),
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      entry.name,
                                      maxLines: 2,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${entry.family} · ${entry.status} · ${entry.wireId}',
                                      style: const TextStyle(
                                        color: Color(0xFF00D4FF),
                                        fontSize: 11,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      entry.description,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white60,
                                        fontSize: 12,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right,
                                color: Colors.white38,
                              ),
                            ],
                          ),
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

Widget _detailRow(String label, String value) {
  return Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 10,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(color: Colors.white70, height: 1.4)),
      ],
    ),
  );
}
