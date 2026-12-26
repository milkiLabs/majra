part of 'database.dart';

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

class IdListConverter extends TypeConverter<List<int>, String> {
  const IdListConverter();

  @override
  List<int> fromSql(String fromDb) => (jsonDecode(fromDb) as List).cast<int>();

  @override
  String toSql(List<int> value) => jsonEncode(value);
}

/// A named filter. A null column means "any".
class SavedViews extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
  IntColumn get subjectId => integer().nullable().references(
    Subjects,
    #id,
    onDelete: KeyAction.cascade,
  )();
  TextColumn get tagIds => text().map(const IdListConverter())();
  TextColumn get type => textEnum<ResourceType>().nullable()();
  TextColumn get status => textEnum<ResourceStatus>().nullable()();
}
