# Deployment Guide

## Current deployment topology

The dynamic deployment uses one public origin:

```text
Browser / Flutter app
        │  https://cryptavault.dhruvmulani.com
        ▼
Cloudflare tunnel ──► Vite web server on 127.0.0.1:3000
                         │  same-origin /api, /health, /ready proxy
                         ▼
                   FastAPI on 127.0.0.1:8000
                         │
                         ├── Neon Postgres: users, workspaces, manifests, shares, policy
                         └── S3-compatible storage: ciphertext objects
```

Local and LAN access use the same Vite server directly:

- Local: `http://127.0.0.1:3000`
- LAN: `http://<host-ip>:3000`

Only one hostname is required because the web client does not call a separate API origin. See [install.md](install.md) for the complete service-unit templates and Flutter installation steps.

---

## Public deployment steps

1. Clone the repository and install Python/Node dependencies as in [install.md](install.md).
2. Copy `.env.example` to `.env`, set a durable `DATABASE_URL`, generate `JWT_SECRET` and `STORAGE_SECRET`, and set:

   ```dotenv
   CRYPTAVAULT_ENV=production
   PUBLIC_SHARE_DOMAIN=https://cryptavault.dhruvmulani.com
   CRYPTAVAULT_SEED_DEMO=false
   CRYPTAVAULT_STORAGE_DEFAULT=s3
   ```

3. Start the API and web services; enable them at boot:

   ```bash
   sudo systemctl enable --now cryptavault-api cryptavault-web
   ```

4. Configure a Cloudflare tunnel hostname `cryptavault.dhruvmulani.com` → `http://localhost:3000`, keep the token at `/etc/cloudflared/token` with root-only permissions, and enable `cloudflare-cryptavault`.

5. Verify:

   ```bash
   systemctl status cryptavault-api cryptavault-web cloudflare-cryptavault --no-pager
   curl -fsS https://cryptavault.dhruvmulani.com/health
   curl -fsS https://cryptavault.dhruvmulani.com/
   ```

`PUBLIC_SHARE_DOMAIN` must match the public origin. Otherwise share links and QR codes contain `localhost` and are unusable off the host.

---

## API environment variables

| Variable | Required | Purpose |
|---|---|---|
| `DATABASE_URL` | Production | Postgres/Neon URL; empty selects local SQLite fallback |
| `JWT_SECRET` | Production | Signs access tokens |
| `STORAGE_SECRET` | Recommended | Separates storage-token signing from JWT signing; defaults to `JWT_SECRET` |
| `PUBLIC_SHARE_DOMAIN` | Recommended | Origin placed into generated share links and QR codes |
| `CRYPTAVAULT_CORS_ORIGINS` | If another origin calls the API | Comma-separated extra allowed origins |
| `CRYPTAVAULT_STORAGE_DEFAULT` | No | `s3` (default) or `local` |
| `CRYPTAVAULT_LOCAL_STORAGE` | No | Local ciphertext path, default `./data/vault` |
| `S3_ENDPOINT`, `S3_BUCKET`, `S3_REGION`, `S3_ACCESS_KEY`, `S3_SECRET_KEY`, `S3_FORCE_PATH_STYLE` | For S3 | S3-compatible target configuration |
| `CRYPTAVAULT_SEED_DEMO` | No | Seeds demo users when the database is empty; default `true`, set `false` publicly |
| `CRYPTAVAULT_TOKEN_MINUTES` | No | Access-token lifetime, default `720` |
| `CRYPTAVAULT_RATE_LIMIT_RPM`, `CRYPTAVAULT_RATE_LIMIT_AUTH_RPM` | No | Default `240` and `60` requests/minute |
| `SUPABASE_*` | No | Legacy integration placeholders; not needed by the current app |

CORS defaults include localhost ports 3000/3001/5173 and `https://dhruv-mulani.github.io`. Same-origin deployment needs no extra CORS entry.

---

## Static GitHub Pages build

`.github/workflows/pages.yml` builds and publishes `packages/web/dist` on pushes to `main`. It is useful for static previews of the SPA, but it cannot host FastAPI, Postgres, or S3.

```bash
npx -y pnpm@9.15.0 install
VITE_BASE=/CryptaVault/ npx -y pnpm@9.15.0 --filter @cryptavault/web build
```

Use `VITE_BASE=/` for a root domain. Hash routing means no server-side rewrite is required.

---

## Storage deployment

The API seeds `local` and `s3` targets and selects `s3` by default. If S3 is unhealthy, file operations fall back to the enabled `local` target. Use [docs/api.md](api.md) for target-management endpoints and [docs/container_format.md](container_format.md) for the encrypted container format.

Cloud connectors (`GDRIVE_*`, `DROPBOX_*`, `ONEDRIVE_*`) are configuration-ready but not operational without OAuth applications and credentials.

---

## CI and release checklist

`.github/workflows/ci.yml` runs Python lint/type/tests and Node typecheck/build. Before a release:

1. `.venv/bin/pytest -q --hypothesis-seed=0`
2. `.venv/bin/ruff check .` and `.venv/bin/black --check .`
3. Web typecheck and build pass.
4. `flutter analyze`, `flutter test`, and `flutter build apk --release` pass.
5. No `.env`, token, local database, or ciphertext artifact is staged.
6. Documentation matches behavior.
7. Push to `main` and confirm the Pages workflow if static assets changed.
8. Open the public app and run **Status → self-test**.
9. Upload/download a small file and compare SHA-256 hashes.
10. Create a share, open it in a second browser or device, verify the exact filename, change/regenerate the PIN, and revoke it.

---

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Share links contain `localhost` | `PUBLIC_SHARE_DOMAIN` missing in the API environment | Set it in root `.env`, restart `cryptavault-api` |
| API calls fail from the public app | Tunnel down or API service stopped | Check `systemctl status` and `/health` |
| Blank page after deploy | Wrong `VITE_BASE` or stale cache | Rebuild with the correct base and hard-refresh |
| Mobile app cannot reach API | Phone used `localhost` | Use the LAN IP or public HTTPS URL in **Settings → Connection** |
| Public HTTPS works but local DNS does not | Local DNS override for the public domain | Use `127.0.0.1:3000` locally or `curl --resolve` for targeted tests |
| PQ tests fail with `OqsNotAvailableError` | Native `liboqs` unavailable | Install it or skip only PQ-specific tests; do not weaken assertions |
