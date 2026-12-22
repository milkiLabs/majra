import 'package:lessons_tracker/database.dart';
import 'package:lessons_tracker/database_provider.dart';
import 'package:material_ui/material_ui.dart';

class SubjectPage extends StatelessWidget {
  final int subjectId;

  const SubjectPage({super.key, required this.subjectId});
  Future<void> _showAddResourceDialog(BuildContext context) async {
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController();
    final urlController = TextEditingController();

    String? selectedType;
    bool isSubmitting = false;

    final db = DatabaseProvider.instance.database;

    await showDialog(
      context: context,
      barrierDismissible: !isSubmitting,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> submit() async {
              if (!formKey.currentState!.validate()) return;

              setDialogState(() => isSubmitting = true);

              try {
                await db.insertResource(
                  title: titleController.text.trim(),
                  url: urlController.text.trim(),
                  type: selectedType!,
                  subjectId: subjectId,
                );

                if (!dialogContext.mounted) return;

                Navigator.pop(dialogContext);

                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Resource added successfully!'),
                    backgroundColor: Colors.green,
                  ),
                );
              } catch (e) {
                setDialogState(() => isSubmitting = false);

                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(
                    content: Text('Error: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            }

            return AlertDialog(
              title: const Text(
                'Add New Resource',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              content: SizedBox(
                width: 400,
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: titleController,
                          autofocus: true,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: 'Title',
                            hintText: 'Enter resource title',
                            prefixIcon: const Icon(Icons.title),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please enter a title';
                            }
                            if (value.trim().length < 3) {
                              return 'Title must be at least 3 characters';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 16),

                        TextFormField(
                          controller: urlController,
                          keyboardType: TextInputType.url,
                          textInputAction: TextInputAction.done,
                          decoration: InputDecoration(
                            labelText: 'URL',
                            hintText: 'https://example.com',
                            prefixIcon: const Icon(Icons.link),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please enter a URL';
                            }

                            final uri = Uri.tryParse(value.trim());

                            if (uri == null ||
                                !uri.hasScheme ||
                                !['http', 'https'].contains(uri.scheme) ||
                                uri.host.isEmpty ||
                                !uri.host.contains('.')) {
                              return 'Please enter a valid URL';
                            }

                            return null;
                          },
                          onFieldSubmitted: (_) => submit(),
                        ),

                        const SizedBox(height: 16),

                        DropdownButtonFormField<String>(
                          initialValue: selectedType,
                          decoration: InputDecoration(
                            labelText: 'Resource Type',
                            prefixIcon: const Icon(Icons.category),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'book',
                              child: Text('Book'),
                            ),
                            DropdownMenuItem(
                              value: 'paper',
                              child: Text('Paper'),
                            ),
                            DropdownMenuItem(
                              value: 'video',
                              child: Text('Video'),
                            ),
                          ],
                          onChanged: (value) {
                            setDialogState(() {
                              selectedType = value;
                            });
                          },
                          validator: (value) {
                            if (value == null) {
                              return 'Please select a type';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                FilledButton.icon(
                  onPressed: isSubmitting ? null : submit,
                  icon: isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add),
                  label: Text(isSubmitting ? 'Saving...' : 'Add Resource'),
                ),
              ],
            );
          },
        );
      },
    );

    titleController.dispose();
    urlController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseProvider.instance.database;

    return StreamBuilder<List<Subject>>(
      stream: db.watchSubjects(),
      builder: (context, subjectSnapshot) {
        final subjects = subjectSnapshot.data ?? [];

        final subject = subjects.where((s) => s.id == subjectId).firstOrNull;

        return Scaffold(
          appBar: AppBar(title: Text(subject?.name ?? 'Subject')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _showAddResourceDialog(context),
            icon: const Icon(Icons.add),
            label: const Text('Add Resource'),
          ),
          body: StreamBuilder<List<Resource>>(
            stream: db.watchResourcesBySubject(subjectId),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(child: Text('Error: ${snapshot.error}'));
              }

              final resources = snapshot.data ?? [];

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subject?.name ?? 'Subject resources',
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${resources.length} resources',
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: resources.isEmpty
                        ? const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.menu_book_outlined, size: 60),
                                SizedBox(height: 16),
                                Text(
                                  'No resources yet',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                SizedBox(height: 6),
                                Text('Add resources to this subject.'),
                              ],
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: resources.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final resource = resources[index];

                              return Card(
                                elevation: 0,
                                color: Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerLow,
                                child: ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: Theme.of(context)
                                        .colorScheme
                                        .primaryContainer,
                                    child: Icon(switch (resource.type) {
                                      'book' => Icons.menu_book,
                                      'paper' => Icons.article_outlined,
                                      'video' => Icons.play_circle_outline,
                                      _ => Icons.link,
                                    }),
                                  ),
                                  title: Text(
                                    resource.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    resource.url,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}
