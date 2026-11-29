# CryptaVault Development Environment Setup

For a copy-and-paste installation, including services and the Flutter app, use the canonical [installation guide](install.md). This page describes the local development loop. For commands, see [cli.md](cli.md); for portal usage see [portal.md](portal.md); for deployment see [deployment.md](deployment.md).

---

## 1. Prerequisites

- Linux, macOS, or Windows with WSL (tested on Arch Linux / Ryoku and Ubuntu 22.04+)
- Python 3.11 and `uv`
- Node.js 20+ with pnpm 9.15+ (`npx -y pnpm@9.15.0` works without a global install)
- Optional: Native `liboqs` for post-quantum core tests
- Optional: Flutter 3.47+/Dart 3.13+ and Android SDK for the mobile client

---

## 2. Python workspace

```bash
uv venv .venv --python 3.11
uv pip install --python .venv/bin/python \
  -e packages/core \
  -e packages/api \
  -e packages/cli \
  pytest hypothesis ruff black mypy httpx cmake ninja
```

Use `.venv/bin/python`, `.venv/bin/pytest`, and `.venv/bin/uvicorn` directly. The repository root is a uv workspace without a packaged root project, so `uv run`/`uv sync` can hit setuptools auto-discovery errors.

Optional post-quantum support:

```bash
uv pip install --python .venv/bin/python liboqs-python
.venv/bin/python -c "import oqs; print(oqs.get_enabled_kem_mechanisms()[:3])"
```

Without `liboqs`, post-quantum core operations fail closed with `OqsNotAvailableError`; the AES-GCM web/mobile path is unaffected.

---

## 3. Web workspace

```bash
npx -y pnpm@9.15.0 install
npx -y pnpm@9.15.0 run typecheck
npx -y pnpm@9.15.0 run build
npx -y pnpm@9.15.0 --filter @cryptavault/web dev --host 0.0.0.0 --port 3000
```

Open `http://127.0.0.1:3000`. The Vite server binds all interfaces and proxies `/api`, `/health`, and `/ready` to `127.0.0.1:8000`. `VITE_API_URL` is normally unset; use `VITE_PROXY_API_URL` if the API runs elsewhere.

For the GitHub Pages static build:

```bash
VITE_BASE=/CryptaVault/ npx -y pnpm@9.15.0 --filter @cryptavault/web build
```

The static build is not the dynamic deployment; it needs a reachable API for server-backed features.

---

## 4. Environment and database

```bash
cp .env.example .env
chmod 600 .env
```

Set at least `JWT_SECRET`, `STORAGE_SECRET`, and `PUBLIC_SHARE_DOMAIN`. The API loads the repository-root `.env` explicitly. `DATABASE_URL` should be a Postgres/Neon URL for durable data; leaving it empty selects a local SQLite fallback under `data/cryptavault.db`.

Schema creation and default storage targets are seeded at API startup. The current app uses local client-derived account verifiers; Supabase variables in the template are legacy integration placeholders.

---

## 5. Run the API

```bash
PYTHONPATH=packages/api:packages/core \
  .venv/bin/uvicorn cryptavault_api.main:app --host 127.0.0.1 --port 8000
```

Check `http://127.0.0.1:8000/docs`, `/health`, and `/ready`. Start the API before the web client so same-origin proxy calls succeed.

---

## 6. Flutter development

Flutter is permanently installed on this machine at `~/.local/share/rd-flutter` and exported from `~/.config/fish/conf.d/flutter.fish`, `~/.bashrc`, and `~/.profile`. On a fresh machine, follow the Flutter section of [install.md](install.md).

```bash
cd packages/mobile
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

The default server URL is `https://cryptavault.dhruvmulani.com`; change it in **Settings → Connection** for a local or LAN API. A phone cannot reach the host through `localhost`.

---

## 7. Tests

```bash
.venv/bin/pytest -q --hypothesis-seed=0
.venv/bin/ruff check .
.venv/bin/black --check .
.venv/bin/mypy packages/core/cryptavault packages/api/cryptavault_api packages/cli/cryptavault_cli

npx -y pnpm@9.15.0 --filter @cryptavault/web run typecheck
npx -y pnpm@9.15.0 --filter @cryptavault/web run build
```

The Flutter interop tests exercise the live API when it is running and skip the live portion cleanly otherwise. See [full documentation](FULL_DOCUMENTATION.md) for the complete verification list.
