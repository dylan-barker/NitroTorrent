/// Input validation shared by the add-torrent UI and the engine adapter.
library;

/// Returns an error message for an invalid magnet link, or null when valid.
///
/// Requires a `magnet:` URI with an `xt` parameter holding a BitTorrent v1
/// (`urn:btih:`) or v2 (`urn:btmh:`) hash.
String? magnetLinkValidationError(String input) {
  final link = input.trim();
  if (link.isEmpty) {
    return 'Paste a magnet link to add.';
  }
  if (link.codeUnits.any((unit) => unit <= 0x20)) {
    return 'That magnet link contains spaces. Paste the full link without '
        'spaces.';
  }

  final uri = Uri.tryParse(link);
  if (uri == null || uri.scheme.toLowerCase() != 'magnet') {
    return 'That doesn’t look like a magnet link. It should start with '
        'magnet:?.';
  }

  final hasHash = (uri.queryParametersAll['xt'] ?? const <String>[]).any(
    _isTorrentUriHash,
  );
  if (!hasHash) {
    return 'That magnet link is missing a torrent hash '
        '(xt=urn:btih or xt=urn:btmh).';
  }
  return null;
}

bool _isTorrentUriHash(String value) {
  final normalized = value.trim().toLowerCase();
  const prefixes = <String>['urn:btih:', 'urn:btmh:'];
  for (final prefix in prefixes) {
    if (normalized.startsWith(prefix) &&
        normalized.substring(prefix.length).trim().isNotEmpty) {
      return true;
    }
  }
  return false;
}

/// Returns an error message for an invalid .torrent path, or null when valid.
///
/// Existence and torrent contents are checked by the engine when it adds the
/// file; the picker limits selection to `.torrent` files.
String? torrentFileValidationError(String? path) {
  final trimmed = path?.trim() ?? '';
  if (trimmed.isEmpty) {
    return 'Choose a .torrent file.';
  }
  if (!trimmed.toLowerCase().endsWith('.torrent')) {
    return 'Choose a file ending in .torrent.';
  }
  return null;
}
