import 'dart:convert';

import 'package:flutter/foundation.dart' show immutable;
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

import 'package:material_ui/material_ui.dart' show IconData, Icons;

part 'database.g.dart';
part 'database_schema.dart';
part 'database_subjects.dart';
part 'database_resources.dart';
part 'database_tags.dart';
part 'database_views.dart';

/// Single instance, opened on first use.
final db = AppDatabase();

@DriftDatabase(tables: [Resources, Subjects, Tags, ResourceTags, SavedViews])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  static QueryExecutor _openConnection() {
    return driftDatabase(
      name: 'db',
      native: const DriftNativeOptions(
        databaseDirectory: getApplicationSupportDirectory,
      ),
    );
  }

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) await m.createTable(savedViews);
    },
    beforeOpen: (_) => customStatement('PRAGMA foreign_keys = ON'),
  );
}
