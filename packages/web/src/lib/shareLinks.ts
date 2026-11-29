import type { ServerShareLocation } from './crypto';

const STORAGE_KEY = 'cryptavault_share_links_v1';
const MAX_LINKS = 200;

function readAll(): Record<string, string> {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) return {};
    const decoded = JSON.parse(raw) as unknown;
    if (!decoded || typeof decoded !== 'object' || Array.isArray(decoded)) {
      return {};
    }
    const out: Record<string, string> = {};
    for (const [token, link] of Object.entries(decoded)) {
      if (typeof link === 'string' && link) out[token] = link;
    }
    return out;
  } catch {
    return {};
  }
}

function writeAll(links: Record<string, string>): void {
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(links));
  } catch {
    // Private browsing or a full storage quota must not break sharing.
  }
}

export function parseShareLink(raw: string): ServerShareLocation | null {
  const text = raw.trim();
  if (!text) return null;
  try {
    const url = new URL(text, window.location.origin);
    const hash = url.hash.startsWith('#') ? url.hash.slice(1) : url.hash;
    const [path, query = ''] = hash.split('?');
    const match = path.match(/^\/s\/([^/]+)/);
    if (!match) return null;
    const params = new URLSearchParams(query);
    const sizeRaw = params.get('s');
    return {
      token: decodeURIComponent(match[1]),
      keyB64Url: params.get('k'),
      meta: {
        name: params.get('n') ?? undefined,
        type: params.get('t') ?? undefined,
        size: sizeRaw !== null && sizeRaw !== '' ? Number(sizeRaw) : undefined,
        hash: params.get('h') ?? undefined,
      },
    };
  } catch {
    return null;
  }
}

export function getStoredShareLink(token: string): string | null {
  if (!token) return null;
  return readAll()[token] ?? null;
}

export function storedShareLocation(token: string): ServerShareLocation | null {
  const link = getStoredShareLink(token);
  return link ? parseShareLink(link) : null;
}

export function rememberShareLink(raw: string): void {
  const parsed = parseShareLink(raw);
  if (!parsed?.keyB64Url || !parsed.token) return;
  const links = readAll();
  links[parsed.token] = raw.trim();
  const keys = Object.keys(links);
  while (keys.length > MAX_LINKS) {
    const oldest = keys.shift();
    if (oldest) delete links[oldest];
  }
  writeAll(links);
}
