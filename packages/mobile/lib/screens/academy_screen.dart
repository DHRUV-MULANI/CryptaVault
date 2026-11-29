import 'package:flutter/material.dart';

class AcademyScreen extends StatelessWidget {
  const AcademyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Academy'),
        backgroundColor: const Color(0xFF080B11),
      ),
      body: const _AcademyBrowser(),
    );
  }
}

class _LessonSection {
  const _LessonSection(this.heading, {this.body, this.code});

  final String heading;
  final String? body;
  final String? code;
}

class _Lesson {
  const _Lesson({
    required this.id,
    required this.label,
    required this.title,
    required this.summary,
    required this.icon,
    required this.sections,
  });

  final String id;
  final String label;
  final String title;
  final String summary;
  final IconData icon;
  final List<_LessonSection> sections;

  bool matches(String term) {
    if (term.isEmpty) return true;
    final parts = <String>[label, title, summary];
    for (final section in sections) {
      parts.add(section.heading);
      if (section.body != null) parts.add(section.body!);
      if (section.code != null) parts.add(section.code!);
    }
    return parts.join(' ').toLowerCase().contains(term);
  }
}

// Topic labels, summaries and lesson text mirror packages/web/src/pages/AcademyPage.tsx.
const List<_Lesson> _lessons = <_Lesson>[
  _Lesson(
    id: 'zk',
    label: 'Zero-knowledge',
    title: 'The zero-knowledge boundary',
    summary:
        'CryptaVault is designed so the server and storage backends only '
        'ever see ciphertext, encrypted manifests, wrapped keys, and '
        'non-identifying metadata.',
    icon: Icons.lock_outline,
    sections: <_LessonSection>[
      _LessonSection(
        'What never leaves the client',
        body:
            'Plaintext, passphrases, master keys, raw per-file keys, '
            'decrypted manifests, and share secrets stay inside the client '
            'boundary. The static portal is a pure client: it has no network '
            'calls for vault operations.',
      ),
      _LessonSection(
        'What is stored',
        body:
            'IndexedDB in this browser stores the vault salt, a sealed '
            'verifier, AES-GCM ciphertext chunks, keys wrapped by the master '
            'key, encrypted manifests, encrypted message bodies, and local '
            'audit events. None of these are usable without the passphrase.',
      ),
      _LessonSection(
        'Key hierarchy',
        code: '''
passphrase
  └─ PBKDF2-SHA256 (210,000 iterations, 16-byte salt)
       └─ master key (AES-256-GCM, non-extractable)
            ├─ wraps per-file key (32 random bytes)
            │    └─ encrypts chunked file payload
            ├─ wraps per-message key
            └─ seals manifests, contact labels, verifier

share passphrase (optional)
  └─ PBKDF2-SHA256 → share key
       └─ wraps the file key inside the share payload''',
      ),
      _LessonSection(
        'Threat model',
        body:
            'This protects data at rest in browser storage and in any '
            'backend that only stores ciphertext. It does not defend against '
            'a compromised endpoint, a malicious browser extension with page '
            'access, keyloggers, or an attacker who knows the passphrase. The '
            'static demo also cannot enforce remote revocation.',
      ),
    ],
  ),
  _Lesson(
    id: 'agility',
    label: 'Crypto agility',
    title: 'Crypto agility without silent downgrade',
    summary:
        'A stable catalog of 88 algorithms across 9 families, each with '
        'a wire ID, lifecycle status, security level, sizes, and runtime '
        'requirements.',
    icon: Icons.apps_outlined,
    sections: <_LessonSection>[
      _LessonSection(
        'Why a catalog',
        body:
            'Data encrypted years ago must remain decryptable while new '
            'data migrates to stronger primitives. Persisting a stable wire '
            'ID in the manifest lets the engine resolve the exact algorithm '
            'without guessing from names or key sizes.',
      ),
      _LessonSection(
        'Lifecycle gates',
        body:
            'Production algorithms are allowed by default. Experimental '
            'entries need an explicit policy flag. Legacy entries need '
            'opt-in. Forbidden entries such as MD5, MD4, and SIKE are '
            'catalogued for migration awareness but rejected by the engine. '
            'Missing runtimes fail closed.',
      ),
      _LessonSection(
        'Wire ID layout',
        code: '''
0x01xx  symmetric AEAD
0x02xx  hash
0x03xx  key derivation
0x04xx  key encapsulation
0x05xx  signatures
0x06xx  PAKE
0x07xx  secret sharing
0x08xx  randomness
0x09xx  quantum / experimental

example: 0x0101 = aes-256-gcm''',
      ),
      _LessonSection(
        'Adaptive profiles',
        body:
            'The six profiles map slider bands to concrete algorithms: '
            'PERFORMANCE, STANDARD, BALANCED, STRONG, PQ-STRONG, and MAXIMUM. '
            'Profiles are policy, not hardcoded branch logic; the resolver '
            'returns a full configuration that the pipeline consumes.',
      ),
    ],
  ),
  _Lesson(
    id: 'container',
    label: 'Container format',
    title: 'The encrypted container',
    summary:
        'The Python engine writes CVV2 headers with CVT1 trailers. The '
        'browser portal uses a JSON CVW1 container that mirrors the same '
        'chunked authenticated-encryption ideas.',
    icon: Icons.layers_outlined,
    sections: <_LessonSection>[
      _LessonSection(
        'Python container (CVV2)',
        body:
            'A deterministic JSON header carries the file id, algorithm '
            'bindings for symmetric/hash/signature/KEM/KDF, chunk size, and '
            'creation time. The header digest and Merkle root are signed. A '
            'CVT1 trailer records the chunk count, Merkle root, and '
            'signature. Legacy CVV1 files remain readable.',
      ),
      _LessonSection(
        'Browser container (CVW1)',
        body:
            'The portal stores a JSON container with per-chunk IVs and '
            'ciphertext. Every chunk is sealed with AES-256-GCM using AAD '
            'that binds the file id, chunk index, and final-chunk flag. '
            'Reordering, truncation, or cross-file substitution fails '
            'authentication.',
      ),
      _LessonSection(
        'Chunk AAD',
        code: '''
aad = "cryptavault:web:v1:" + fileId + ":" + chunkIndex + ":" + isFinal

sealed = AES-256-GCM(fileKey, chunk, aad)

manifest = AES-256-GCM(masterKey, {
  name, type, size, sha256, chunkCount, profile, compression
})''',
      ),
      _LessonSection(
        'Integrity layers',
        body:
            'Each chunk has its own GCM tag. The manifest stores the '
            'SHA-256 of the plaintext, and share bundles verify it after '
            'decryption. The Python path adds a Merkle root and signature '
            'over the header digest. No unauthenticated length field is '
            'trusted.',
      ),
    ],
  ),
  _Lesson(
    id: 'pq',
    label: 'PQ & cascades',
    title: 'Post-quantum defense and layered AEAD',
    summary:
        'Hybrid KEMs and signatures combine classical and post-quantum '
        'assumptions. The cascade module layers independent AEADs so both '
        'must fail for confidentiality to break.',
    icon: Icons.auto_awesome_outlined,
    sections: <_LessonSection>[
      _LessonSection(
        'Hybrid, not replacement',
        body:
            'Hybrid KEM and signature bindings combine a classical '
            'primitive with a PQ primitive. An attacker must break both. '
            'This avoids betting everything on a young PQ implementation '
            'while still addressing harvest-now-decrypt-later risk.',
      ),
      _LessonSection(
        'CascadeAEAD',
        body:
            'CascadeAEAD derives an independent key per layer with '
            'HKDF-SHA256, encrypts inner-to-outer, and verifies every tag on '
            'decryption. A tampered tag fails closed. Layers can be '
            'recombined through the catalog without rewriting the pipeline.',
      ),
      _LessonSection(
        'Runtime reality',
        body:
            'PQ entries that depend on liboqs are catalogued but marked '
            'runtime-unavailable until the dependency is installed. The '
            'portal shows this explicitly. The browser portal itself uses '
            'WebCrypto AES-GCM and PBKDF2 today; WASM PQ integration is a '
            'roadmap item.',
      ),
      _LessonSection(
        'What “parabolic” means',
        body:
            'There is no standard “parabolic cryptography.” The real '
            'adjacent families are hyperelliptic curves, pairings, and '
            'isogenies. Any non-standard scheme should be named precisely, '
            'marked experimental, and never presented as a production '
            'default.',
      ),
    ],
  ),
  _Lesson(
    id: 'sharing',
    label: 'Sharing',
    title: 'Capability links and bundles',
    summary:
        'A share is a second encryption boundary around the file key, '
        'so the recipient never needs your vault passphrase or account.',
    icon: Icons.share_outlined,
    sections: <_LessonSection>[
      _LessonSection(
        'How a share is built',
        body:
            'The portal loads the file key, generates a random share key '
            '(or derives one from a passphrase), and wraps the file key with '
            'it. The resulting payload carries the already-encrypted '
            'container plus the wrapped key. The recipient unwraps the file '
            'key, decrypts chunks, and verifies SHA-256 before saving.',
      ),
      _LessonSection(
        'Link vs passphrase',
        body:
            'A capability link carries the random share key in the URL '
            'fragment. Anyone with the full link can decrypt the shared '
            'copy. A passphrase share carries only ciphertext and a salt; '
            'the recipient needs both the link and the passphrase.',
      ),
      _LessonSection(
        'Limits of static sharing',
        body:
            'Self-contained links cannot be remotely revoked or expired '
            'without a server. The share records in this portal are local '
            'governance metadata. For enforceable revocation, use the API '
            'with authenticated share records and key rotation.',
      ),
      _LessonSection(
        'Large files',
        body:
            'URLs have practical size limits. The portal automatically '
            'recommends a downloadable .cvshare.json bundle when the encoded '
            'link is too large. The bundle is still ciphertext; without a '
            'passphrase it also carries the capability key.',
      ),
    ],
  ),
  _Lesson(
    id: 'byos',
    label: 'CLI & API',
    title: 'Install and operate the Python stack',
    summary:
        'The repository ships a core engine, FastAPI backend, CLI, and '
        'static portals. The Python packages can be installed locally with uv.',
    icon: Icons.terminal,
    sections: <_LessonSection>[
      _LessonSection(
        'Install the CLI',
        code: '''
cd CryptaVault
uv venv --python 3.11 .venv
source .venv/bin/activate
uv pip install -e packages/core -e packages/cli

cryptavault --help
cryptavault profile list
cryptavault encrypt ./secret.pdf --profile MAXIMUM''',
      ),
      _LessonSection(
        'Run the API',
        code: '''
uv pip install -e packages/api
uvicorn cryptavault_api.main:app --reload --port 8000

# catalog and profiles
curl http://localhost:8000/api/crypto/catalog
curl http://localhost:8000/api/crypto/profiles''',
      ),
      _LessonSection(
        'Backends',
        body:
            'Storage connectors include local, mock, Supabase, SFTP/FTPS, '
            'and cloud adapters. The static portal never calls them. '
            'Configure credentials only through environment variables; '
            'never commit secrets.',
      ),
      _LessonSection(
        'Tests',
        code: '''
pytest --hypothesis-seed=0
ruff check .
black --check .
mypy packages/core/cryptavault packages/api/cryptavault_api packages/cli/cryptavault_cli''',
      ),
    ],
  ),
  _Lesson(
    id: 'threat',
    label: 'Threat model',
    title: 'Threat model and honest limits',
    summary:
        'The portal is a serious client-side encryption demo, not an '
        'audited password manager. Know exactly what it does and does not '
        'protect.',
    icon: Icons.shield_outlined,
    sections: <_LessonSection>[
      _LessonSection(
        'Protected',
        body:
            'Data at rest in browser storage; ciphertext uploaded to a '
            'backend that only sees opaque bytes; accidental plaintext '
            'leakage through file names or manifests (they are encrypted); '
            'chunk reordering, truncation, and cross-file substitution '
            '(AAD + GCM); wrong passphrases (verifier + GCM failure).',
      ),
      _LessonSection(
        'Not protected',
        body:
            'A compromised device, malicious extension, keylogger, screen '
            'capture, or attacker who obtains the passphrase. The static '
            'demo does not protect against clearing site data or forgetting '
            'the passphrase. It does not provide remote revocation or '
            'multi-device sync.',
      ),
      _LessonSection(
        'Cryptographic choices',
        body:
            'PBKDF2-SHA256 is used because WebCrypto exposes it without a '
            'WASM dependency. Argon2id is stronger against GPU cracking and '
            'is the target for the WASM integration; the Python core already '
            'supports Argon2id profiles.',
      ),
      _LessonSection(
        'Roadmap, stated plainly',
        body:
            'Streaming compression without whole-file buffering, Argon2id '
            'in the browser, WASM PQ primitives, authenticated multi-device '
            'relay, enforceable share revocation, and a formal third-party '
            'audit remain future work. Documentation should never claim '
            'these are complete.',
      ),
    ],
  ),
];

