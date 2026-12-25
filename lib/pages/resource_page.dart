import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:go_router/go_router.dart';
import 'package:majra/data/database.dart';
import 'package:majra/dialogs/dialogs.dart';
import 'package:majra/services/image_store.dart';
import 'package:majra/widgets/watch.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class ResourcePage extends StatelessWidget {
  const ResourcePage({super.key, required this.resourceId, this.initialEntry});

  final int resourceId;
  final ResourceEntry? initialEntry;

  @override
  Widget build(BuildContext context) {
    return Watch<ResourceEntry?>(
      key: ValueKey(resourceId),
      stream: () => db.watchResource(resourceId),
      initialData: initialEntry?.resource.id == resourceId
          ? initialEntry
          : null,
      builder: (context, entry) {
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
                  _RatingDisplay(
                    rating: resource.rating,
                    onChanged: (rating) => _updateResource(
                      context,
                      resource.copyWith(rating: Value(rating)),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('Notes', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 6),
                  _EditableNotes(resource: resource),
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

  Future<void> _updateResource(BuildContext context, Resource resource) async {
    try {
      await db.updateResource(resource);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update the resource.')),
        );
      }
    }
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
  const _RatingDisplay({required this.rating, required this.onChanged});

  final int? rating;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.tertiary;
    return Row(
      children: [
        for (var star = 1; star <= 5; star++)
          IconButton(
            tooltip: 'Rate $star out of 5',
            onPressed: () => onChanged(star),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            padding: EdgeInsets.zero,
            icon: Icon(
              star <= (rating ?? 0) ? Icons.star : Icons.star_border,
              color: color,
              size: 20,
            ),
          ),
        if (rating != null)
          IconButton(
            tooltip: 'Remove rating',
            onPressed: () => onChanged(null),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.close, size: 18),
          ),
        const SizedBox(width: 8),
        Text(rating == null ? 'Not rated' : '$rating / 5'),
      ],
    );
  }
}

class _EditableNotes extends StatefulWidget {
  const _EditableNotes({required this.resource});

  final Resource resource;

  @override
  State<_EditableNotes> createState() => _EditableNotesState();
}

class _EditableNotesState extends State<_EditableNotes> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.resource.notes ?? '',
  );
  bool _editing = false;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final text = _controller.text.trim();
      await db.updateResource(
        widget.resource.copyWith(notes: Value(text.isEmpty ? null : text)),
      );
      if (mounted) setState(() => _editing = false);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Could not save notes.')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_editing) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            minLines: 3,
            maxLines: 8,
            decoration: const InputDecoration(
              hintText: 'Add notes',
              border: OutlineInputBorder(),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              tooltip: 'Save notes',
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
            ),
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            widget.resource.notes?.trim().isNotEmpty == true
                ? widget.resource.notes!.trim()
                : 'No notes added.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        IconButton(
          tooltip: 'Edit notes',
          onPressed: () => setState(() => _editing = true),
          icon: const Icon(Icons.edit_outlined, size: 18),
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }
}

class _ResourceCover extends StatefulWidget {
  const _ResourceCover({required this.resource});

  final Resource resource;

  @override
  State<_ResourceCover> createState() => _ResourceCoverState();
}

class _ResourceCoverState extends State<_ResourceCover> {
  late Future<File?>? _image = _loadImage();

  Future<File?>? _loadImage() {
    final imageUrl = widget.resource.imageUrl;
    return imageUrl == null
        ? null
        : resourceImage(widget.resource.id, imageUrl);
  }

  @override
  void didUpdateWidget(covariant _ResourceCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resource.id != widget.resource.id ||
        oldWidget.resource.imageUrl != widget.resource.imageUrl) {
      _image = _loadImage();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_image == null) return const SizedBox.shrink();

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 220,
        width: double.infinity,
        child: FutureBuilder<File?>(
          future: _image,
          builder: (context, snapshot) {
            final file = snapshot.data;
            if (file == null) {
              return ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                child: Center(child: Icon(widget.resource.type.icon, size: 48)),
              );
            }
            return Image.file(
              file,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  Center(child: Icon(widget.resource.type.icon, size: 48)),
            );
          },
        ),
      ),
    );
  }
}
