part of 'database.dart';

extension SubjectQueries on AppDatabase {
  Stream<List<Subject>> watchSubjects() {
    return (select(
      subjects,
    )..orderBy([(subject) => OrderingTerm.asc(subject.name)])).watch();
  }

  Stream<Subject> watchSubject(int id) {
    return (select(
      subjects,
    )..where((subject) => subject.id.equals(id))).watchSingle();
  }

  Future<void> addSubject(String name) {
    return into(subjects).insert(SubjectsCompanion.insert(name: name));
  }

  Future<void> updateSubject(int id, String name) {
    return (update(subjects)..where((subject) => subject.id.equals(id))).write(
      SubjectsCompanion(name: Value(name)),
    );
  }

  Future<void> deleteSubject(int id) {
    return (delete(subjects)..where((subject) => subject.id.equals(id))).go();
  }
}
