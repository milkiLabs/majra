import 'package:go_router/go_router.dart';
import 'package:lessons_tracker/database.dart';
import 'package:lessons_tracker/database_provider.dart';
import 'package:material_ui/material_ui.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  static const _statuses = <String, String>{
    'later': 'For later',
    'queued': 'Queued',
    'inProgress': 'In progress',
    'completed': 'Completed',
  };

  Future<void> _quickAddResourceDialog(BuildContext context) async {
    final db = DatabaseProvider.instance.database;

    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController();
    final urlController = TextEditingController();

    int? selectedSubjectId;
    String selectedType = 'video';

    try {
      await showDialog(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                title: const Text(
                  'Quick add resource',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                content: SizedBox(
                  width: 400,
                  child: Form(
                    key: formKey,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextFormField(
                            controller: titleController,
                            autofocus: true,
                            decoration: const InputDecoration(
                              labelText: 'Title',
                              prefixIcon: Icon(Icons.title),
                              border: OutlineInputBorder(),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Enter a resource title';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 12),

                          // Resource URL
                          TextFormField(
                            controller: urlController,
                            decoration: const InputDecoration(
                              labelText: 'URL',
                              hintText: 'https://...',
                              prefixIcon: Icon(Icons.link),
                              border: OutlineInputBorder(),
                            ),
                          ),

                          const SizedBox(height: 12),

                          // Resource type
                          DropdownButtonFormField<String>(
                            value: selectedType,
                            decoration: const InputDecoration(
                              labelText: 'Resource type',
                              prefixIcon: Icon(Icons.category_outlined),
                              border: OutlineInputBorder(),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'link',
                                child: Text('Link'),
                              ),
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
                              if (value != null) {
                                setDialogState(() {
                                  selectedType = value;
                                });
                              }
                            },
                          ),

                          // Subject selection
                          StreamBuilder<List<Subject>>(
                            stream: db.watchSubjects(),
                            builder: (context, snapshot) {
                              if (snapshot.connectionState ==
                                  ConnectionState.waiting) {
                                return const LinearProgressIndicator();
                              }

                              if (snapshot.hasError) {
                                return Text(
                                  'Could not load subjects: ${snapshot.error}',
                                );
                              }

                              final subjects = snapshot.data ?? [];

                              if (subjects.isEmpty) {
                                return const Text(
                                  'No subjects found. Create a subject first.',
                                );
                              }

                              return DropdownButtonFormField<int>(
                                initialValue: selectedSubjectId,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Assign to subject',
                                  prefixIcon: Icon(Icons.book_outlined),
                                  border: OutlineInputBorder(),
                                ),
                                items: subjects.map((subject) {
                                  return DropdownMenuItem<int>(
                                    value: subject.id,
                                    child: Text(
                                      subject.name,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                }).toList(),
                                onChanged: (value) {
                                  setDialogState(() {
                                    selectedSubjectId = value;
                                  });
                                },
                                validator: (value) {
                                  if (value == null) {
                                    return 'Select a subject';
                                  }
                                  return null;
                                },
                              );
                            },
                          ),
                        ],
                      ),
                    ),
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
                        await db.insertResource(
                          title: titleController.text.trim(),
                          url: urlController.text.trim(),
                          type: selectedType,
                          subjectId: selectedSubjectId!,
                        );

                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                        }
                      } catch (e) {
                        if (!dialogContext.mounted) return;

                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          SnackBar(content: Text('Could not add resource: $e')),
                        );
                      }
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Add resource'),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      titleController.dispose();
      urlController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseProvider.instance.database;

    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => {_quickAddResourceDialog(context)},
        child: const Icon(Icons.add),
      ),
      body: StreamBuilder<List<(Resource, Subject)>>(
        stream: db.watchActiveResources(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final entries = snapshot.data ?? [];
          final queued = entries
              .where((entry) => entry.$1.status == 'queued')
              .toList();
          final inProgress = entries
              .where((entry) => entry.$1.status == 'inProgress')
              .toList();

          if (entries.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.task_alt, size: 56),
                    SizedBox(height: 12),
                    Text(
                      'Nothing in progress',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Queue a resource or mark one in progress to see it here.',
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
            children: [
              Text(
                'Your resources',
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              if (inProgress.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  'In progress',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                ...inProgress.map((entry) => _resourceTile(context, db, entry)),
              ],
              if (queued.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  'Queued',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                ...queued.map((entry) => _resourceTile(context, db, entry)),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _resourceTile(
    BuildContext context,
    AppDatabase db,
    (Resource, Subject) entry,
  ) {
    final resource = entry.$1;
    final subject = entry.$2;

    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          child: Icon(switch (resource.type) {
            'book' => Icons.menu_book,
            'paper' => Icons.article_outlined,
            'video' => Icons.play_circle_outline,
            _ => Icons.link,
          }),
        ),
        title: Text(
          resource.title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${subject.name} · ${resource.url}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        onTap: () => context.push('/library/${subject.id}'),
        trailing: PopupMenuButton<String>(
          tooltip: 'Change status',
          initialValue: resource.status,
          onSelected: (status) => db.updateResourceStatus(resource.id, status),
          itemBuilder: (context) => _statuses.entries
              .map(
                (status) => PopupMenuItem<String>(
                  value: status.key,
                  child: Row(
                    children: [
                      if (status.key == resource.status)
                        const Icon(Icons.check, size: 18)
                      else
                        const SizedBox(width: 18),
                      const SizedBox(width: 8),
                      Text(status.value),
                    ],
                  ),
                ),
              )
              .toList(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_statuses[resource.status] ?? resource.status),
                const Icon(Icons.arrow_drop_down),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
