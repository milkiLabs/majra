import 'package:go_router/go_router.dart';
import 'package:majra/data/database.dart';
import 'package:majra/widgets/resource_classification_fields.dart';
import 'package:material_ui/material_ui.dart';

class ResourceClassificationEditor extends StatefulWidget {
  const ResourceClassificationEditor({
    super.key,
    required this.entry,
    required this.updateSubjectRouteOnChange,
  });

  final ResourceEntry entry;
  final bool updateSubjectRouteOnChange;

  @override
  State<ResourceClassificationEditor> createState() =>
      _ResourceClassificationEditorState();
}

class _ResourceClassificationEditorState
    extends State<ResourceClassificationEditor> {
  final _formKey = GlobalKey<FormState>();
  late int? _subjectId;
  late ResourceType _type;
  bool _editing = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _subjectId = widget.entry.subject.id;
    _type = widget.entry.resource.type;
  }

  @override
  void didUpdateWidget(covariant ResourceClassificationEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_editing && oldWidget.entry != widget.entry) {
      _subjectId = widget.entry.subject.id;
      _type = widget.entry.resource.type;
    }
  }

  void _startEditing() {
    _subjectId = widget.entry.subject.id;
    _type = widget.entry.resource.type;
    setState(() => _editing = true);
  }

  Future<void> _save() async {
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;
    final subjectId = _subjectId;
    if (subjectId == null) return;

    setState(() => _saving = true);
    try {
      final subject = await db.watchSubject(subjectId).first;
      await db.setClassification(
        widget.entry.resource.id,
        subjectId: subjectId,
        type: _type,
      );

      if (!mounted) return;
      if (subjectId != widget.entry.subject.id &&
          widget.updateSubjectRouteOnChange) {
        final resource = widget.entry.resource.copyWith(
          subjectId: subjectId,
          type: _type,
        );
        GoRouter.of(context).go(
          '/library/$subjectId/resources/${resource.id}',
          extra: (resource: resource, subject: subject),
        );
      } else {
        setState(() => _editing = false);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update the resource.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_editing) return _buildEditor();
    return Column(
      children: [
        _valueRow(
          context,
          label: 'Subject',
          value: widget.entry.subject.name,
          onEdit: _startEditing,
        ),
        _valueRow(
          context,
          label: 'Type',
          value: widget.entry.resource.type.label,
        ),
      ],
    );
  }

  Widget _buildEditor() {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          ResourceSubjectField(
            selectedId: _subjectId,
            onChanged: (value) => setState(() => _subjectId = value),
          ),
          const SizedBox(height: 12),
          ResourceTypeField(
            selectedType: _type,
            onChanged: (value) {
              if (value != null) setState(() => _type = value);
            },
          ),
          const SizedBox(height: 8),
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

  Widget _valueRow(
    BuildContext context, {
    required String label,
    required String value,
    VoidCallback? onEdit,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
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
          if (onEdit != null)
            IconButton(
              tooltip: 'Edit subject and type',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 18),
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }
}
