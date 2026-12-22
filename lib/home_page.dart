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

  @override
  Widget build(BuildContext context) {
    final db = DatabaseProvider.instance.database;

    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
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
              Text('${entries.length} queued or in progress'),
              if (inProgress.isNotEmpty) ...[
                const SizedBox(height: 24),
                _sectionHeader(context, 'In progress', inProgress.length),
                const SizedBox(height: 8),
                ...inProgress.map((entry) => _resourceTile(context, db, entry)),
              ],
              if (queued.isNotEmpty) ...[
                const SizedBox(height: 24),
                _sectionHeader(context, 'Queued', queued.length),
                const SizedBox(height: 8),
                ...queued.map((entry) => _resourceTile(context, db, entry)),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _sectionHeader(BuildContext context, String title, int count) {
    return Row(
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(width: 8),
        Chip(label: Text('$count')),
      ],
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
