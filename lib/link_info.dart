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

class _SiteRule {
  const _SiteRule({this.type, this.resolve});

  // A type hint for sites that are inherently a particular resource type.
  final ResourceType? type;

  // Optional handler for sites needing a special API or URL interpretation.
  final _Resolver? resolve;
}

const _siteRules = <String, _SiteRule>{
  'youtube.com': _SiteRule(type: ResourceType.video, resolve: _youtube),
  'youtu.be': _SiteRule(type: ResourceType.video, resolve: _youtube),
  'doi.org': _SiteRule(resolve: _doi),
  'dx.doi.org': _SiteRule(resolve: _doi),

  // Keep platform-specific book URL interpretation here, rather than
  // treating any URL with an ISBN-like path as a book.
  // 'openlibrary.org': _SiteRule(resolve: _openLibraryBook),
  'arxiv.org': _SiteRule(type: ResourceType.paper),

  // Add entries only for platforms requiring explicit handling:
  // 'vimeo.com': _SiteRule(type: ResourceType.video, resolve: _vimeo),
  // 'twitch.tv': _SiteRule(type: ResourceType.video),
};

// Use suffix-aware hostname lookup, so www.youtube.com and
//subdomain.arxiv.org match the registered domain,
// but youtube.com.example.org does not:
_SiteRule? _ruleForHost(String rawHost) {
  var host = rawHost.toLowerCase();

  while (true) {
    final rule = _siteRules[host];
    if (rule != null) return rule;

    final dot = host.indexOf('.');
    if (dot < 0) return null;
    host = host.substring(dot + 1);
  }
}

// Route to at most one site handler before falling back to generic page metadata

Future<LinkInfo?> detectLink(Uri url) async {
  if ((url.scheme != 'http' && url.scheme != 'https') || url.host.isEmpty) {
    return null;
  }
  final client = http.Client();
  try {
    final rule = _ruleForHost(url.host);
    final resolver = rule?.resolve;

    if (resolver != null) {
      try {
        final info = await resolver(
          url,
          client,
        ).timeout(const Duration(seconds: 8));
        if (info != null) return info;
      } catch (_) {
        // If the platform-specific lookup fails, try the page itself.
      }
    }

    try {
      return await _webPage(
        url,
        client,
        typeHint: rule?.type,
      ).timeout(const Duration(seconds: 8));
    } catch (_) {
      return null;
    }
  } finally {
    client.close();
  }
}

/// Tried in order, first result wins. To support a new site, write a resolver
/// and add it above [_webPage], which accepts anything.
// TODO: instead of one-by-one resolvers, use map of host -> resolver, so we don't have to try every resolver for every URL.
const _resolvers = <_Resolver>[_youtube, _book, _doi, _webPage];

const requestHeaders = {'User-Agent': 'LessonsTracker/1.0'};

