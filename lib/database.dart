import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

part 'database.g.dart';

class Subjects extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
}

class Resources extends Table {
  IntColumn get id => integer().autoIncrement()();
  // TODO: make title and url unique on db level?
  TextColumn get title => text()();
  TextColumn get url => text()();
  TextColumn get type => text()();

  IntColumn get subjectId => integer().references(Subjects, #id)();
  // TODO: make it better typed?
  // later, queued, inProgress, completed
  TextColumn get status => text().withDefault(const Constant('later'))();
}

class Tags extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
}

class ResourceTags extends Table {
  IntColumn get resourceId => integer().references(Resources, #id)();
  IntColumn get tagId => integer().references(Tags, #id)();
  @override
  Set<Column> get primaryKey => {resourceId, tagId};
}

@DriftDatabase(tables: [Resources, Subjects, Tags, ResourceTags])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 1;

  static QueryExecutor _openConnection() {
    return driftDatabase(
      name: 'db',
      native: const DriftNativeOptions(
        databaseDirectory: getApplicationDocumentsDirectory,
      ),
    );
  }

  Future<int> insertResource({
    required String title,
    required String url,
    required String type,
    required int subjectId,
    String status = 'later',
  }) {
    return into(resources).insert(
      ResourcesCompanion.insert(
        title: title,
        url: url,
        type: type,
        subjectId: subjectId,
        status: Value(status),
      ),
    );
  }

  Future<int> insertSubject(String name) {
    return into(subjects).insert(SubjectsCompanion.insert(name: name.trim()));
  }

  Stream<List<Resource>> watchResources() {
    return select(resources).watch();
  }

  Stream<List<(Resource, Subject)>> watchActiveResources() {
    final query = select(resources).join([
      innerJoin(subjects, subjects.id.equalsExp(resources.subjectId)),
    ])..where(resources.status.isIn(['queued', 'inProgress']));

    return query.watch().map(
      (rows) => rows
          .map((row) => (row.readTable(resources), row.readTable(subjects)))
          .toList(),
    );
  }

  Stream<List<Subject>> watchSubjects() {
    return select(subjects).watch();
  }

  Future<void> updateResourceStatus(int resourceId, String status) async {
    await (update(resources)..where((r) => r.id.equals(resourceId))).write(
      ResourcesCompanion(status: Value(status)),
    );
  }

  Stream<List<Resource>> watchResourcesBySubject(int subjectId) {
    return (select(
      resources,
    )..where((r) => r.subjectId.equals(subjectId))).watch();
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

  Future<int> deleteResource(int id) {
    return (delete(resources)..where((r) => r.id.equals(id))).go();
  }
}
