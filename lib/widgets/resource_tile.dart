import 'dart:io';

import 'package:go_router/go_router.dart';
import 'package:majra/data/database.dart';
import 'package:majra/services/image_store.dart';
import 'package:material_ui/material_ui.dart';

class ResourceTile extends StatelessWidget {
  const ResourceTile({
    super.key,
    required this.entry,
    required this.showSubject,
  });

  final ResourceEntry entry;
  final bool showSubject;

  Future<void> _delete(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final resource = entry.resource;
    final tagNames = await db.getTagNamesForResource(resource.id);

    await db.deleteResource(resource.id);
    final snackBar = messenger.showSnackBar(
      SnackBar(
        content: Text('Deleted "${resource.title}"'),
        persist: false,
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            await db.restoreResource(resource);
            await db.setResourceTags(resource.id, tagNames);
          },
        ),
      ),
    );

    // Keep the image available while undo is possible.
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
        onTap: () => context.push(
          '/library/${subject.id}/resources/${resource.id}',
          extra: entry,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PopupMenuButton<ResourceStatus>(
              tooltip: 'Change status',
              onSelected: (status) => db.setStatus(resource.id, status),
              itemBuilder: (_) => [
                for (final status in ResourceStatus.values)
                  CheckedPopupMenuItem<ResourceStatus>(
                    value: status,
                    checked: status == resource.status,
                    child: Text(status.label),
                  ),
              ],
              child: _StatusPill(status: resource.status),
            ),
            IconButton(
              tooltip: 'Delete resource',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _delete(context),
            ),
          ],
        ),
      ),
    );
  }
}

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
    final fallback = Center(
      child: CircleAvatar(child: Icon(widget.resource.type.icon)),
    );

    return SizedBox.square(
      dimension: 56,
      child: FutureBuilder<File?>(
        future: _image,
        builder: (context, snapshot) {
          final file = snapshot.data;
          if (file == null) return fallback;

          return ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              file,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
            ),
          );
        },
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final ResourceStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (background, foreground) = switch (status) {
      ResourceStatus.inProgress => (
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      ResourceStatus.later => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
      ResourceStatus.completed => (
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              status.label,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: foreground),
            ),
            const SizedBox(width: 2),
            Icon(Icons.arrow_drop_down, color: foreground, size: 18),
          ],
        ),
      ),
    );
  }
}
