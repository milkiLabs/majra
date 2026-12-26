part of 'database.dart';

@immutable
class ResourceFilter {
  const ResourceFilter({
    this.subjectId,
    this.tagIds = const {},
    this.type,
    this.status,
  });

  ResourceFilter.fromView(SavedView view)
    : subjectId = view.subjectId,
      tagIds = view.tagIds.toSet(),
      type = view.type,
      status = view.status;

  final int? subjectId;
  final Set<int> tagIds;
  final ResourceType? type;
  final ResourceStatus? status;

  int get count =>
      (subjectId == null ? 0 : 1) +
      tagIds.length +
      (type == null ? 0 : 1) +
      (status == null ? 0 : 1);

  bool get isEmpty => count == 0;

  // Nullable fields take a function, so they can be set back to null.
  ResourceFilter copyWith({
    int? Function()? subjectId,
    Set<int>? tagIds,
    ResourceType? Function()? type,
    ResourceStatus? Function()? status,
  }) {
    return ResourceFilter(
      subjectId: subjectId == null ? this.subjectId : subjectId(),
      tagIds: tagIds ?? this.tagIds,
      type: type == null ? this.type : type(),
      status: status == null ? this.status : status(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ResourceFilter &&
      other.subjectId == subjectId &&
      other.type == type &&
      other.status == status &&
      other.tagIds.length == tagIds.length &&
      other.tagIds.containsAll(tagIds);

  @override
  int get hashCode =>
      Object.hash(subjectId, type, status, Object.hashAllUnordered(tagIds));
}

extension SavedViewQueries on AppDatabase {
  Stream<List<SavedView>> watchSavedViews() {
    return (select(
      savedViews,
    )..orderBy([(view) => OrderingTerm.asc(view.name)])).watch();
  }

  /// Saving under an existing name replaces that view.
  Future<void> saveView(String name, ResourceFilter filter) {
    final view = SavedViewsCompanion(
      name: Value(name),
      subjectId: Value(filter.subjectId),
      tagIds: Value(filter.tagIds.toList()),
      type: Value(filter.type),
      status: Value(filter.status),
    );
    return into(savedViews).insert(
      view,
      onConflict: DoUpdate((_) => view, target: [savedViews.name]),
    );
  }

  Future<void> deleteView(int id) {
    return (delete(savedViews)..where((view) => view.id.equals(id))).go();
  }

  /// Renames a saved view, returning false when another view uses [name].
  Future<bool> renameView(int id, String name) => transaction(() async {
    final existing = await (select(
      savedViews,
    )..where((view) => view.name.equals(name))).getSingleOrNull();
    if (existing != null && existing.id != id) return false;

    await (update(savedViews)..where((view) => view.id.equals(id))).write(
      SavedViewsCompanion(name: Value(name)),
    );
    return true;
  });
}
