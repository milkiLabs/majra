import 'package:lessons_tracker/database.dart';

class DatabaseProvider {
  DatabaseProvider._();
  static final DatabaseProvider instance = DatabaseProvider._();
  late final AppDatabase database = AppDatabase();
}
