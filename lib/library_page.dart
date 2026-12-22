import 'package:go_router/go_router.dart';
import 'package:lessons_tracker/database.dart';
import 'package:lessons_tracker/database_provider.dart';
import 'package:material_ui/material_ui.dart';

class LibraryPage extends StatelessWidget {
  const new({super.key});

  Future<void> _showAddSubjectDialog(BuildContext context) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final db = DatabaseProvider.instance.database;

    await showDialog(
      context: context,
      builder: (dialogContext) {
        // TODO: change AlertDialog to something else?
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          title: const Text(
            'New Subject',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: controller,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Subject name',
                prefixIcon: const Icon(Icons.book_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter a subject name';
                }
                return null;
              },
              // TODO: add on enter
              // textInputAction: TextInputAction.done,
              // onFieldSubmitted: (_) => _submitForm(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                try {
                  await db.insertSubject(controller.text);
                  if (dialogContext.mounted) {
                    Navigator.pop(dialogContext);
                  }
                } catch (e) {
                  if (!dialogContext.mounted) return;

                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(content: Text('Could not add subject: $e')),
                  );
                }
              },
              label: const Text('Create'),
              icon: const Icon(Icons.add),
            ),
          ],
        );
      },
    );
    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseProvider.instance.database;
    return Scaffold(
      appBar: AppBar(title: const Text('Library')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddSubjectDialog(context),
        label: const Text("New subject"),
        icon: const Icon(Icons.add),
      ),
      body: StreamBuilder<List<Subject>>(
        stream: db.watchSubjects(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final subjects = snapshot.data ?? [];
          if (subjects.isEmpty) {
            return const Center(child: Text('No Subjects found.'));
          }

          return ListView.builder(
            itemCount: subjects.length,
            itemBuilder: (context, index) {
              final subject = subjects[index];

              return ListTile(
                leading: const Icon(Icons.link),
                title: Text(subject.name),
                onTap: () {
                  context.push('/library/${subject.id}');
                },
                // subtitle: Text(
                //   subject.url,
                //   maxLines: 1,
                //   overflow: TextOverflow.ellipsis,
                // ),
                // trailing: Text(subject.type),
              );
            },
          );
        },
      ),
    );
  }
}
