import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:lessons_tracker/data/database.dart';
import 'package:lessons_tracker/services/link_info.dart'
    show requestHeaders, requestTimeout;

class ResourceCandidate {
  const ResourceCandidate({
    required this.title,
    required this.url,
    this.imageUrl,
  });
  final String title;
  final Uri url;
  final String? imageUrl;
}

class TitleSearchException implements Exception {
  const TitleSearchException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Routes directly to the provider for the selected resource type.
Future<List<ResourceCandidate>> searchResourcesByTitle({
  required String title,
  required ResourceType type,
  http.Client? client,
}) async {
  final query = title.trim();
  if (query.isEmpty) return [];

  final ownsClient = client == null;
  final httpClient = client ?? http.Client();

  try {
    switch (type) {
      case ResourceType.book:
        return await _searchOpenLibraryBooks(query, httpClient);
      case ResourceType.paper:
        return await _searchPapers(query, httpClient);
      default:
        throw TitleSearchException('Search not supported for type $type');
    }
  } finally {
    if (ownsClient) {
      httpClient.close();
    }
  }
}

/// Retained as an alternate provider; book searches currently use Open Library.
// ignore: unused_element
Future<List<ResourceCandidate>> _searchGoogleBooks(
  String title,
  http.Client client,
) async {
  final json = await _getJson(
    client,
    Uri.https('www.googleapis.com', '/books/v1/volumes', {
      'q': 'intitle:$title',
      'maxResults': '5',
      'printType': 'books',
    }),
  );

  final items = json['items'];
  if (items is! List) return [];

  final candidates = <ResourceCandidate>[];

  for (final rawItem in items) {
    final item = _asMap(rawItem);
    final volume = _asMap(item?['volumeInfo']);
    if (volume == null) continue;

    final candidateTitle = _string(volume['title']);
    if (candidateTitle == null) continue;

    final id = _string(item?['id']);
    final infoLink = _httpUri(_string(volume['infoLink']));
    final url =
        infoLink ??
        (id == null
            ? null
            : Uri.https('books.google.com', '/books', {'id': id}));
    if (url == null) continue;

    final imageLinks = _asMap(volume['imageLinks']);

    candidates.add(
      ResourceCandidate(
        title: candidateTitle,
        url: url,
        imageUrl: _httpUri(_string(imageLinks?['thumbnail']))?.toString(),
      ),
    );
  }

  return candidates;
}

Future<List<ResourceCandidate>> _searchOpenLibraryBooks(
  String title,
  http.Client client,
) async {
  final json = await _getJson(
    client,
    Uri.https('openlibrary.org', '/search.json', {
      'title': title,
      'limit': '5',
      'fields': 'key,title,cover_i',
    }),
  );

  final docs = json['docs'];
  if (docs is! List) return [];

  final candidates = <ResourceCandidate>[];

  for (final rawDoc in docs) {
    final doc = _asMap(rawDoc);
    if (doc == null) continue;

    final candidateTitle = _string(doc['title']);
    final key = _string(doc['key']);
    if (candidateTitle == null || key == null) continue;

    final path = key.startsWith('/') ? key : '/$key';
    if (!path.startsWith('/works/')) continue;

    final coverId = doc['cover_i'];
    final imageUrl = coverId == null
        ? null
        : Uri.https('covers.openlibrary.org', '/b/id/$coverId-L.jpg', {
            'default': 'false',
          }).toString();

    candidates.add(
      ResourceCandidate(
        title: candidateTitle,
        url: Uri.https('openlibrary.org', path),
        imageUrl: imageUrl,
      ),
    );
  }

  return candidates;
}

Future<List<ResourceCandidate>> _searchPapers(
  String title,
  http.Client client,
) async {
  final json = await _getJson(
    client,
    Uri.https('api.crossref.org', '/works', {
      'query.title': title,
      'rows': '5',
    }),
  );

  final message = _asMap(json['message']);
  final items = message?['items'];
  if (items is! List) return [];

  const paperTypes = {
    'journal-article',
    'proceedings-article',
    'posted-content',
    'report',
    'dissertation',
    'book-chapter',
  };

  final candidates = <ResourceCandidate>[];

  for (final rawItem in items) {
    final item = _asMap(rawItem);
    if (item == null) continue;

    final itemType = _string(item['type']);
    if (itemType != null && !paperTypes.contains(itemType)) continue;

    final titles = item['title'];
    final candidateTitle = titles is List && titles.isNotEmpty
        ? _string(titles.first)
        : null;
    final doi = _string(item['DOI']);

    if (candidateTitle == null || doi == null) continue;

    candidates.add(
      ResourceCandidate(
        title: candidateTitle,
        url: Uri.https('doi.org', '/$doi'),
      ),
    );
  }

  return candidates;
}

Future<Map<String, dynamic>> _getJson(http.Client client, Uri url) async {
  final response = await client
      .get(url, headers: requestHeaders)
      .timeout(requestTimeout);

  if (response.statusCode != 200) {
    throw TitleSearchException(
      'Search provider returned HTTP ${response.statusCode}.',
    );
  }

  final decoded = jsonDecode(utf8.decode(response.bodyBytes));
  final json = _asMap(decoded);

  if (json == null) {
    throw const TitleSearchException('Search provider returned invalid data.');
  }

  return json;
}

Map<String, dynamic>? _asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return null;
}

String? _string(dynamic value) {
  if (value is! String) return null;

  final result = value.trim();
  return result.isEmpty ? null : result;
}

Uri? _httpUri(String? value) {
  if (value == null) return null;

  final uri = Uri.tryParse(value);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
    return null;
  }

  return uri.scheme == 'http' ? uri.replace(scheme: 'https') : uri;
}
