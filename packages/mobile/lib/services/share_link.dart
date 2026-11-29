import '../models/types.dart';

/// Public origin used when a share URL was generated against a local dev server.
/// Share URLs are capabilities: the decryption key and file metadata live in the
/// fragment so they are never sent to the API or any other server.
const String kPublicShareOrigin = 'https://cryptavault.dhruvmulani.com';

const Set<String> _clientMetadataKeys = {'k', 'n', 't', 's', 'h'};

class ServerShareLink {
  final String token;
  final String? keyB64Url;
  final String? name;
  final String? type;
  final int? size;
  final String? hash;

  const ServerShareLink({
    required this.token,
    this.keyB64Url,
    this.name,
    this.type,
    this.size,
    this.hash,
  });
}

/// Rewrites localhost/loopback share URLs to the public share origin.
/// The token path and fragment are preserved; server query parameters (if any)
/// are left untouched. Client metadata is added later in the fragment only.
String normalizeShareUrl(String shareUrl) {
  final text = shareUrl.trim();
  if (text.isEmpty) return '$kPublicShareOrigin/#/s/';
  final uri = Uri.tryParse(text);
  if (uri == null) return text;
  final host = uri.host.toLowerCase();
  if (host != 'localhost' && host != '127.0.0.1') return text;
  return Uri.parse(kPublicShareOrigin)
      .replace(
        path: uri.path,
        query: uri.query.isEmpty ? null : uri.query,
        fragment: uri.fragment.isEmpty ? null : uri.fragment,
      )
      .toString();
}

String _fragmentPath(String fragment) {
  final index = fragment.indexOf('?');
  return index < 0 ? fragment : fragment.substring(0, index);
}

Map<String, String> _fragmentParams(String fragment) {
  final index = fragment.indexOf('?');
  if (index < 0) return <String, String>{};
  return Uri.splitQueryString(fragment.substring(index + 1));
}

/// Builds the full share link. Every client-only value (k, n, t, s, h) is placed
/// after `#`; the fragment is not transmitted in HTTP requests.
String buildShareLink(
  String shareUrl, {
  String? keyB64Url,
  String? name,
  String? type,
  int? size,
  String? hash,
}) {
  final uri =
      Uri.tryParse(normalizeShareUrl(shareUrl)) ??
      Uri.parse(kPublicShareOrigin);
  final params = <String, String>{};
  _fragmentParams(uri.fragment).forEach((key, value) {
    if (!_clientMetadataKeys.contains(key)) params[key] = value;
  });
  if (keyB64Url != null && keyB64Url.isNotEmpty) params['k'] = keyB64Url;
  if (name != null && name.isNotEmpty) params['n'] = name;
  if (type != null && type.isNotEmpty) params['t'] = type;
  if (size != null && size > 0) params['s'] = '$size';
  if (hash != null && hash.isNotEmpty) params['h'] = hash;

  final encoded = Uri(queryParameters: params).query;
  final path = _fragmentPath(uri.fragment);
  final fragment = encoded.isEmpty
      ? path
      : path.isEmpty
      ? encoded
      : '$path?$encoded';
  // An empty fragment still serialises as a trailing '#' in Dart, which would
  // turn the API's "#/s/<token>" route into "##/s/<token>". removeFragment()
  // drops it entirely so exactly one '#' separates the route from the key.
  final base = uri.removeFragment().toString();
  return '$base#$fragment';
}

String buildServerShareLink(String shareUrl, String keyB64Url, FileMeta meta) {
  return buildShareLink(
    shareUrl,
    keyB64Url: keyB64Url,
    name: meta.name,
    type: meta.type,
    size: meta.size,
    hash: meta.hash,
  );
}

ServerShareLink parseServerShareLink(String raw) {
  final text = raw.trim();
  final uri = Uri.tryParse(text);

  if (uri != null &&
      (uri.fragment.startsWith('/s/') || uri.pathSegments.contains('s'))) {
    late final String token;
    late final Map<String, String> params;

    if (uri.fragment.startsWith('/s/')) {
      final path = _fragmentPath(uri.fragment);
      token = path.split('/').last;
      params = _fragmentParams(uri.fragment);
    } else {
      final index = uri.pathSegments.indexOf('s');
      if (index + 1 >= uri.pathSegments.length) {
        return ServerShareLink(token: text);
      }
      token = uri.pathSegments[index + 1];
      // Fragment values win so client metadata stays authoritative even if an
      // older link also carried it in the query string.
      params = <String, String>{
        ...uri.queryParameters,
        ..._fragmentParams(uri.fragment),
      };
    }

    return ServerShareLink(
      token: token,
      keyB64Url: params['k'],
      name: params['n'],
      type: params['t'],
      size: int.tryParse(params['s'] ?? ''),
      hash: params['h'],
    );
  }

  return ServerShareLink(token: text);
}

String safeShareFileName(String name) {
  final cleaned = name.replaceAll(RegExp(r'[\\/\u0000-\u001f]'), '_').trim();
  return cleaned.isEmpty ? 'cryptavault-shared' : cleaned;
}
