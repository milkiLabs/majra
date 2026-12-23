import 'dart:io';

import 'package:go_router/go_router.dart';
import 'package:lessons_tracker/data/database.dart';
import 'package:lessons_tracker/dialogs/dialogs.dart';
import 'package:lessons_tracker/services/image_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class ResourcePage extends StatelessWidget {
  const ResourcePage({super.key, required this.resourceId});

  final int resourceId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<ResourceEntry?>(
      stream: db.watchResource(resourceId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Resource')),
            body: const Center(child: Text('Could not load this resource.')),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(title: const Text('Resource')),
            body: const Center(child: CircularProgressIndicator()),
          );
        }

        final entry = snapshot.data;
        if (entry == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Resource')),
            body: const Center(
              child: Text('This resource is no longer available.'),
            ),
          );
        }

        return _ResourceDetails(entry: entry);
      },
    );
  }
}

class _ResourceDetails extends StatelessWidget {
  const _ResourceDetails({required this.entry});

  final ResourceEntry entry;

  Future<void> _delete(BuildContext context) async {
    final resource = entry.resource;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete resource?'),
        content: Text('“${resource.title}” will be permanently deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete resource'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await db.deleteResource(resource.id);
      try {
        await deleteResourceImage(resource.id);
      } catch (_) {
        // The resource is already deleted; a stale image can be cleaned up later.
      }
      if (context.mounted) context.pop();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete the resource.')),
        );
      }
    }
  }

  Future<void> _openUrl(BuildContext context) async {
    final uri = Uri.tryParse(entry.resource.url);
    if (uri != null &&
        await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      return;
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this link.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final resource = entry.resource;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Resource details'),
        actions: [
          IconButton(
            tooltip: 'Edit resource',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => showResourceDialog(
              context,
              subjectId: entry.subject.id,
              resource: resource,
            ),
          ),
          IconButton(
            tooltip: 'Delete resource',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          if (resource.imageUrl != null) ...[
            _ResourceCover(resource: resource),
            const SizedBox(height: 16),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(resource.title, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 20),
                  _DetailRow(label: 'Subject', value: entry.subject.name),
                  _DetailRow(label: 'Type', value: resource.type.label),
                  _DetailRow(label: 'Status', value: resource.status.label),
                  const SizedBox(height: 16),
                  Text('Rating', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 6),
                  _RatingDisplay(rating: resource.rating),
                  const SizedBox(height: 20),
                  Text('Notes', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 6),
                  Text(
                    resource.notes?.trim().isNotEmpty == true
                        ? resource.notes!.trim()
                        : 'No notes added.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (resource.url.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text('Link', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 6),
                    SelectableText(
                      resource.url,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => _openUrl(context),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Open resource'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

class _RatingDisplay extends StatelessWidget {
  const _RatingDisplay({required this.rating});

  final int? rating;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.tertiary;
    return Row(
      children: [
        for (var star = 1; star <= 5; star++)
          Icon(
            star <= (rating ?? 0) ? Icons.star : Icons.star_border,
            color: color,
            size: 20,
          ),
        const SizedBox(width: 8),
        Text(rating == null ? 'Not rated' : '$rating / 5'),
      ],
    );
  }
}

class _ResourceCover extends StatelessWidget {
  const _ResourceCover({required this.resource});

  final Resource resource;

  @override
  Widget build(BuildContext context) {
    final imageUrl = resource.imageUrl;
    if (imageUrl == null) return const SizedBox.shrink();

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 220,
        width: double.infinity,
        child: FutureBuilder<File?>(
          future: resourceImage(resource.id, imageUrl),
          builder: (context, snapshot) {
            final file = snapshot.data;
            if (file == null) {
              return ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                child: Center(child: Icon(resource.type.icon, size: 48)),
              );
            }
            return Image.file(
              file,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  Center(child: Icon(resource.type.icon, size: 48)),
            );
          },
        ),
      ),
    );
  }
}
