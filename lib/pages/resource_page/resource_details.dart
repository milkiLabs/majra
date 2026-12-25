import 'package:go_router/go_router.dart';
import 'package:majra/data/database.dart';
import 'package:majra/dialogs/dialogs.dart';
import 'package:majra/pages/resource_page/resource_cover.dart';
import 'package:majra/pages/resource_page/resource_notes_editor.dart';
import 'package:majra/pages/resource_page/resource_rating_editor.dart';
import 'package:majra/services/image_store.dart';
import 'package:majra/widgets/resource_status_menu.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class ResourceDetails extends StatelessWidget {
  const ResourceDetails({super.key, required this.entry});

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

    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await db.deleteResource(resource.id);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not delete the resource.')),
      );
      return;
    }

    router.pop();
    try {
      await deleteResourceImage(resource.id);
    } catch (_) {
      // A stale image can be cleaned up later.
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

  Future<void> _saveRating(BuildContext context, int? rating) async {
    try {
      await db.setRating(entry.resource.id, rating);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update the resource.')),
        );
      }
    }
  }

  Future<void> _saveStatus(BuildContext context, ResourceStatus status) async {
    try {
      await db.setStatus(entry.resource.id, status);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update the resource.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final resource = entry.resource;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(resource.title),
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
            ResourceCover(resource: resource),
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
                  _StatusDetailRow(
                    status: resource.status,
                    onChanged: (status) => _saveStatus(context, status),
                  ),
                  const SizedBox(height: 16),
                  Text('Rating', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 6),
                  ResourceRatingEditor(
                    rating: resource.rating,
                    onChanged: (rating) => _saveRating(context, rating),
                  ),
                  const SizedBox(height: 20),
                  Text('Notes', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 6),
                  ResourceNotesEditor(resource: resource),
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

class _StatusDetailRow extends StatelessWidget {
  const _StatusDetailRow({required this.status, required this.onChanged});

  final ResourceStatus status;
  final ValueChanged<ResourceStatus> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            child: Text(
              'Status',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          ResourceStatusMenu(status: status, onChanged: onChanged),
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
