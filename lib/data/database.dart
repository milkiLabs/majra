import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

import 'package:material_ui/material_ui.dart' show IconData, Icons;

part 'database.g.dart';
part 'database_schema.dart';
part 'database_subjects.dart';
part 'database_resources.dart';
part 'database_tags.dart';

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
}
