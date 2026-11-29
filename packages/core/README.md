# cryptavault-core

Core cryptographic engine, adaptive profiles, catalog, pipeline, key management, integrity, and storage abstractions for CryptaVault.

## Install

```bash
uv venv .venv --python 3.11
uv pip install --python .venv/bin/python -e packages/core
.venv/bin/cryptavault status
.venv/bin/cryptavault profiles
```

Profiles span `PERFORMANCE` through `MAXIMUM` and select AEAD, hash, KDF cost, chunk size, compression, and post-quantum/multi-layer policy. The dynamic web/remote clients use the portable `CVW1` subset; the full core also supports `CVV2` framing, Merkle integrity, and signatures.

## Post-quantum note

Kyber/ML-KEM and Dilithium/ML-DSA paths require native `liboqs`. Without it, affected operations raise `OqsNotAvailableError` and fail closed. The browser/Flutter AES-GCM path does not need it.

```bash
uv pip install --python .venv/bin/python liboqs-python
.venv/bin/python -c "import oqs; print(oqs.get_enabled_kem_mechanisms()[:3])"
```

See [docs/crypto_catalog.md](../../docs/crypto_catalog.md), [docs/container_format.md](../../docs/container_format.md), and [docs/install.md](../../docs/install.md).
