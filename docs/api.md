# API Reference

The FastAPI backend coordinates local accounts, workspaces, encrypted file versions, capability shares, storage targets, dashboards, and governance. It never receives plaintext, passphrases, master keys, raw file keys, or decrypted share keys.

- Same-origin base in web builds: `/api`
- Direct development base: `http://127.0.0.1:8000`
- Interactive schema: `/docs`, `/redoc`, `/openapi.json`

## Run

```bash
uv pip install --python .venv/bin/python -e packages/core -e packages/api
PYTHONPATH=packages/api:packages/core \
  .venv/bin/uvicorn cryptavault_api.main:app --host 127.0.0.1 --port 8000
```

The API loads the repository-root `.env` explicitly. See [install.md](install.md) and [deployment.md](deployment.md).

## Configuration

| Environment variable | Purpose |
|---|---|
| `DATABASE_URL` | Postgres/Neon URL; empty uses local SQLite fallback |
| `JWT_SECRET` | Access-token signing secret |
| `STORAGE_SECRET` | Storage-token signing secret; defaults to `JWT_SECRET` |
| `PUBLIC_SHARE_DOMAIN` / legacy `CUSTOM_SHARE_DOMAIN` | Origin used in share links and QR codes |
| `CRYPTAVAULT_CORS_ORIGINS` | Comma-separated extra allowed origins |
| `CRYPTAVAULT_STORAGE_DEFAULT` | `s3` (default) or `local` |
| `CRYPTAVAULT_LOCAL_STORAGE` | Local ciphertext directory |
| `S3_ENDPOINT`, `S3_BUCKET`, `S3_REGION`, `S3_ACCESS_KEY`, `S3_SECRET_KEY`, `S3_FORCE_PATH_STYLE` | S3-compatible storage target |
| `CRYPTAVAULT_SEED_DEMO` | Seed demo users when the database is empty |
| `CRYPTAVAULT_TOKEN_MINUTES` | Access-token lifetime in minutes |
| `CRYPTAVAULT_RATE_LIMIT_RPM`, `CRYPTAVAULT_RATE_LIMIT_AUTH_RPM` | Rate limits |
| `REDIS_URL` | Optional shared rate-limit backend |
| `SUPABASE_*` | Legacy integration placeholders; not used by the current dynamic app |

Default CORS origins include localhost ports 3000/3001/5173 and `https://dhruv-mulani.github.io`. Same-origin proxying needs no extra entry.

## Authentication

The client derives an auth verifier and master key locally from the passphrase. The server stores a hash of the verifier plus salts/KDF parameters and the sealed vault check; it cannot derive the master key. Login returns a JWT used as:

```http
Authorization: Bearer <jwt>
```

| Method | Path | Auth | Description |
|---|---|---|---|
| POST | `/api/auth/prelogin` | No | Return the account's `auth_salt_b64` and `kdf_iterations` without revealing account existence |
| POST | `/api/auth/register` | No | Create account, personal workspace, and vault bootstrap |
| POST | `/api/auth/login` | No | Exchange client-derived verifier for JWT and vault bootstrap |
| GET | `/api/auth/me` | Bearer | Current user, vault bootstrap, workspaces |
| PATCH | `/api/auth/me` | Bearer | Update display name/default profile |
| POST | `/api/auth/logout` | No | Client-side logout symmetry endpoint |

## Health

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/health` | No | Liveness, version, zero-knowledge boundary marker |
| GET | `/ready` | No | Database and storage readiness |

```bash
curl -fsS http://127.0.0.1:8000/health
curl -fsS http://127.0.0.1:8000/ready
```

## Users and encrypted manifests

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/api/users/me` | Bearer | Profile, quota, used bytes, default profile |
| PATCH | `/api/users/me` | Bearer | Safe profile fields only |
| GET | `/api/users/me/manifest` | Bearer | Retrieve encrypted manifest envelope |
| PUT | `/api/users/me/manifest` | Bearer | Store encrypted manifest envelope |

Manifest bodies contain ciphertext, nonce, hash, and counts. The server cannot read names, folders, or keys.

## Workspaces

| Method | Path | Auth | Description |
|---|---|---|---|
| GET/POST | `/api/workspaces` | Bearer | List or create workspaces |
| GET/PATCH/DELETE | `/api/workspaces/{workspace_id}` | Bearer | Inspect, rename, or delete a workspace |
| GET/POST | `/api/workspaces/{workspace_id}/members` | Bearer | List or add members |
| PATCH/DELETE | `/api/workspaces/{workspace_id}/members/{user_id}` | Bearer | Change role or remove member |

Roles are `owner`, `admin`, `editor`, and `viewer`. Membership shares metadata and policy, not a common vault key.

