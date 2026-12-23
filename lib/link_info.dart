import 'dart:convert';

import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;
import 'package:lessons_tracker/database.dart';

class LinkInfo {
  const LinkInfo({required this.type, this.title, this.imageUrl});

  final ResourceType type;
  final String? title;
  final String? imageUrl;
}

/// Returns null when the URL isn't one it handles.
typedef _Resolver = Future<LinkInfo?> Function(Uri url, http.Client client);

/// Tried in order, first result wins. To support a new site, write a resolver
/// and add it above [_webPage], which accepts anything.
// TODO: instead of one-by-one resolvers, use map of host -> resolver, so we don't have to try every resolver for every URL.
const _resolvers = <_Resolver>[_youtube, _book, _doi, _webPage];

const requestHeaders = {'User-Agent': 'LessonsTracker/1.0'};

Future<LinkInfo?> detectLink(Uri url) async {
  final client = http.Client();
  try {
    for (final resolve in _resolvers) {
      try {
        final info = await resolve(
          url,
          client,
        ).timeout(const Duration(seconds: 8));
        if (info != null) return info;
      } catch (_) {
        // Detection is best effort: try the next resolver.
      }
    }
    return null;
  } finally {
    client.close();
  }
}

Future<Map<String, dynamic>?> _getJson(http.Client client, Uri url) async {
  final response = await client.get(url, headers: requestHeaders);
  if (response.statusCode != 200) return null;
  return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
}

Future<LinkInfo?> _youtube(Uri url, http.Client client) async {
  final host = url.host.replaceFirst(RegExp(r'^(www|m)\.'), '');
  if (host != 'youtube.com' && host != 'youtu.be') return null;

  final json = await _getJson(
    client,
    Uri.https('www.youtube.com', '/oembed', {
      'url': url.toString(),
      'format': 'json',
    }),
  );
  if (json == null) return null;

  return LinkInfo(
    type: ResourceType.video,
    title: json['title'] as String?,
    imageUrl: json['thumbnail_url'] as String?,
  );
}

/// Any URL with an ISBN in its path, such as Open Library or Amazon print books.
Future<LinkInfo?> _book(Uri url, http.Client client) async {
  final isbn = RegExp(r'/(?:isbn|dp|gp/product)/(\d{13}|\d{9}[\dXx])(?:/|$)')
      .firstMatch(url.path)
      ?.group(1);
  if (isbn == null) return null;

  final json = await _getJson(
    client,
    Uri.https('openlibrary.org', '/isbn/$isbn.json'),
  );
  if (json == null) return null;

  return LinkInfo(
    type: ResourceType.book,
    title: json['title'] as String?,
    imageUrl: 'https://covers.openlibrary.org/b/isbn/$isbn-L.jpg?default=false',
  );
}

Future<LinkInfo?> _doi(Uri url, http.Client client) async {
  if (url.host != 'doi.org' && url.host != 'dx.doi.org') return null;

  final json = await _getJson(
    client,
    Uri.https('api.crossref.org', '/works${url.path}'),
  );
  if (json == null) return null;

  final work = json['message'] as Map<String, dynamic>;
  final isBook = (work['type'] as String? ?? '').startsWith('book');

  return LinkInfo(
    type: isBook ? ResourceType.book : ResourceType.paper,
    title: (work['title'] as List?)?.firstOrNull as String?,
  );
}

/// Fallback: Open Graph and citation tags, which most sites provide.
Future<LinkInfo?> _webPage(Uri url, http.Client client) async {
  // The arXiv PDF has no metadata, but its abstract page does.
  if (url.host.endsWith('arxiv.org') && url.path.startsWith('/pdf/')) {
    url = url.replace(
      path: url.path.replaceFirst('/pdf/', '/abs/').replaceFirst('.pdf', ''),
    );
  }

  final response = await client.send(
    http.Request('GET', url)..headers.addAll(requestHeaders),
  );
  if (response.statusCode != 200) return null;

  final contentType = response.headers['content-type'] ?? '';
  if (contentType.contains('pdf')) {
    return LinkInfo(
      type: ResourceType.paper,
      title: url.pathSegments.lastOrNull,
    );
  }
  if (!contentType.contains('html')) return null;

  final page = html.parse(
    utf8.decode(await response.stream.toBytes(), allowMalformed: true),
  );

  String? meta(String name) {
    final content = page
        .querySelector('meta[property="$name"], meta[name="$name"]')
        ?.attributes['content']
        ?.trim();
    return content == null || content.isEmpty ? null : content;
  }

  final paperTitle = meta('citation_title');
  final openGraphType = meta('og:type') ?? '';
  final image = meta('og:image') ?? meta('twitter:image');

  return LinkInfo(
    type: paperTitle != null
        ? ResourceType.paper
        : openGraphType.startsWith('video')
        ? ResourceType.video
        : openGraphType.contains('book')
        ? ResourceType.book
        : ResourceType.link,
    title:
        paperTitle ??
        meta('og:title') ??
        page.querySelector('title')?.text.trim(),
    imageUrl: image == null ? null : url.resolve(image).toString(),
  );
}
