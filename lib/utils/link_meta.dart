import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// What a link preview shows: the page's Open Graph / `<title>` metadata.
class LinkMeta {
  const LinkMeta({
    required this.url,
    this.title,
    this.description,
    this.image,
    this.siteName,
  });

  final String url;
  final String? title;
  final String? description;
  final String? image;
  final String? siteName;

  bool get isEmpty => title == null && description == null && image == null;
}

/// Fetches the metadata of [url] on a background isolate.
///
/// Downloading and scanning a page took tens of milliseconds on the UI
/// isolate (flutter_link_previewer parses the whole HTML document there),
/// which showed up as stutter while scrolling the feed.
Future<LinkMeta?> fetchLinkMeta(String url, {required String userAgent}) =>
    Isolate.run(() => _fetch(url, userAgent));

/// Only the start of the page is read: the metadata is in `<head>`.
const int _maxBytes = 512 * 1024;

Future<LinkMeta?> _fetch(String url, String userAgent) async {
  final client = http.Client();
  try {
    final request = http.Request('GET', Uri.parse(url))
      ..headers['user-agent'] = userAgent
      ..headers['accept'] = 'text/html,application/xhtml+xml,image/*;q=0.8';
    final response =
        await client.send(request).timeout(const Duration(seconds: 8));
    if (response.statusCode >= 400) {
      return null;
    }
    final contentType = response.headers['content-type'] ?? '';
    if (contentType.startsWith('image/')) {
      return LinkMeta(url: url, image: url);
    }
    if (!contentType.contains('html')) {
      return null;
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk
        in response.stream.timeout(const Duration(seconds: 8))) {
      bytes.add(chunk);
      if (bytes.length >= _maxBytes) {
        break;
      }
    }
    var html = utf8.decode(bytes.takeBytes(), allowMalformed: true);
    final headEnd = html.indexOf(RegExp(r'</head\s*>', caseSensitive: false));
    if (headEnd > 0) {
      html = html.substring(0, headEnd);
    }
    return _parse(url, html);
  } catch (_) {
    return null;
  } finally {
    client.close();
  }
}

final _metaTag = RegExp(r'<meta\b[^>]*>', caseSensitive: false);
final _attribute =
    RegExp(r'''([a-zA-Z_:][-a-zA-Z0-9_:.]*)\s*=\s*(?:"([^"]*)"|'([^']*)')''');
final _titleTag =
    RegExp(r'<title[^>]*>([\s\S]*?)</title>', caseSensitive: false);

LinkMeta? _parse(String url, String html) {
  final metas = <String, String>{};
  for (final tag in _metaTag.allMatches(html)) {
    String? key;
    String? content;
    for (final attribute in _attribute.allMatches(tag.group(0)!)) {
      final name = attribute.group(1)!.toLowerCase();
      final value = attribute.group(2) ?? attribute.group(3) ?? '';
      if (name == 'property' || name == 'name') {
        key = value.toLowerCase();
      } else if (name == 'content') {
        content = value;
      }
    }
    if (key != null && content != null && content.trim().isNotEmpty) {
      metas.putIfAbsent(key, () => _decodeEntities(content!.trim()));
    }
  }
  String? first(List<String> keys) {
    for (final key in keys) {
      final value = metas[key];
      if (value != null) return value;
    }
    return null;
  }

  var title = first(['og:title', 'twitter:title']);
  if (title == null) {
    final match = _titleTag.firstMatch(html);
    if (match != null) {
      final text = _decodeEntities(match.group(1)!.trim());
      if (text.isNotEmpty) title = text;
    }
  }
  var image = first(['og:image', 'og:image:url', 'twitter:image']);
  if (image != null) {
    try {
      image = Uri.parse(url).resolve(image).toString();
    } catch (_) {
      image = null;
    }
  }
  final meta = LinkMeta(
    url: url,
    title: title,
    description: first(['og:description', 'twitter:description', 'description']),
    image: image,
    siteName: first(['og:site_name']),
  );
  return meta.isEmpty ? null : meta;
}

final _entity = RegExp(r'&(#x[0-9a-fA-F]+|#[0-9]+|[a-zA-Z]+);');
const _namedEntities = {
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
  'nbsp': ' ',
};

String _decodeEntities(String text) => text.replaceAllMapped(_entity, (m) {
      final entity = m.group(1)!;
      try {
        if (entity.startsWith('#x')) {
          return String.fromCharCode(int.parse(entity.substring(2), radix: 16));
        }
        if (entity.startsWith('#')) {
          return String.fromCharCode(int.parse(entity.substring(1)));
        }
      } catch (_) {
        return m.group(0)!;
      }
      return _namedEntities[entity.toLowerCase()] ?? m.group(0)!;
    });
