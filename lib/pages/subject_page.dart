import 'package:lessons_tracker/data/database.dart';
import 'package:lessons_tracker/dialogs/dialogs.dart';
import 'package:lessons_tracker/widgets/resource_list.dart';
import 'package:lessons_tracker/widgets/watch.dart';
import 'package:material_ui/material_ui.dart';

class SubjectPage extends StatelessWidget {
  const SubjectPage({super.key, required this.subjectId});

  final int subjectId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Watch(
          stream: () => db.watchSubject(subjectId),
          builder: (context, subject) => Text(subject.name),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showResourceDialog(context, subjectId: subjectId),
        icon: const Icon(Icons.add),
        label: const Text('Add resource'),
      ),
      body: ResourceList(
        subjectId: subjectId,
        emptyTitle: 'No resources yet',
        emptyHint: 'Add resources to this subject.',
      ),
    );
  }
}