## Files and versions

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/api/workspaces/{workspace_id}/files` | Bearer | List active files |
| GET | `/api/workspaces/{workspace_id}/trash` | Bearer | List trashed files |
| POST | `/api/workspaces/{workspace_id}/files/upload` | Bearer | Upload encrypted `CVW1` container plus sealed metadata/wrapped key |
| GET | `/api/files/{file_id}` | Bearer | File metadata |
| GET | `/api/files/{file_id}/versions` | Bearer | Immutable version list |
| GET | `/api/files/{file_id}/download` | Bearer | Download ciphertext |
| PATCH | `/api/files/{file_id}` | Bearer | Rename by re-sealing metadata |
| POST | `/api/files/{file_id}/restore/{version}` | Bearer | Promote a prior version |
| POST | `/api/files/{file_id}/untrash` | Bearer | Restore a trashed file |
| DELETE | `/api/files/{file_id}` | Bearer | Move to trash |
| DELETE | `/api/files/{file_id}/permanent` | Bearer | Delete all versions and ciphertext |

## Shares

| Method | Path | Auth | Description |
|---|---|---|---|
| POST | `/api/shares` | Bearer | Create a share with expiry/uses/password/PIN/recipient email |
| GET | `/api/shares` | Bearer | Shares owned by caller |
| GET | `/api/shares/received` | Bearer | Shares addressed to caller's email |
| GET | `/api/shares/{token}` | No | Public share policy metadata |
| POST | `/api/shares/{token}/download` | Policy | Download ciphertext after PIN/password/recipient checks |
| PATCH | `/api/shares/{token}/pin` | Bearer | Change the 8-digit PIN |
| POST | `/api/shares/{token}/regenerate` | Bearer | Rotate token/PIN and invalidate the old link |
| DELETE | `/api/shares/{token}` | Bearer | Revoke the share |
| GET | `/api/shares/{token}/qr` | No | PNG QR for the basic public share URL (legacy; clients generate full-link QRs locally) |

The server stores a hash of the share PIN/password policy. The raw share key and original filename/MIME/size/hash are placed in the URL fragment by the client and never sent to the API:

```text
https://cryptavault.dhruvmulani.com/#/s/<token>?k=<key>&n=<name>&t=<mime>&s=<size>&h=<sha256>
```

A logged-in user whose email matches `recipient_email` bypasses PIN entry. Other users must supply PIN and password when configured. Revoked/expired shares return `410`; consumed one-time shares are rejected.

## Storage and dashboard

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/api/storage/targets` | Bearer | List enabled targets |
| POST/PATCH/DELETE | `/api/storage/targets...` | Admin/Bearer | Manage targets |
| POST | `/api/storage/targets/{name}/test` | Bearer | Health test |
| GET | `/api/storage/health` | Bearer | Target health summary |
| GET | `/api/dashboard` | Bearer | Live user dashboard data |
| GET | `/api/dashboard/admin` | Admin | Aggregate governance data |

## Crypto catalog, metrics, AI, and admin

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/api/crypto/catalog`, `/api/crypto/catalog/{id}`, `/api/crypto/profiles` | No | Catalog and profile metadata |
| GET | `/api/metrics/benchmark`, `/api/metrics/security-badge`, `/api/metrics/stream` | No | Benchmarks, profile badge, telemetry stream |
| POST | `/api/ai/recommend`, `/api/ai/chat`; GET `/api/ai/concepts` | No | Offline rule-based advisory |
| GET/PATCH | `/api/admin/users...` | Admin | User governance |
| POST | `/api/admin/impersonate/{user_id}` | Admin | Audited scoped administration |
| GET/PUT | `/api/admin/flags...` | Admin | Feature flags |
| GET | `/api/admin/health` | Admin | Health summary |

The advisory layer is offline and rule-based. Never send file contents, plaintext, keys, or secrets to advisory endpoints.

## Middleware and errors

- Default limits: 240 requests/minute and 60 auth requests/minute.
- CORS allows configured origins with credentials; rate limiting is in-memory unless `REDIS_URL` is set.
- `400` invalid request, `401` missing/expired token, `403` forbidden, `404` not found, `410` revoked/expired share, `422` validation failure, `500` configuration/server failure.
- Cryptographic verification failures are client-visible and must not be retried as transient errors.

## Zero-knowledge checklist for API changes

1. Does the endpoint receive plaintext, a passphrase, a master key, or a raw file key? Reject the design.
2. Does it log request bodies that could contain secrets? Redact them.
3. Is authorization based on the authenticated subject rather than a client-supplied ID?
4. Is ciphertext preserved byte-for-byte?
5. Does it fail closed on malformed envelopes, hashes, signatures, expiry, and use limits?
