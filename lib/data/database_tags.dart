part of 'database.dart';

extension TagQueries on AppDatabase {
  Stream<List<Resource>> watchResourcesByTag(int tagId) {
    final query = select(resources).join([
      innerJoin(resourceTags, resourceTags.resourceId.equalsExp(resources.id)),
    ])..where(resourceTags.tagId.equals(tagId));

    return query.watch().map(
      (rows) => rows.map((row) => row.readTable(resources)).toList(),
    );
  }

  Stream<List<Tag>> watchTagsMatching(String text) {
    final query = select(tags)..orderBy([(tag) => OrderingTerm.asc(tag.name)]);

    final search = text.trim();
    if (search.isNotEmpty) {
      query.where((tag) => tag.name.like('%$search%'));
    }
    return query.watch();
  }

  Selectable<String> _resourceTagNamesQuery(int resourceId) {
    final query =
        select(tags).join([
            innerJoin(resourceTags, resourceTags.tagId.equalsExp(tags.id)),
          ])
          ..where(resourceTags.resourceId.equals(resourceId))
          ..orderBy([OrderingTerm.asc(tags.name)]);

    return query.map((row) => row.readTable(tags).name);
  }

  Stream<List<String>> watchTagNamesForResource(int resourceId) {
    return _resourceTagNamesQuery(resourceId).watch();
  }

  Future<List<String>> getTagNamesForResource(int resourceId) {
    return _resourceTagNamesQuery(resourceId).get();
  }

  Future<void> setResourceTags(int resourceId, Iterable<String> names) async {
    final uniqueNames = <String>{};
    for (final rawName in names) {
      final name = rawName.trim();
      if (name.isNotEmpty) uniqueNames.add(name);
    }

    await transaction(() async {
      await (delete(
        resourceTags,
      )..where((link) => link.resourceId.equals(resourceId))).go();

      for (final name in uniqueNames) {
        final existing = await (select(
          tags,
        )..where((tag) => tag.name.equals(name))).getSingleOrNull();

        final tagId =
            existing?.id ??
            await into(tags).insert(TagsCompanion.insert(name: name));

        await into(resourceTags).insert(
          ResourceTagsCompanion.insert(resourceId: resourceId, tagId: tagId),
        );
      }
    });
  }
}
