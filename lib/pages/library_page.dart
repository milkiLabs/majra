import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:majra/data/database.dart';
import 'package:majra/dialogs/dialogs.dart';
import 'package:majra/pages/subject_page.dart';
import 'package:majra/widgets/empty_state.dart';
import 'package:majra/widgets/resource/resource_list.dart';
import 'package:majra/widgets/watch.dart';
import 'package:material_ui/material_ui.dart';

class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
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
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: subjects.length,
            itemBuilder: (context, index) {
              final subject = subjects[index];
              return _SubjectTile(key: ValueKey(subject.id), subject: subject);
            },
          );
        },
      ),
    );
  }
}

class _SubjectTile extends StatefulWidget {
  const _SubjectTile({super.key, required this.subject});

  final Subject subject;

  @override
  State<_SubjectTile> createState() => _SubjectTileState();
}

class _SubjectTileState extends State<_SubjectTile> {
  List<ResourceEntry>? _initialResources;
  late final StreamSubscription<List<ResourceEntry>> _subscription;

  @override
  void initState() {
    super.initState();
    _subscription = db
        .watchResources(
          subjectId: widget.subject.id,
          limit: ResourceList.initialQueryLimit,
        )
        .listen((resources) {
          _initialResources = resources;
        });
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final subject = widget.subject;
    return Card(
      child: ListTile(
        leading: const Icon(Icons.book_outlined),
        title: Text(subject.name),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          final SubjectExtra extra = (
            subject: subject,
            resources: _initialResources,
          );
          context.go('/library/${subject.id}', extra: extra);
        },
      ),
    );
  }
}
