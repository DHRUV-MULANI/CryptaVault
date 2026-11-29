# @cryptavault/web

Dynamic zero-knowledge web client for CryptaVault. React 18, Vite 6, Tailwind 3, and the Web Crypto API. All encryption and decryption happen in the browser; the API receives ciphertext, wrapped keys, sealed manifests, and policy only.

- Public: [https://cryptavault.dhruvmulani.com](https://cryptavault.dhruvmulani.com)
- Local: [http://127.0.0.1:3000](http://127.0.0.1:3000)

## Develop

```bash
npx -y pnpm@9.15.0 install
npx -y pnpm@9.15.0 --filter @cryptavault/web dev --host 0.0.0.0 --port 3000
```

Vite binds `0.0.0.0:3000` and proxies `/api`, `/health`, and `/ready` to `127.0.0.1:8000`. `VITE_API_URL` is normally unset so the browser uses same-origin `/api`. Set `VITE_PROXY_API_URL` only when the API is elsewhere.

## Build and check

```bash
npx -y pnpm@9.15.0 --filter @cryptavault/web run typecheck
npx -y pnpm@9.15.0 --filter @cryptavault/web run build
VITE_BASE=/CryptaVault/ npx -y pnpm@9.15.0 --filter @cryptavault/web build
```

Output: `dist/`. The separate GitHub Pages workflow publishes static SPA assets; the dynamic app still needs a reachable API. See [docs/deployment.md](../../docs/deployment.md).

## Structure

- `src/lib/crypto.ts` — WebCrypto primitives, chunked `CVW1` containers, sharing.
- `src/lib/api.ts` — same-origin API client.
- `src/lib/shareLinks.ts` — client-only share capabilities (`cryptavault_share_links_v1`).
- `src/lib/db.ts` — IndexedDB stores for local/legacy features.
- `src/pages/` — dashboard, vault, shares, share viewer, workspaces, catalog, academy, admin, settings, status.
- `src/generated/catalog.json` — catalog snapshot generated from the Python catalog.

Share links use `?k=&n=&t=&s=&h=` after `#`; those values are never sent to the API. Full user and security documentation: [docs/portal.md](../../docs/portal.md) and [docs/security_model.md](../../docs/security_model.md).
