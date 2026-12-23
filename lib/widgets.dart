import 'dart:io';

import 'package:go_router/go_router.dart';
import 'package:lessons_tracker/database.dart';
import 'package:lessons_tracker/image_store.dart';
import 'package:material_ui/material_ui.dart';

/// Room at the bottom so the FAB never covers the last item.
const listPadding = EdgeInsets.fromLTRB(16, 16, 16, 96);

/// StreamBuilder with shared loading and error states. The stream is created
/// once, so rebuilds don't resubscribe.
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
      key: ValueKey(subjectId),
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

/// The resource image, or its type icon when there is none or it fails to load.
class _Thumbnail extends StatefulWidget {
  const _Thumbnail({required this.resource});

  final Resource resource;

  @override
  State<_Thumbnail> createState() => _ThumbnailState();
}

class _ThumbnailState extends State<_Thumbnail> {
  late final Future<File?>? _image = switch (widget.resource.imageUrl) {
    final url? => resourceImage(widget.resource.id, url),
    null => null,
  };

  @override
  Widget build(BuildContext context) {
    final icon = Center(
      child: CircleAvatar(child: Icon(widget.resource.type.icon)),
    );

    return SizedBox.square(
      dimension: 56,
      child: FutureBuilder<File?>(
        future: _image,
        builder: (context, snapshot) {
          final file = snapshot.data;
          if (file == null) return icon;

          return ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              file,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => icon,
            ),
          );
        },
      ),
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
    final snackBar = messenger.showSnackBar(
      SnackBar(
        content: Text('Deleted "${resource.title}"'),
        persist: false,
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => db.restoreResource(resource),
        ),
      ),
    );

    // The image is kept until undo is no longer possible.
    if (await snackBar.closed != SnackBarClosedReason.action) {
      await deleteResourceImage(resource.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (:resource, :subject) = entry;
    final details = [
      if (showSubject) subject.name,
      if (resource.url.isNotEmpty) resource.url,
    ].join(' · ');

    return Card(
      child: ListTile(
        leading: _Thumbnail(resource: resource),
        title: Text(resource.title),
        subtitle: details.isEmpty
            ? null
            : Text(details, maxLines: 1, overflow: TextOverflow.ellipsis),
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
