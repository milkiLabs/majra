import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

part 'database.g.dart';

class Resources extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  TextColumn get url => text()();
  // TODO: make it enum?
  TextColumn get type => text()();
}

@DriftDatabase(tables: [Resources])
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
  }) {
    return into(resources)
        .insert(ResourcesCompanion.insert(title: title, url: url, type: type));
  }

  Stream<List<Resource>> watchResources() {
    return select(resources).watch();
  }

  Future<int> deleteResource(int id) {
    return (delete(resources)..where((r) => r.id.equals(id))).go();
  }
}
