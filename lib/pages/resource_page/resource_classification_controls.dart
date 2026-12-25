import 'package:go_router/go_router.dart';
import 'package:majra/data/database.dart';
import 'package:majra/widgets/resource_classification_fields.dart';
import 'package:material_ui/material_ui.dart';

class ResourceClassificationControls extends StatelessWidget {
  const ResourceClassificationControls({
    super.key,
    required this.entry,
    required this.updateSubjectRouteOnChange,
  });

  final ResourceEntry entry;
  final bool updateSubjectRouteOnChange;

  Future<void> _saveSubject(BuildContext context, Subject subject) async {
    if (subject.id == entry.subject.id) return;
    try {
      await db.setClassification(
        entry.resource.id,
        subjectId: subject.id,
        type: entry.resource.type,
      );
      if (!context.mounted || !updateSubjectRouteOnChange) return;

      final resource = entry.resource.copyWith(subjectId: subject.id);
      GoRouter.of(context).go(
        '/library/${subject.id}/resources/${resource.id}',
        extra: (resource: resource, subject: subject),
      );
    } catch (_) {
      if (context.mounted) _showUpdateError(context);
    }
  }

  Future<void> _saveType(BuildContext context, ResourceType type) async {
    if (type == entry.resource.type) return;
    try {
      await db.setClassification(
        entry.resource.id,
        subjectId: entry.subject.id,
        type: type,
      );
    } catch (_) {
      if (context.mounted) _showUpdateError(context);
    }
  }

  void _showUpdateError(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not update the resource.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _row(
          context,
          label: 'Subject',
          child: ResourceSubjectMenu(
            subject: entry.subject,
            onChanged: (subject) => _saveSubject(context, subject),
          ),
        ),
        _row(
          context,
          label: 'Type',
          child: ResourceTypeMenu(
            type: entry.resource.type,
            onChanged: (type) => _saveType(context, type),
          ),
        ),
      ],
    );
  }

  Widget _row(
    BuildContext context, {
    required String label,
    required Widget child,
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
          child,
        ],
      ),
    );
  }
}