// Future<LinkInfo?> detectLink(Uri url) async {
//   final client = http.Client();
//   try {
//     for (final resolve in _resolvers) {
//       try {
//         final info = await resolve(
//           url,
//           client,
//         ).timeout(const Duration(seconds: 8));
//         if (info != null) return info;
//       } catch (_) {
//         // Detection is best effort: try the next resolver.
//       }
//     }
//     return null;
//   } finally {
//     client.close();
//   }
// }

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
Future<LinkInfo?> _webPage(
  Uri url,
  http.Client client, {
  ResourceType? typeHint,
}) async {
  // arXiv PDF URLs usually have useful metadata on the abstract page.
  if (url.host.endsWith('arxiv.org') && url.path.startsWith('/pdf/')) {
    url = url.replace(
      path: url.path.replaceFirst('/pdf/', '/abs/').replaceFirst('.pdf', ''),
    );
  }

  final response = await client.send(
    http.Request('GET', url)..headers.addAll(requestHeaders),
  );

  if (response.statusCode != 200) {
    await response.stream.drain<void>();
    return null;
  }

  final contentType = (response.headers['content-type'] ?? '').toLowerCase();
  final pathLooksLikePdf = url.path.toLowerCase().endsWith('.pdf');

  if (contentType.contains('pdf') ||
      (pathLooksLikePdf && !contentType.contains('html'))) {
    await response.stream.drain<void>();

    final title = url.pathSegments.isEmpty
        ? null
        : url.pathSegments.last.trim();

    return LinkInfo(
      type: typeHint ?? ResourceType.paper,
      title: title == null || title.isEmpty ? null : title,
    );
  }

  if (contentType.startsWith('video/')) {
    await response.stream.drain<void>();

    final title = url.pathSegments.isEmpty
        ? null
        : url.pathSegments.last.trim();

    return LinkInfo(
      type: typeHint ?? ResourceType.video,
      title: title == null || title.isEmpty ? null : title,
    );
  }

  // Some servers omit Content-Type for HTML, so parse those responses too.
  if (contentType.isNotEmpty && !contentType.contains('html')) {
    await response.stream.drain<void>();
    return null;
  }

  final page = html.parse(
    utf8.decode(await response.stream.toBytes(), allowMalformed: true),
  );

  String? meta(String name) {
    final value = page
        .querySelector('meta[property="$name"], meta[name="$name"]')
        ?.attributes['content']
        ?.trim();

    return value == null || value.isEmpty ? null : value;
  }

  // Collect Schema.org @type values, including types inside @graph objects.
  final jsonLdTypes = <String>{};

  void addJsonLdType(dynamic value) {
    if (value is String) {
      final normalized = value.toLowerCase().split('/').last;
      if (normalized.isNotEmpty) jsonLdTypes.add(normalized);
    } else if (value is List) {
      for (final item in value) {
        addJsonLdType(item);
      }
    }
  }

  void visitJsonLd(dynamic value) {
    if (value is List) {
      for (final item in value) {
        visitJsonLd(item);
      }
    } else if (value is Map) {
      addJsonLdType(value['@type']);

      for (final nested in value.values) {
        if (nested is Map || nested is List) {
          visitJsonLd(nested);
        }
      }
    }
  }

  for (final script in page.querySelectorAll(
    'script[type="application/ld+json"]',
  )) {
    try {
      visitJsonLd(jsonDecode(script.text));
    } catch (_) {
      // Ignore malformed JSON-LD and continue with the other metadata.
    }
  }

  // oEmbed discovery lets any page advertising a JSON endpoint provide
  // its own title, thumbnail, and resource type.
  Map<String, dynamic>? oembed;
  final oembedHref = page
      .querySelector('link[rel~="alternate"][type="application/json+oembed"]')
      ?.attributes['href'];

  if (oembedHref != null && oembedHref.trim().isNotEmpty) {
    try {
      final endpoint = url.resolve(oembedHref.trim());

      if (endpoint.scheme == 'http' || endpoint.scheme == 'https') {
        oembed = await _getJson(
          client,
          endpoint,
        ).timeout(const Duration(seconds: 4));
      }
    } catch (_) {
      // oEmbed is optional; the page's own metadata may still be sufficient.
    }
  }

  final citationTitle = meta('citation_title');
  final citationPdfUrl = meta('citation_pdf_url');
  final openGraphType = (meta('og:type') ?? '').toLowerCase();
  final hasOpenGraphVideo =
      meta('og:video') != null || meta('og:video:url') != null;
  final oembedType = (oembed?['type'] as String?)?.toLowerCase();

  final isPaper =
      citationTitle != null ||
      citationPdfUrl != null ||
      jsonLdTypes.contains('scholarlyarticle');

  final isBook = openGraphType.contains('book') || jsonLdTypes.contains('book');

  final isVideo =
      openGraphType.startsWith('video') ||
      hasOpenGraphVideo ||
      jsonLdTypes.contains('videoobject') ||
      oembedType == 'video';

  final inferredType = isPaper
      ? ResourceType.paper
      : isBook
      ? ResourceType.book
      : isVideo
      ? ResourceType.video
      : ResourceType.link;

  String? nonEmptyString(dynamic value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  String? resolveHttpUrl(String? value) {
    if (value == null) return null;

    try {
      final resolved = url.resolve(value);
      if (resolved.scheme == 'http' || resolved.scheme == 'https') {
        return resolved.toString();
      }
    } catch (_) {
      // Ignore malformed image URLs.
    }

    return null;
  }

  final title =
      citationTitle ??
      nonEmptyString(oembed?['title']) ??
      meta('og:title') ??
      meta('twitter:title') ??
      nonEmptyString(page.querySelector('title')?.text);

  final imageUrl = resolveHttpUrl(
    meta('og:image') ??
        meta('twitter:image') ??
        nonEmptyString(oembed?['thumbnail_url']),
  );

  return LinkInfo(
    type: typeHint ?? inferredType,
    title: title,
    imageUrl: imageUrl,
  );
}
