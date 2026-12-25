import 'package:go_router/go_router.dart';
import 'package:majra/data/database.dart';
import 'package:majra/pages/resource_page/resource_cover.dart';
import 'package:majra/pages/resource_page/resource_link_panel.dart';
import 'package:majra/pages/resource_page/resource_metadata_section.dart';
import 'package:majra/pages/resource_page/resource_notes_editor.dart';
import 'package:majra/services/image_store.dart';
import 'package:majra/widgets/resource/resource_rating_editor.dart';
import 'package:majra/widgets/resource/resource_tags_field.dart';
import 'package:majra/widgets/watch.dart';
import 'package:material_ui/material_ui.dart';

class ResourceDetails extends StatelessWidget {
  const ResourceDetails({
    super.key,
    required this.entry,
    required this.updateSubjectRouteOnChange,
  });

  final ResourceEntry entry;
  final bool updateSubjectRouteOnChange;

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
    await syncResourceImage(
      resource.id,
      previousUrl: resource.imageUrl,
      nextUrl: null,
    );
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

  Future<void> _saveTags(BuildContext context, List<String> tags) async {
    try {
      await db.setResourceTags(entry.resource.id, tags);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update tags.')),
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
            tooltip: 'Delete resource',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(context),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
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
                      ResourceLinkPanel(resource: resource),
                      const SizedBox(height: 20),
                      ResourceMetadataSection(
                        entry: entry,
                        updateSubjectRouteOnChange: updateSubjectRouteOnChange,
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
                      const SizedBox(height: 20),
                      Text('Tags', style: theme.textTheme.titleSmall),
                      const SizedBox(height: 6),
                      Watch<List<String>>(
                        key: ValueKey('tags-${resource.id}'),
                        stream: () => db.watchTagNamesForResource(resource.id),
                        initialData: const [],
                        builder: (context, tags) => ResourceTagsField(
                          tags: tags,
                          onChanged: (nextTags) => _saveTags(context, nextTags),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
