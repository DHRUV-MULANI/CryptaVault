# CryptaVault

**AI-assisted adaptive hybrid cryptographic storage with a strict client-side zero-knowledge boundary.**

CryptaVault encrypts files and metadata in the client, selects cryptographic primitives from a versioned catalog, and stores only ciphertext, wrapped keys, sealed manifests, and non-identifying policy records. The current dynamic deployment is a React + Vite web client, FastAPI coordination API, Neon Postgres metadata store, S3-compatible ciphertext storage with a local fallback, a Typer CLI, and a Flutter mobile/desktop client that all share the same API and wire format.

- Public app: [https://cryptavault.dhruvmulani.com](https://cryptavault.dhruvmulani.com)
- Local app: [http://127.0.0.1:3000](http://127.0.0.1:3000)
- API docs: `http://127.0.0.1:8000/docs`
- Canonical installation guide: [docs/install.md](docs/install.md)

> The GitHub Pages workflow can publish static SPA assets, but the dynamic application needs a reachable FastAPI instance. The reproducible deployment uses one origin with a same-origin `/api` proxy; GitHub Pages cannot host the API, database, or storage bucket.

[![Tests](https://img.shields.io/badge/tests-165%20passing-brightgreen.svg)](packages/core/tests)
[![License](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)
[![API](https://img.shields.io/badge/API-FastAPI%202.0.0-009688.svg)](packages/api)
[![Web](https://img.shields.io/badge/web-React%20%2B%20Vite-646CFF.svg)](packages/web)
[![Flutter](https://img.shields.io/badge/mobile-Flutter-02569B.svg)](packages/mobile)

---

## Quick install

For a complete installation, including `.env`, systemd services, Cloudflare tunnel, Flutter, and `adb`, follow [docs/install.md](docs/install.md). The short version is:

```bash
git clone https://github.com/DHRUV-MULANI/CryptaVault.git
cd CryptaVault

uv venv .venv --python 3.11
uv pip install --python .venv/bin/python \
  -e packages/core -e packages/api -e packages/cli \
  pytest hypothesis ruff black mypy httpx

npx -y pnpm@9.15.0 install
cp .env.example .env
chmod 600 .env
# Fill JWT_SECRET, STORAGE_SECRET, DATABASE_URL, and PUBLIC_SHARE_DOMAIN in .env

.venv/bin/uvicorn cryptavault_api.main:app --host 127.0.0.1 --port 8000
npx -y pnpm@9.15.0 --filter @cryptavault/web dev --host 0.0.0.0 --port 3000
```

Open `http://127.0.0.1:3000`. Vite proxies `/api`, `/health`, and `/ready` to the API, so `VITE_API_URL` is normally unset. For LAN access use `http://<host-ip>:3000`. For the app, use the public HTTPS URL or a reachable LAN address under **Settings → Connection**.

See [docs/demo.md](docs/demo.md) for seeded demo accounts and a guided walkthrough.

---

## How it works

```
Client boundary (plaintext and private keys never leave)
┌──────────────────────────────────────────────────────────────────────┐
│ CLI (Python)          Browser (React + WebCrypto)   Flutter (Dart)   │
│                                                                      │
│ passphrase ──► PBKDF2 ──► auth verifier + master key                 │
│ file ──► optional gzip ──► chunked AES-256-GCM ──► CVW1 container    │
│                    sealed manifest + wrapped key ─┘                  │
└──────────────────────────────┬───────────────────────────────────────┘
                               │ ciphertext + wrapped keys only
                               ▼
        FastAPI ──► Neon Postgres (users, workspaces, files, shares, policy)
                └─► S3-compatible storage (ciphertext objects)
```

1. **Authenticate locally.** The browser and remote CLI derive an auth verifier and a 256-bit master key from the passphrase with PBKDF2-SHA256 (210,000 iterations). Only the verifier is used for login; the master key stays in the client.
2. **Generate a per-file key.** Every file version gets a fresh 256-bit key. File names, hashes, and manifests are sealed separately with the master key under AAD bound to the file ID.
3. **Choose a profile.** Six profiles control chunk size, catalog primitives, KDF cost, compression, post-quantum readiness, and multi-layer policy. `BALANCED` is the default.
4. **Encrypt before storage.** The web client, CLI, and Flutter app produce compatible `CVW1` containers: gzip-optional payload, chunked AES-256-GCM, and a plaintext SHA-256 integrity hash.
5. **Persist only ciphertext.** The database stores users, workspaces, roles, quotas, file/version metadata, wrapped keys, shares, and policy flags. S3 receives ciphertext objects only.
6. **Fail closed.** A tampered chunk, wrong key, reordered container, expired/revoked share, or hash mismatch aborts decryption before plaintext is released.

The Python core additionally supports the full `CVV2` pipeline with catalog-selected algorithms, Merkle roots, signatures, and post-quantum operations. The dynamic web/remote path uses the portable browser-compatible `CVW1` subset so files are interoperable across web, CLI, and mobile.

---

## Six security profiles

| Profile | Slider | Core AEAD | Hash | KDF (Argon2id) | Chunk | Post-quantum | Multi-layer |
|---|---|---:|---|---:|---:|---|---|
| `PERFORMANCE` | 0–20 | AES-256-GCM | BLAKE3 | 32 MiB / t=2 | 4 MiB | No | No |
| `STANDARD` | 20–40 | AES-256-GCM | SHA-256 | 48 MiB / t=3 | 4 MiB | No | No |
| `BALANCED` | 40–60 | AES-256-GCM | SHA-256 | 64 MiB / t=3 | 4 MiB | Hybrid readiness | No |
| `STRONG` | 60–80 | ChaCha20-Poly1305 | BLAKE3 | 64 MiB / t=4 | 8 MiB | Yes | No |
| `PQ_STRONG` | 80–90 | AES-256-GCM | SHA3-512 | 96 MiB / t=5 | 8 MiB | Yes | No |
| `MAXIMUM` | 90–100 | AES-256-GCM cascade | SHA3-512 | 128 MiB / t=5 | 16 MiB | Yes | Yes |

The dynamic path mirrors profile names and chunk sizes but uses PBKDF2 at the vault level, gzip for optional compression, and AES-256-GCM for container chunks. See [docs/crypto_catalog.md](docs/crypto_catalog.md) for the 88-algorithm catalog.

---

## Features

| Area | What is implemented | Documentation |
|---|---|---|
| Dynamic auth | Local accounts, hashed client-derived verifier, JWT sessions, auto-lock | [docs/api.md](docs/api.md) |
| Workspaces | Owner/editor/viewer/admin roles, members, quotas, per-workspace storage target | [docs/api.md](docs/api.md) |
| Encrypted vault | Chunked client-side upload, immutable versions, rename, trash/restore, permanent delete | [docs/portal.md](docs/portal.md) |
| Secure sharing | Expiry/use limits/revocation, optional password, 8-digit PIN, recipient email, QR, native share sheet, regenerate, received-share inbox | [docs/portal.md](docs/portal.md) |
| Live dashboard | User/admin aggregates, storage mix, quota, recent files, activity counters | [docs/portal.md](docs/portal.md) |
| Admin console | Role/quota/suspension controls, feature flags, storage health tests, system health | [docs/api.md](docs/api.md) |
| Remote CLI | Login/register, workspaces, upload/download, versions, trash, shares, share decryption | [docs/cli.md](docs/cli.md) |
| Flutter app | Android/iOS/Linux/Web client with the same zero-knowledge crypto, vault, shares/QR/PIN, status and admin | [packages/mobile/README.md](packages/mobile/README.md) |
| Storage | S3-compatible target with local fallback, target health checks, config-ready cloud connectors | [docs/api.md](docs/api.md) |
| Adaptive profiles | Six profiles, slider resolution, persisted active profile, profile API | [docs/crypto_catalog.md](docs/crypto_catalog.md) |
| Crypto catalog | Versioned catalog, lifecycle gates, 88 algorithms, wire IDs, implemented/runtime flags | [docs/crypto_catalog.md](docs/crypto_catalog.md) |
| Core pipeline | Compression, chunked AEAD, Merkle integrity, signatures, `CVV2` framing, legacy `CVV1` read path | [docs/container_format.md](docs/container_format.md) |
| AI advisory | Offline knowledge base and explain/advise commands with data minimization | [docs/cli.md](docs/cli.md) |
| Integrity and shredding | Merkle proofs, detached signatures, DoD-style multi-pass overwrite | [docs/cli.md](docs/cli.md) |
| Zero-knowledge model | Boundaries, threat model, what the server can and cannot see, limitations | [docs/security_model.md](docs/security_model.md) |

---

## Web app and sharing

1. Sign in or register. The derivation and vault unlock happen locally.
2. **Dashboard** shows quota, storage mix, workspace totals, and decrypted recent files.
3. **Vault** uploads encrypted files, creates versions, and manages trash/restore/permanent delete.
4. **Share** creates a link with expiry, maximum uses, optional password, optional recipient email, and an auto-assigned or custom 8-digit PIN.
5. **Shares** lists owned shares and **Shared with me**. The owner can copy the link, show a client-generated QR code, use the native share sheet on mobile, change the PIN, regenerate the link, or revoke it.
6. A logged-in user whose email matches `recipient_email` bypasses the PIN. Everyone else must supply the PIN and any share password.
7. **Workspaces**, **Admin**, **Settings**, **Status**, **Catalog**, and **Academy** provide governance, diagnostics, and reference material.

Generated links have this shape:

```text
https://cryptavault.dhruvmulani.com/#/s/<token>?k=<key>&n=<name>&t=<mime>&s=<size>&h=<sha256>
```

`k`, `n`, `t`, `s`, and `h` are after `#`, so browsers never send them to the API. The server stores only a hash of the PIN/password policy and enforces access; it cannot decrypt the file. Locally saved share capabilities let a recipient reopen received shares with the exact original filename and key.

---

## Remote CLI quickstart

```bash
# Login and inspect the session
.venv/bin/cryptavault remote auth login --email demo@cryptavault.dev
.venv/bin/cryptavault remote auth whoami

# Workspaces
.venv/bin/cryptavault remote workspace list
.venv/bin/cryptavault remote workspace create "Thesis evidence"
.venv/bin/cryptavault remote workspace use "Thesis evidence"
.venv/bin/cryptavault remote workspace members

# Encrypt/upload, list, and round-trip
.venv/bin/cryptavault remote files upload report.pdf --profile BALANCED
.venv/bin/cryptavault remote files list
.venv/bin/cryptavault remote files download FILE_ID --output restored.pdf

# Versions and trash
.venv/bin/cryptavault remote files upload report.pdf --version-of FILE_ID
.venv/bin/cryptavault remote files versions FILE_ID
.venv/bin/cryptavault remote files restore FILE_ID 1
.venv/bin/cryptavault remote files trash FILE_ID
.venv/bin/cryptavault remote files untrash FILE_ID

# Shares
.venv/bin/cryptavault remote files share FILE_ID --ttl 24 --max-uses 5
.venv/bin/cryptavault remote shares list
.venv/bin/cryptavault remote shares decrypt 'https://cryptavault.dhruvmulani.com/#/s/...'
.venv/bin/cryptavault remote shares revoke TOKEN
```

Use `CRYPTAVAULT_SESSION=/path/to/session.json` to isolate a session and `CRYPTAVAULT_API_URL` to target another API. The original offline toolkit remains available (`cryptavault status`, `keygen`, `pipeline-encrypt`, `sign`, `merkle`, `shred`, `teach`, `ai advise`); see [docs/cli.md](docs/cli.md).

---

## Flutter app

`packages/mobile` is a complete Flutter client for Android, iOS, Linux, and Web. It uses the same `CVW1` container format and PBKDF2/AES-GCM contracts as the web client.

On this machine Flutter is installed at `~/.local/share/rd-flutter` and permanently added to `PATH`, so `flutter` works in new shells. Build and install with:

```bash
cd packages/mobile
flutter analyze
flutter test
flutter build apk --release
adb -s <device-serial> install -r build/app/outputs/flutter-apk/app-release.apk
```

The app defaults to `https://cryptavault.dhruvmulani.com`; change it under **Settings → Connection** for a local or LAN API. Tokens are held in `flutter_secure_storage`; plaintext and keys never leave the device. See [packages/mobile/README.md](packages/mobile/README.md) for features and deep-link details.

---

## Testing and verification

```bash
# Python
.venv/bin/pytest -q --hypothesis-seed=0
.venv/bin/ruff check .
.venv/bin/black --check .
.venv/bin/mypy packages/core/cryptavault packages/api/cryptavault_api packages/cli/cryptavault_cli

# Web
npx -y pnpm@9.15.0 --filter @cryptavault/web run typecheck
npx -y pnpm@9.15.0 --filter @cryptavault/web run build

# Flutter
cd packages/mobile
flutter analyze
flutter test
flutter build apk --release
```

Current checks: 165 Python tests pass, ruff/mypy are clean for the dynamic packages, the web client typechecks and builds, and the Flutter app analyzes cleanly with 11 passing tests including live-API interop. Post-quantum core tests require native `liboqs` and fail closed when it is unavailable.

Manual verification has covered a physical Android device, web/CLI/API round-trips with SHA-256 comparison, vault search/folder/trash flows, status diagnostics, crypto self-test, public and local URLs, multi-user recipient inbox, QR and native share sheet, PIN change/regenerate/revocation, exact decrypted filenames, and share links whose key metadata stays in the URL fragment.

---

## Project layout

```text
packages/
├── core/    # catalog, adaptive engine, crypto, pipeline, keys, integrity, storage, sharing
├── api/     # FastAPI auth, workspaces, files, shares, storage, dashboard, admin
├── cli/     # Typer offline toolkit + `cryptavault remote` API client
├── web/     # React + Vite zero-knowledge dynamic client
├── mobile/  # Flutter Android/iOS/Linux/Web zero-knowledge client
├── admin/   # separate governance console scaffold
└── wasm/    # WebAssembly binding scaffold
docs/        # install, demo, portal, CLI, deployment, catalog, container, security, API references
scripts/     # catalog export and utility scripts
.github/     # CI and GitHub Pages deployment workflows
```

---

## Security and limitations

- Plaintext, passphrases, master keys, and raw file keys never leave the client boundary. The API and storage receive ciphertext, wrapped keys, sealed manifests, and non-identifying metadata only.
- The server enforces share expiry, use limits, revocation, PIN/password policy, workspace roles, quotas, and account status. It cannot decrypt file contents or names.
- Share links are capability URLs: anyone with the complete link and any required PIN/password can decrypt while the share is valid. Revocation and expiry stop future downloads, but a recipient who already decrypted a file keeps that plaintext.
- Generated link capabilities are stored locally on the creating device, not in a decryptable server record. A recipient's locally saved share capability preserves the exact filename and key for reopening.
- Dynamic clients buffer each file in memory. The core pipeline is chunked but not yet fully bounded-memory streaming.
- Cloud connectors are config-ready but not operational without OAuth applications and credentials.
- Workspace membership shares metadata and policy, not a shared vault key. Decrypting another member's uploads requires the same master key.
- Passphrase rotation is not implemented for dynamic accounts.
- Post-quantum operations require native `liboqs`; without it they fail closed.
- This is a research and final-year project deployment, not an audited production cryptographic product.

Full details: [docs/security_model.md](docs/security_model.md).

---

## Documentation

- [Easy installation](docs/install.md)
- [Development environment setup](docs/setup.md)
- [End-to-end demo runbook](docs/demo.md)
- [Full documentation](docs/FULL_DOCUMENTATION.md)
- [Technical report](docs/REPORT.md)
- [Presentation deck](docs/CryptaVault_Dynamic_Stack.pptx)
- [Web portal guide](docs/portal.md)
- [API reference](docs/api.md)
- [CLI reference](docs/cli.md)
- [Deployment guide](docs/deployment.md)
- [Crypto catalog and profiles](docs/crypto_catalog.md)
- [Container formats](docs/container_format.md)
- [Security model](docs/security_model.md)
- [Architecture](ARCHITECTURE.md)
- [Software requirements](SRS.md)
- [Changelog](CHANGELOG.md)

## License

MIT — see [LICENSE](LICENSE).
