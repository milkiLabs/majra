import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

import 'package:material_ui/material_ui.dart' show IconData, Icons;

part 'database.g.dart';

enum ResourceStatus {
  inProgress('In progress'),
  later('For later'),
  completed('Completed');

  const ResourceStatus(this.label);
  final String label;
}

enum ResourceType {
  link('Link', Icons.link),
  book('Book', Icons.menu_book),
  paper('Paper', Icons.article_outlined),
  video('Video', Icons.play_circle_outline);

  const ResourceType(this.label, this.icon);
  final String label;
  final IconData icon;
}

class Subjects extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
}

class Resources extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get subjectId =>
      integer().references(Subjects, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  TextColumn get url => text()();
  TextColumn get imageUrl => text().nullable()();
  TextColumn get notes => text().nullable()();
  IntColumn get rating => integer().nullable()();
  TextColumn get type => textEnum<ResourceType>()();
  TextColumn get status => textEnum<ResourceStatus>()();
}

class Tags extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
}

class ResourceTags extends Table {
  IntColumn get resourceId =>
      integer().references(Resources, #id, onDelete: KeyAction.cascade)();
  IntColumn get tagId =>
      integer().references(Tags, #id, onDelete: KeyAction.cascade)();
  @override
  Set<Column> get primaryKey => {resourceId, tagId};
}

typedef ResourceEntry = ({Resource resource, Subject subject});

/// Single instance, opened on first use.
final db = AppDatabase();

@DriftDatabase(tables: [Resources, Subjects, Tags, ResourceTags])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  static QueryExecutor _openConnection() {
    return driftDatabase(
      // TODO: change db name after deciding the app name
      name: 'db',
      native: const DriftNativeOptions(
        databaseDirectory: getApplicationSupportDirectory,
      ),
    );
  }

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (_) => customStatement('PRAGMA foreign_keys = ON'),
  );

  //
  Stream<List<Subject>> watchSubjects() {
    return (select(
      subjects,
    )..orderBy([(s) => OrderingTerm.asc(s.name)])).watch();
  }

  Stream<Subject> watchSubject(int id) {
    return (select(subjects)..where((s) => s.id.equals(id))).watchSingle();
  }

  Future<void> addSubject(String name) {
    return into(subjects).insert(SubjectsCompanion.insert(name: name));
  }

  Future<void> updateSubject(int id, String name) {
    return (update(subjects)..where((s) => s.id.equals(id))).write(
      SubjectsCompanion(name: Value(name)),
    );
  }

  Future<void> deleteSubject(int id) {
    return (delete(subjects)..where((s) => s.id.equals(id))).go();
  }

  ///

  Stream<List<ResourceEntry>> watchResources({int? subjectId}) {
    final query = select(resources).join([
      innerJoin(subjects, subjects.id.equalsExp(resources.subjectId)),
    ])..orderBy([OrderingTerm.desc(resources.id)]);

    if (subjectId != null) {
      query.where(resources.subjectId.equals(subjectId));
    }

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
    return (update(resources)..where((r) => r.id.equals(resource.id))).write(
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

  Future<void> restoreResource(Resource resource) {
    return into(resources).insert(resource);
  }

  Future<void> setStatus(int id, ResourceStatus status) {
    return (update(resources)..where((r) => r.id.equals(id))).write(
      ResourcesCompanion(status: Value(status)),
    );
  }

  Future<void> deleteResource(int id) {
    return (delete(resources)..where((r) => r.id.equals(id))).go();
  }

  Stream<List<Resource>> watchResourcesByTag(int tagId) {
    final query = select(resources).join([
      innerJoin(resourceTags, resourceTags.resourceId.equalsExp(resources.id)),
    ]);
    query.where(resourceTags.tagId.equals(tagId));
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

  Future<List<String>> getTagNamesForResource(int resourceId) async {
    final query =
        select(tags).join([
            innerJoin(resourceTags, resourceTags.tagId.equalsExp(tags.id)),
          ])
          ..where(resourceTags.resourceId.equals(resourceId))
          ..orderBy([OrderingTerm.asc(tags.name)]);

    final rows = await query.get();
    return rows.map((row) => row.readTable(tags).name).toList();
  }

  // TODO: rethink this?
  // setResourceTags replaces the resource’s assignments but keeps
  // the Tags records, so tags can be reused by other resources.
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
