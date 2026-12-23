import 'package:lessons_tracker/data/database.dart';
import 'package:lessons_tracker/dialogs/dialogs.dart';
import 'package:lessons_tracker/widgets/resource_list.dart';
import 'package:lessons_tracker/widgets/watch.dart';
import 'package:material_ui/material_ui.dart';

class SubjectPage extends StatelessWidget {
  const SubjectPage({super.key, required this.subjectId});

  final int subjectId;

  Future<void> _deleteSubject(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete subject?'),
        content: const Text(
          'Deleting this subject will permanently delete all its resources and their tag assignments. The tags themselves will remain.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete subject'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      try {
        await db.deleteSubject(subjectId);

        if (context.mounted) {
          Navigator.pop(context);
        }
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not delete the subject. Please try again.'),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: Watch(
          stream: () => db.watchSubject(subjectId),
          builder: (context, subject) => AppBar(
            title: Text(subject.name),
            actions: [
              IconButton(
                tooltip: 'Edit subject',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => showSubjectDialog(context, subject: subject),
              ),
              IconButton(
                tooltip: 'Delete subject',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _deleteSubject(context),
              ),
            ],
          ),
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
