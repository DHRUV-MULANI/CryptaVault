# cryptavault-api

FastAPI backend orchestrator and zero-knowledge storage coordinator for CryptaVault. It issues JWT sessions from client-derived auth verifiers and coordinates users, workspaces, encrypted file versions, shares, storage targets, dashboards, and admin policy. It never receives plaintext, passphrases, master keys, raw file keys, or decrypted share keys.

## Install and run

From the repository root:

```bash
uv venv .venv --python 3.11
uv pip install --python .venv/bin/python -e packages/core -e packages/api
cp .env.example .env
chmod 600 .env
# Fill DATABASE_URL, JWT_SECRET, STORAGE_SECRET, PUBLIC_SHARE_DOMAIN

PYTHONPATH=packages/api:packages/core \
  .venv/bin/uvicorn cryptavault_api.main:app --host 127.0.0.1 --port 8000
```

- OpenAPI: `http://127.0.0.1:8000/docs`
- Health: `/health`
- Readiness: `/ready`

The API loads the root `.env` explicitly, including under systemd. Schema creation and default `local`/`s3` storage targets are seeded at startup. See [install.md](../../docs/install.md), [deployment.md](../../docs/deployment.md), and [api.md](../../docs/api.md).

## Important environment

| Variable | Purpose |
|---|---|
| `DATABASE_URL` | Neon/Postgres URL; empty selects local SQLite fallback |
| `JWT_SECRET` / `STORAGE_SECRET` | Token signing secrets |
| `PUBLIC_SHARE_DOMAIN` | Origin embedded in share links and QR codes |
| `CRYPTAVAULT_STORAGE_DEFAULT` | `s3` (default) or `local` |
| `S3_ENDPOINT`, `S3_BUCKET`, `S3_ACCESS_KEY`, `S3_SECRET_KEY` | S3-compatible ciphertext target |
| `CRYPTAVAULT_SEED_DEMO` | Seeds demo users when DB is empty; set `false` publicly |

## Share policy

The API stores expiry, maximum uses, revocation, recipient email, and hashed PIN/password policy. Raw share keys and exact filenames live only in the URL fragment created by the client. A logged-in user matching `recipient_email` bypasses PIN entry; regenerating a share invalidates the old token.

For the complete endpoint list and zero-knowledge change checklist, read [docs/api.md](../../docs/api.md).
