import 'package:go_router/go_router.dart';
import 'package:lessons_tracker/database.dart';
import 'package:material_ui/material_ui.dart';

/// Room at the bottom so the FAB never covers the last item.
const listPadding = EdgeInsets.fromLTRB(16, 16, 16, 96);

/// StreamBuilder with shared loading and error states.
class Watch<T> extends StatefulWidget {
  const Watch({super.key, required this.stream, required this.builder});
  final Stream<T> Function() stream;
  final Widget Function(BuildContext context, T data) builder;

  @override
  State<Watch<T>> createState() => _WatchState<T>();
}

class _WatchState<T> extends State<Watch<T>> {
  late final Stream<T> _stream = widget.stream();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<T>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        final data = snapshot.data;
        if (data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return widget.builder(context, data);
      },
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.hint,
  });

  final IconData icon;
  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Icon(icon, size: 56),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            Text(hint, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

/// Resources grouped by status. Used by both Home and Subject pages.
class ResourceList extends StatelessWidget {
  const ResourceList({
    super.key,
    this.subjectId,
    this.statuses = ResourceStatus.values,
    required this.emptyTitle,
    required this.emptyHint,
  });

  /// Null lists every subject and shows the subject name on each item.
  final int? subjectId;
  final List<ResourceStatus> statuses;
  final String emptyTitle;
  final String emptyHint;

  @override
  Widget build(BuildContext context) {
    return Watch(
      stream: () => db.watchResources(subjectId: subjectId),
      builder: (context, entries) {
        final children = <Widget>[];

        for (final status in statuses) {
          final group = entries.where((e) => e.resource.status == status);
          if (group.isEmpty) continue;

          children.add(
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
              child: Text(
                status.label,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          );
          children.addAll([
            for (final entry in group)
              _ResourceTile(
                key: ValueKey(entry.resource.id),
                entry: entry,
                showSubject: subjectId == null,
              ),
          ]);
        }

        if (children.isEmpty) {
          return EmptyState(
            icon: Icons.task_alt,
            title: emptyTitle,
            hint: emptyHint,
          );
        }

        return ListView(padding: listPadding, children: children);
      },
    );
  }
}

class _ResourceTile extends StatelessWidget {
  const _ResourceTile({
    super.key,
    required this.entry,
    required this.showSubject,
  });

  final ResourceEntry entry;
  final bool showSubject;

  Future<void> _delete(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final resource = entry.resource;
    await db.deleteResource(resource.id);
    messenger.showSnackBar(
      SnackBar(
        content: Text('Deleted "${resource.title}"'),
        persist: false,
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => db.restoreResource(resource),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (:resource, :subject) = entry;
    final details = [
      if (showSubject) subject.name,
      if (resource.url.isNotEmpty) resource.url,
    ].join(' • ');

    return Card(
      child: ListTile(
        leading: CircleAvatar(child: Icon(resource.type.icon)),
        title: Text(resource.title),
        subtitle: details.isEmpty
            ? null
            : Text(details, maxLines: 1, overflow: TextOverflow.ellipsis),
        // TODO: this will change
        onTap: showSubject ? () => context.go('/library/${subject.id}') : null,
        trailing: PopupMenuButton<void>(
          itemBuilder: (_) => [
            for (final status in ResourceStatus.values)
              CheckedPopupMenuItem<void>(
                checked: status == resource.status,
                onTap: () => db.setStatus(resource.id, status),
                child: Text(status.label),
              ),
            const PopupMenuDivider(),
            PopupMenuItem<void>(
              onTap: () => _delete(context),
              child: const Text('Delete'),
            ),
          ],
        ),
      ),
    );
  }
}
