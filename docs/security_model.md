# Security Model

This document states what CryptaVault protects, what it does not protect, and which controls are enforced by clients versus the dynamic API.

## Zero-knowledge boundary

The boundary is the client process:

- The Python CLI runs on the operator's machine.
- The browser portal runs in the user's tab.
- The Flutter app runs on the user's device.
- The FastAPI backend and every storage backend are outside the boundary.

Inside the boundary:

- Plaintext bytes.
- User passphrases.
- Derived master keys and per-file keys.
- Unwrapped share keys.
- Decrypted metadata and message bodies.

Outside the boundary, only the following may be stored or transmitted:

- Ciphertext and authentication tags.
- Encrypted manifests and encrypted message bodies.
- Wrapped keys.
- Non-identifying operational metadata such as timestamps, sizes, and opaque IDs required for coordination.

The dynamic browser and Flutter clients call the API for account/session coordination, encrypted uploads/downloads, workspace policy, and shares. Those calls contain ciphertext, wrapped keys, sealed manifests, and policy material only. Static-only preview builds can operate locally without the API but lack server-enforced sharing and accounts.

## Assets

| Asset | Protection |
|---|---|
| File contents | Per-file AEAD; per-file key wrapped by master key |
| File names, MIME types, hashes | Sealed manifest with AAD binding to file ID |
| Master key | Derived from passphrase; never persisted in plaintext |
| Vault verifier | Sealed known plaintext |
| Share contents | Self-contained ciphertext plus wrapped share key |
| Message bodies | Per-message AEAD; per-message key wrapped by master key |
| Keystore | Encrypted envelope plus BIP-39 recovery bundle |
| Audit events | Local IndexedDB record; API audit chain when enabled |

## Adversaries considered

### Storage or cloud provider

The provider sees ciphertext, container headers, encrypted manifests, wrapped keys, and any transport metadata. It cannot read file contents or file names without the client keys. A malicious provider can delete, replay, reorder, or withhold data; integrity checks detect modification and the client must handle unavailability.

### Network attacker

TLS protects transport to remote connectors and the API. A network attacker who captures ciphertext cannot decrypt it without the relevant key. A capability share URL contains the key in its fragment; anyone who obtains the full URL obtains the capability.

### Malicious or curious server operator

The API is designed to coordinate without receiving plaintext. Admin routes can manage users, flags, and audit records, but cannot derive user keys from stored material. A server operator can still observe request timing, sizes, account identity, and access patterns.

### Local device attacker

An attacker with code execution in the browser tab or CLI process can read keys and plaintext while the vault is unlocked. This model cannot defend against a compromised endpoint. Malicious browser extensions, injected scripts, or a compromised dependency are in scope for the attacker and out of scope for cryptographic protection.

### Offline attacker with stolen storage

An attacker with a copy of IndexedDB or an exported backup has ciphertext and wrapped keys. They must guess the passphrase. The browser uses PBKDF2-SHA256 with 210,000 iterations; the CLI uses Argon2id with profile-specific memory and time costs. A weak passphrase is the primary risk.

## Cryptographic choices

### Core engine

- Argon2id for passphrase-based key derivation with profile-specific memory, time, and parallelism.
- AES-256-GCM and ChaCha20-Poly1305 AEAD.
- Optional cascade AEAD for the `MAXIMUM` profile.
- BLAKE3, SHA-256, and SHA3-512 hashing.
- Merkle tree over serialized chunks.
- Ed25519 and hybrid post-quantum signature/KEM paths.
- Per-chunk AAD binding file ID, chunk index, and final marker.

### Browser portal

- PBKDF2-SHA256, 16-byte random auth/vault salts, 210,000 iterations, AES-256-GCM derived key.
- The client sends a base64 auth verifier derived from the passphrase; the server stores a hash of it plus salts/KDF parameters and a sealed vault check.
- Random 256-bit per-file key.
- AES-256-GCM per chunk with a 12-byte random IV and AAD binding file ID, index, and final marker.
- Optional gzip before encryption.
- Separate sealed manifest, wrapped key, thread, message, and share records.
- SHA-256 fingerprints for local diagnostics and share metadata.

PBKDF2 is used in the browser because Web Crypto exposes it universally. It is weaker against GPU/ASIC guessing than Argon2id. The portal therefore requires a passphrase of at least 10 characters, but this is a minimum, not a strength guarantee.

## What the server can see

When the API is enabled, the server may see:

- Account identity and session metadata.
- Encrypted manifests and ciphertext.
- File sizes, timestamps, and opaque identifiers.
- Share creation and consumption events.
- Audit events submitted by clients.
- Admin actions and feature flags.
- Request timing and rate-limit behavior.

The server may also see share PIN/password hashes and recipient email policy, but must never see plaintext, passphrases, master keys, raw file keys, or decrypted share keys. Any change that violates this boundary is a security defect, not a feature trade-off.

## Sharing model

A share is a capability. The raw share key and exact file metadata are in the URL fragment, which browsers never send to the API; the server stores only access-control policy such as expiry, use count, recipient email, and hash of the PIN/password:

- Possession of the complete link is the cryptographic capability.
- An 8-digit PIN, optional password, and recipient email are server-enforced gates. A logged-in user matching `recipient_email` bypasses PIN entry.
- Revoking a share stops future downloads; deleting only a locally saved link does not revoke the server share.
- Expiry, maximum uses, and revocation are enforced by the dynamic API. Static-only links have no such server enforcement.
- Regeneration rotates token and PIN and invalidates the old token.
- Recipients who already decrypted a file keep that plaintext; revocation is not retroactive.

Recipients should treat share links like passwords.

## Local persistence

The web client stores session/workspace/settings state and generated share capabilities in local storage, and legacy/local features use IndexedDB. The Flutter app stores tokens in `flutter_secure_storage` and share capabilities in app preferences. Practical consequences:

- Clearing site/app data removes saved share capabilities and the session; server-stored ciphertext remains until deleted through the API.
- Private browsing may discard local state.
- A share capability saved on one device is not automatically present on another; the full URL or QR code transfers it.
- Server-stored manifests and ciphertext are useless without the passphrase-derived master key.
- Export backups remain ciphertext; the passphrase is still required.

## Static hosting

GitHub Pages serves immutable build assets over HTTPS. Risks and mitigations:

- **Supply chain.** The build depends on npm packages and GitHub Actions. Pin and review dependencies; the workflow uses standard official actions.
- **Injected script.** A compromised build or hosting account could exfiltrate keys from an unlocked tab. The project does not claim protection against a compromised origin.
- **Caching.** Old assets may remain in caches; cryptographic format changes must remain backward compatible or explicitly migrate.
- **No server headers.** The static deployment cannot enforce custom CSP, HSTS, or cookie policy beyond what GitHub Pages provides. A custom domain or reverse proxy can add headers.

## Post-quantum caveats

- liboqs must be installed natively. Without it, PQ operations fail closed.
- Hybrid constructions combine classical and post-quantum components. The security claim is no weaker than the stronger component under the stated composition, not a proof of a new primitive.
- Parameters and mechanism names can change across liboqs versions. Container headers persist the chosen algorithm identity so a later environment can detect unsupported primitives.

## Non-goals

- Protection against a compromised endpoint.
- Deniable encryption.
- Protection against traffic analysis by a network observer.
- Server-enforced access control in the static portal.
- Audited production readiness.
- Metadata hiding from the storage provider in the core pipeline. Container headers are authenticated but not confidential.

## Reporting

Do not include real secrets, private keys, or user data in a report. Provide a minimal reproduction, affected version/commit, and the security property that failed.
