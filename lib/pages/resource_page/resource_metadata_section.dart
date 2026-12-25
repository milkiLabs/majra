import 'package:go_router/go_router.dart';
import 'package:majra/data/database.dart';
import 'package:majra/widgets/resource/resource_classification_fields.dart';
import 'package:majra/widgets/resource/resource_status_menu.dart';
import 'package:material_ui/material_ui.dart';

class ResourceMetadataSection extends StatelessWidget {
  const ResourceMetadataSection({
    super.key,
    required this.entry,
    required this.updateSubjectRouteOnChange,
  });

  final ResourceEntry entry;
  final bool updateSubjectRouteOnChange;

  Future<void> _runUpdate(
    BuildContext context,
    Future<void> Function() action, {
    VoidCallback? onSuccess,
  }) async {
    try {
      await action();
      onSuccess?.call();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update the resource.')),
        );
      }
    }
  }

  Future<void> _saveSubject(BuildContext context, Subject subject) async {
    if (subject.id == entry.subject.id) return;
    await _runUpdate(
      context,
      () => db.setClassification(
        entry.resource.id,
        subjectId: subject.id,
        type: entry.resource.type,
      ),
      onSuccess: () {
        if (!context.mounted || !updateSubjectRouteOnChange) return;
        final resource = entry.resource.copyWith(subjectId: subject.id);
        GoRouter.of(context).go(
          '/library/${subject.id}/resources/${resource.id}',
          extra: (resource: resource, subject: subject),
        );
      },
    );
  }

  Future<void> _saveType(BuildContext context, ResourceType type) async {
    if (type == entry.resource.type) return;
    await _runUpdate(
      context,
      () => db.setClassification(
        entry.resource.id,
        subjectId: entry.subject.id,
        type: type,
      ),
    );
  }

  Future<void> _saveStatus(BuildContext context, ResourceStatus status) async {
    if (status == entry.resource.status) return;
    await _runUpdate(context, () => db.setStatus(entry.resource.id, status));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _MetadataRow(
          label: 'Subject',
          child: ResourceSubjectMenu(
            subject: entry.subject,
            onChanged: (subject) => _saveSubject(context, subject),
          ),
        ),
        _MetadataRow(
          label: 'Type',
          child: ResourceTypeMenu(
            type: entry.resource.type,
            onChanged: (type) => _saveType(context, type),
          ),
        ),
        _MetadataRow(
          label: 'Status',
          child: ResourceStatusMenu(
            status: entry.resource.status,
            onChanged: (status) => _saveStatus(context, status),
          ),
        ),
      ],
    );
  }
}

class _MetadataRow extends StatelessWidget {
  const _MetadataRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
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
