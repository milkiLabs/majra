part of 'database.dart';

extension ResourceQueries on AppDatabase {
  Stream<List<ResourceEntry>> watchResources({
    int? subjectId,
    ResourceStatus? status,
    int? limit,
  }) {
    final query = select(resources).join([
      innerJoin(subjects, subjects.id.equalsExp(resources.subjectId)),
    ])..orderBy([OrderingTerm.desc(resources.id)]);

    if (subjectId != null && status != null) {
      query.where(
        resources.subjectId.equals(subjectId) &
            resources.status.equals(status.name),
      );
    } else if (subjectId != null) {
      query.where(resources.subjectId.equals(subjectId));
    } else if (status != null) {
      query.where(resources.status.equals(status.name));
    }
    if (limit != null) query.limit(limit);

    return query.watch().map(
      (rows) => [
        for (final row in rows)
          (
            resource: row.readTable(resources),
            subject: row.readTable(subjects),
          ),
      ],
    );
  }

  Stream<ResourceEntry?> watchResource(int id) {
    final query = select(resources).join([
      innerJoin(subjects, subjects.id.equalsExp(resources.subjectId)),
    ])..where(resources.id.equals(id));

    return query.watch().map((rows) {
      if (rows.isEmpty) return null;
      final row = rows.single;
      return (
        resource: row.readTable(resources),
        subject: row.readTable(subjects),
      );
    });
  }

  Future<int> addResource(ResourcesCompanion resource) {
    return into(resources).insert(resource);
  }

  Future<void> updateResource(Resource resource) {
    return (update(
      resources,
    )..where((row) => row.id.equals(resource.id))).write(
      ResourcesCompanion(
        subjectId: Value(resource.subjectId),
        title: Value(resource.title),
        url: Value(resource.url),
        imageUrl: Value(resource.imageUrl),
        notes: Value(resource.notes),
        rating: Value(resource.rating),
        type: Value(resource.type),
        status: Value(resource.status),
      ),
    );
  }

  Future<void> setStatus(int id, ResourceStatus status) {
    return (update(resources)..where((resource) => resource.id.equals(id)))
        .write(ResourcesCompanion(status: Value(status)));
  }

  Future<void> setRating(int id, int? rating) {
    return (update(resources)..where((resource) => resource.id.equals(id)))
        .write(ResourcesCompanion(rating: Value(rating)));
  }

  Future<void> setNotes(int id, String? notes) {
    return (update(resources)..where((resource) => resource.id.equals(id)))
        .write(ResourcesCompanion(notes: Value(notes)));
  }

  Future<void> setResourceLink({
    required int id,
    required String title,
    required String url,
    required String? imageUrl,
  }) {
    return (update(
      resources,
    )..where((resource) => resource.id.equals(id))).write(
      ResourcesCompanion(
        title: Value(title),
        url: Value(url),
        imageUrl: Value(imageUrl),
      ),
    );
  }

  Future<void> setClassification(
    int id, {
    required int subjectId,
    required ResourceType type,
  }) {
    return (update(
      resources,
    )..where((resource) => resource.id.equals(id))).write(
      ResourcesCompanion(subjectId: Value(subjectId), type: Value(type)),
    );
  }

  Future<void> deleteResource(int id) {
    return (delete(
      resources,
    )..where((resource) => resource.id.equals(id))).go();
  }
}