class _AcademyBrowser extends StatefulWidget {
  const _AcademyBrowser();

  @override
  State<_AcademyBrowser> createState() => _AcademyBrowserState();
}

class _AcademyBrowserState extends State<_AcademyBrowser> {
  final TextEditingController _search = TextEditingController();
  String _category = 'All';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<String> get _categories {
    return <String>['All', ..._lessons.map((lesson) => lesson.label)];
  }

  List<_Lesson> get _filtered {
    final term = _search.text.trim().toLowerCase();
    return _lessons.where((lesson) {
      if (_category != 'All' && lesson.label != _category) return false;
      return lesson.matches(term);
    }).toList();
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
              hintText: 'Search academy topics',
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
              for (final category in _categories)
                ChoiceChip(
                  label: Text(category),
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
            '${results.length} lesson${results.length == 1 ? '' : 's'}',
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
        ),
        Expanded(
          child: results.isEmpty
              ? const Center(
                  child: Text(
                    'No lessons match this search.',
                    style: TextStyle(color: Colors.white54),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                  itemCount: results.length,
                  itemBuilder: (context, index) {
                    final lesson = results[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ExpansionTile(
                        key: ValueKey<String>(lesson.id),
                        leading: Icon(
                          lesson.icon,
                          color: const Color(0xFF00D4FF),
                        ),
                        title: Text(
                          lesson.label,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          lesson.title,
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 12,
                          ),
                        ),
                        childrenPadding: const EdgeInsets.fromLTRB(
                          16,
                          0,
                          16,
                          16,
                        ),
                        children: [
                          Text(
                            lesson.summary,
                            style: const TextStyle(
                              color: Colors.white70,
                              height: 1.4,
                            ),
                          ),
                          for (final section in lesson.sections)
                            Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    section.heading,
                                    style: const TextStyle(
                                      color: Color(0xFF00D4FF),
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                  if (section.body != null) ...[
                                    const SizedBox(height: 5),
                                    Text(
                                      section.body!,
                                      style: const TextStyle(
                                        color: Colors.white60,
                                        fontSize: 12,
                                        height: 1.45,
                                      ),
                                    ),
                                  ],
                                  if (section.code != null) ...[
                                    const SizedBox(height: 8),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF050811),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: Colors.white12,
                                        ),
                                      ),
                                      child: SingleChildScrollView(
                                        scrollDirection: Axis.horizontal,
                                        child: Text(
                                          section.code!,
                                          style: const TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 11,
                                            color: Color(0xFF00D4FF),
                                            height: 1.35,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
