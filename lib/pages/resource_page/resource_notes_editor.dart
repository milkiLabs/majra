import 'package:majra/data/database.dart';
import 'package:material_ui/material_ui.dart';

class ResourceNotesEditor extends StatefulWidget {
  const ResourceNotesEditor({super.key, required this.resource});

  final Resource resource;

  @override
  State<ResourceNotesEditor> createState() => _ResourceNotesEditorState();
}

class _ResourceNotesEditorState extends State<ResourceNotesEditor> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.resource.notes ?? '',
  );
  bool _editing = false;
  bool _saving = false;

  @override
  void didUpdateWidget(covariant ResourceNotesEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_editing && oldWidget.resource.notes != widget.resource.notes) {
      _controller.text = widget.resource.notes ?? '';
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final text = _controller.text.trim();
      await db.setNotes(widget.resource.id, text.isEmpty ? null : text);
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
    if (_editing) return _buildEditor();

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

  Widget _buildEditor() {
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
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: _saving
                  ? null
                  : () {
                      _controller.text = widget.resource.notes ?? '';
                      setState(() => _editing = false);
                    },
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
    );
  }
}
