import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lessons_tracker/data/database.dart';
import 'package:lessons_tracker/services/title_search.dart';

void main() {
  test('book title search uses Open Library results', () async {
    Uri? requestedUri;
    final client = MockClient((request) async {
      requestedUri = request.url;
      return http.Response(
        jsonEncode({
          'docs': [
            {'key': '/works/OL45883W', 'title': 'Dune', 'cover_i': 12345},
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    addTearDown(client.close);

    final results = await searchResourcesByTitle(
      title: 'Dune',
      type: ResourceType.book,
      client: client,
    );

    expect(requestedUri?.host, 'openlibrary.org');
    expect(requestedUri?.path, '/search.json');
    expect(requestedUri?.queryParameters['title'], 'Dune');
    expect(results, hasLength(1));
    expect(results.single.title, 'Dune');
    expect(
      results.single.url.toString(),
      'https://openlibrary.org/works/OL45883W',
    );
    expect(
      results.single.imageUrl,
      'https://covers.openlibrary.org/b/id/12345-L.jpg?default=false',
    );
  });
}
