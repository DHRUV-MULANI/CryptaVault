# CryptaVault Installation

This is the canonical quick-install guide for the current dynamic stack. It covers the same code that runs at [https://cryptavault.dhruvmulani.com](https://cryptavault.dhruvmulani.com) and on localhost/LAN.

CryptaVault has four clients that share one API and wire format:

- Web: React + Vite at `http://127.0.0.1:3000`
- API: FastAPI at `http://127.0.0.1:8000`, proxied same-origin by Vite
- CLI: Typer commands from the Python environment
- Mobile/desktop: Flutter client in `packages/mobile`

The browser, CLI, and Flutter app perform encryption locally. The API and database receive ciphertext, wrapped keys, sealed manifests, and policy metadata only.

---

## 1. Prerequisites

Install these once:

| Requirement | Purpose |
|---|---|
| Git | Clone and update the repository |
| Python 3.11 and `uv` | Python packages, API, CLI, tests |
| Node.js 20+ | Web and admin packages |
| pnpm 9.15+ | Workspace installs (`npx -y pnpm@9.15.0` works without a global install) |
| Neon/Postgres URL | Durable metadata and auth records; SQLite is a local-only fallback |
| S3-compatible endpoint | Ciphertext storage; local filesystem is a fallback |
| Flutter 3.47+/Dart 3.13+ and Android SDK | Optional, for the Android app |
| `adb` | Optional, to install and test the APK |
| `cloudflared` | Optional, for the public Cloudflare tunnel |

Native `liboqs` is optional. Without it, post-quantum core operations fail closed with `OqsNotAvailableError`; the normal AES-GCM web/mobile path is unaffected.

---

## 2. Clone and install dependencies

```bash
git clone https://github.com/DHRUV-MULANI/CryptaVault.git
cd CryptaVault

uv venv .venv --python 3.11
uv pip install --python .venv/bin/python \
  -e packages/core \
  -e packages/api \
  -e packages/cli \
  pytest hypothesis ruff black mypy httpx

npx -y pnpm@9.15.0 install
```

Use the virtualenv binaries (`.venv/bin/python`, `.venv/bin/uvicorn`, `.venv/bin/pytest`) rather than `uv run` or `uv sync`; the repository root is a workspace without a packaged root project.

---

## 3. Configure the environment

The API reads the repository-root `.env` explicitly, including when started by systemd. Create it from the tracked template:

```bash
cp .env.example .env
chmod 600 .env
openssl rand -hex 32    # paste into JWT_SECRET
openssl rand -hex 32    # paste into STORAGE_SECRET
```

Minimum local configuration:

```dotenv
CRYPTAVAULT_ENV=development
DATABASE_URL=
JWT_SECRET=<generated-32-byte-secret>
STORAGE_SECRET=<generated-32-byte-secret>
PUBLIC_SHARE_DOMAIN=http://127.0.0.1:3000
CRYPTAVAULT_SEED_DEMO=true
```

For the public deployment:

```dotenv
CRYPTAVAULT_ENV=production
DATABASE_URL=postgresql+psycopg://USER:PASSWORD@HOST:5432/cryptavault?sslmode=require
JWT_SECRET=<generated-32-byte-secret>
STORAGE_SECRET=<generated-32-byte-secret>
PUBLIC_SHARE_DOMAIN=https://cryptavault.dhruvmulani.com
CRYPTAVAULT_SEED_DEMO=false
```

Rules:

- `PUBLIC_SHARE_DOMAIN` must be the origin that serves the web client. Otherwise generated share links and QR codes point at the wrong host.
- If `DATABASE_URL` is empty, the API falls back to `data/cryptavault.db` (SQLite). Use Postgres/Neon for anything beyond a local demo.
- Schema creation and default storage-target seeding happen during API startup.
- The current app uses local accounts derived from a client-side verifier. Supabase variables are legacy integration placeholders and are not required.
- Never commit `.env`, tokens, private keys, or local databases.

---

## 4. Run locally

Terminal 1 — API:

```bash
.venv/bin/uvicorn cryptavault_api.main:app --host 127.0.0.1 --port 8000
# http://127.0.0.1:8000/docs
# http://127.0.0.1:8000/health
```

Terminal 2 — web client:

```bash
npx -y pnpm@9.15.0 --filter @cryptavault/web dev --host 0.0.0.0 --port 3000
# http://127.0.0.1:3000
```

Vite listens on `0.0.0.0:3000` and proxies `/api`, `/health`, and `/ready` to `127.0.0.1:8000`. Therefore:

- `VITE_API_URL` is normally unset and the browser calls same-origin `/api`.
- Use `VITE_PROXY_API_URL` only if the API is not on `127.0.0.1:8000`.
- Local access is `http://127.0.0.1:3000`; LAN access is `http://<host-ip>:3000`.
- The mobile app cannot use `localhost` for the host machine; set its server URL to the LAN IP or the public HTTPS domain under **Settings → Connection**.

If `CRYPTAVAULT_SEED_DEMO=true` and the database has no users, startup seeds demo accounts. See [demo.md](demo.md) for the seeded account list and the guided walkthrough. Set `CRYPTAVAULT_SEED_DEMO=false` on public deployments.

---

## 5. Auto-start with systemd

On the deployment host, three services run the API, web client, and public tunnel. Install the two local units first:

```bash
sudo tee /etc/systemd/system/cryptavault-api.service >/dev/null <<'EOF'
[Unit]
Description=CryptaVault API
After=network.target

[Service]
Type=simple
User=boss
WorkingDirectory=/home/boss/Documents/Collage/CryptaVault
Environment=PYTHONPATH=packages/api:packages/core
ExecStart=/home/boss/Documents/Collage/CryptaVault/.venv/bin/uvicorn cryptavault_api.main:app --host 127.0.0.1 --port 8000
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF

sudo tee /etc/systemd/system/cryptavault-web.service >/dev/null <<'EOF'
[Unit]
Description=CryptaVault Web
After=network.target cryptavault-api.service

[Service]
Type=simple
User=boss
WorkingDirectory=/home/boss/Documents/Collage/CryptaVault
ExecStart=/usr/bin/npx -y pnpm@9.15.0 --filter @cryptavault/web dev --host 0.0.0.0 --port 3000
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable --now cryptavault-api cryptavault-web
```

Adjust `User` and `WorkingDirectory` if the checkout lives elsewhere.

For public access, configure a Cloudflare tunnel hostname for `cryptavault.dhruvmulani.com` pointing to `http://localhost:3000`, store the token at `/etc/cloudflared/token` with root-only permissions, then enable the tunnel service:

```bash
sudo tee /etc/systemd/system/cloudflare-cryptavault.service >/dev/null <<'EOF'
[Unit]
Description=Cloudflare Tunnel - CryptaVault
After=network-online.target
Wants=network-online.target

[Service]
TimeoutStartSec=15
Type=notify
ExecStart=/usr/bin/cloudflared --no-autoupdate tunnel run --token-file /etc/cloudflared/token
Restart=on-failure
RestartSec=5s

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable --now cloudflare-cryptavault
```

Check everything:

```bash
systemctl status cryptavault-api cryptavault-web cloudflare-cryptavault --no-pager
curl -fsS http://127.0.0.1:8000/health
curl -fsS http://127.0.0.1:3000/
curl -fsS https://cryptavault.dhruvmulani.com/health
curl -fsS https://cryptavault.dhruvmulani.com/
```

Only one hostname is needed because the web client reaches the API through the Vite proxy.

---

## 6. Install the Flutter app

This machine keeps Flutter permanently at `~/.local/share/rd-flutter`. On a fresh machine:

```bash
FLUTTER_DIR="$HOME/.local/share/rd-flutter"
git clone https://github.com/flutter/flutter.git -b stable "$FLUTTER_DIR"

bash_line='export PATH="$HOME/.local/share/rd-flutter/bin:$PATH"'
fish_line='set -gx PATH $HOME/.local/share/rd-flutter/bin $PATH'
grep -qF "$bash_line" ~/.bashrc || echo "$bash_line" >> ~/.bashrc
grep -qF "$bash_line" ~/.profile || echo "$bash_line" >> ~/.profile
mkdir -p ~/.config/fish/conf.d
grep -qF "$fish_line" ~/.config/fish/conf.d/flutter.fish 2>/dev/null || echo "$fish_line" > ~/.config/fish/conf.d/flutter.fish

export PATH="$HOME/.local/share/rd-flutter/bin:$PATH"
flutter --version
flutter doctor
flutter doctor --android-licenses
```

Build and install the release APK:

```bash
cd packages/mobile
flutter pub get
flutter analyze
flutter test
flutter build apk --release

adb devices
adb -s <device-serial> install -r build/app/outputs/flutter-apk/app-release.apk
```

The app defaults to `https://cryptavault.dhruvmulani.com`. For local testing, open **Settings → Connection** and enter a URL the phone can actually reach, such as `http://192.168.1.10:3000`. Share links open through the Android deep link `com.cryptavault/deeplink`; no extra phone configuration is required.

---

## 7. Verify the installation

```bash
# API and web
curl -fsS http://127.0.0.1:8000/health
curl -fsS http://127.0.0.1:8000/ready
curl -fsS http://127.0.0.1:3000/

# Python
.venv/bin/pytest -q --hypothesis-seed=0
.venv/bin/ruff check .
.venv/bin/black --check .

# Web
npx -y pnpm@9.15.0 --filter @cryptavault/web run typecheck
npx -y pnpm@9.15.0 --filter @cryptavault/web run build

# Flutter
cd packages/mobile
flutter analyze
flutter test
flutter build apk --release
```

In the web app, open **Status** and run the crypto self-test. Upload a small file, download it, and compare hashes with `sha256sum`. Create a share and confirm the generated URL has one `#` and the pattern:

```text
https://cryptavault.dhruvmulani.com/#/s/<token>?k=<key>&n=<name>&t=<mime>&s=<size>&h=<sha256>
```

Everything after `#` stays in the client. It is never sent to the API. See [security_model.md](security_model.md) and [portal.md](portal.md) for the complete boundary and sharing explanation.
