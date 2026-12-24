import 'package:go_router/go_router.dart';
import 'package:majra/data/database.dart';
import 'package:majra/dialogs/dialogs.dart';
import 'package:majra/widgets/empty_state.dart';
import 'package:majra/widgets/resource_list.dart';
import 'package:majra/widgets/watch.dart';
import 'package:material_ui/material_ui.dart';

class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Library')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showSubjectDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('New subject'),
      ),
      body: Watch(
        stream: db.watchSubjects,
        builder: (context, subjects) {
          if (subjects.isEmpty) {
            return const EmptyState(
              icon: Icons.library_books_outlined,
              title: 'No subjects yet',
              hint: 'Create a subject to start adding resources.',
            );
          }

          return ListView.builder(
            padding: listPadding,
            itemCount: subjects.length,
            itemBuilder: (context, index) {
              final subject = subjects[index];
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.book_outlined),
                  title: Text(subject.name),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      context.go('/library/${subject.id}', extra: subject),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
