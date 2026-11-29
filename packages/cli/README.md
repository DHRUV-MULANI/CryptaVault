# cryptavault-cli

Typer command-line client for CryptaVault. It provides both the offline cryptographic toolkit and the `cryptavault remote` API client that shares the `CVW1` format with the web and Flutter apps.

## Install

From the repository root:

```bash
uv venv .venv --python 3.11
uv pip install --python .venv/bin/python -e packages/core -e packages/cli
.venv/bin/cryptavault --help
```

## Remote client

```bash
.venv/bin/cryptavault remote auth login --email demo@cryptavault.dev
.venv/bin/cryptavault remote auth whoami
.venv/bin/cryptavault remote workspace list

.venv/bin/cryptavault remote files upload report.pdf --profile BALANCED
.venv/bin/cryptavault remote files list
.venv/bin/cryptavault remote files download FILE_ID --output restored.pdf

.venv/bin/cryptavault remote files share FILE_ID --ttl 24 --max-uses 5
.venv/bin/cryptavault remote shares list
.venv/bin/cryptavault remote shares decrypt 'https://cryptavault.dhruvmulani.com/#/s/...'
.venv/bin/cryptavault remote shares revoke TOKEN
```

`CRYPTAVAULT_API_URL` selects the API and `CRYPTAVAULT_SESSION` isolates a session file. Sessions contain the JWT and vault bootstrap, never the passphrase or master key.

## Offline toolkit

```bash
.venv/bin/cryptavault status
.venv/bin/cryptavault profiles
.venv/bin/cryptavault keygen --output vault.keystore --passphrase "..."
.venv/bin/cryptavault pipeline-encrypt document.pdf --output document.vault --profile MAXIMUM
.venv/bin/cryptavault pipeline-decrypt document.vault --output restored.pdf
.venv/bin/cryptavault sign release.tar.gz --output-sig release.sig
.venv/bin/cryptavault merkle --dir ./data
.venv/bin/cryptavault shred obsolete.db --passes 3
.venv/bin/cryptavault teach zero-knowledge
```

Post-quantum core commands require native `liboqs` and fail closed without it. See [docs/cli.md](../../docs/cli.md) and [docs/install.md](../../docs/install.md).
