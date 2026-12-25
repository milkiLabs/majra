import 'dart:async';

import 'package:majra/data/database.dart';
import 'package:majra/services/image_store.dart';
import 'package:majra/widgets/resource_link_fields.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class ResourceLinkPanel extends StatefulWidget {
  const ResourceLinkPanel({super.key, required this.resource});

  final Resource resource;

  @override
  State<ResourceLinkPanel> createState() => _ResourceLinkPanelState();
}

class _ResourceLinkPanelState extends State<ResourceLinkPanel> {
  final _formKey = GlobalKey<FormState>();
  ResourceLinkData? _link;
  bool _editing = false;
  bool _saving = false;

  Future<void> _save() async {
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;
    final link = _link;
    if (link == null) return;

    setState(() => _saving = true);
    final resource = widget.resource;
    final title = link.title.trim();
    final url = link.url.trim();
    try {
      await db.setResourceLink(
        id: resource.id,
        title: title,
        url: url,
        imageUrl: link.imageUrl,
      );
      if (link.imageUrl != resource.imageUrl) {
        try {
          await deleteResourceImage(resource.id);
        } catch (_) {
          // The updated resource can still be used if stale image cleanup fails.
        }
        if (link.imageUrl != null) {
          unawaited(resourceImage(resource.id, link.imageUrl!));
        }
      }
      if (mounted) setState(() => _editing = false);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the resource link.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openUrl() async {
    final uri = Uri.tryParse(widget.resource.url);
    if (uri != null &&
        await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      return;
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this link.')),
      );
    }
  }

  void _startEditing() {
    final resource = widget.resource;
    _link = (
      title: resource.title,
      url: resource.url,
      imageUrl: resource.imageUrl,
    );
    setState(() => _editing = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_editing) return _buildEditor();
    return _buildDetails(context);
  }

  Widget _buildDetails(BuildContext context) {
    final resource = widget.resource;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(resource.title, style: theme.textTheme.headlineSmall),
            ),
            IconButton(
              tooltip: 'Edit title and link',
              onPressed: _startEditing,
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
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
            onPressed: _openUrl,
            icon: const Icon(Icons.open_in_new),
            label: const Text('Open resource'),
          ),
        ],
      ],
    );
  }

  Widget _buildEditor() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ResourceLinkFields(
            initialResource: widget.resource,
            type: widget.resource.type,
            onChanged: (link) => _link = link,
            onDetectedType: (_) {},
            onSubmit: _save,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: _saving
                    ? null
                    : () => setState(() => _editing = false),
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: const Text('Save'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
