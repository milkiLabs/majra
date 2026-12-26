import 'package:majra/data/database.dart';
import 'package:majra/dialogs/dialogs.dart';
import 'package:majra/pages/resource_page/new_resource_page.dart';
import 'package:majra/widgets/filter_sheet.dart';
import 'package:majra/widgets/resource/resource_list.dart';
import 'package:majra/widgets/watch.dart';
import 'package:material_ui/material_ui.dart';

typedef SubjectExtra = ({Subject subject, List<ResourceEntry>? resources});

class SubjectPage extends StatefulWidget {
  const SubjectPage({
    super.key,
    required this.subjectId,
    this.initialSubject,
    this.initialResources,
  });

  final int subjectId;
  final Subject? initialSubject;
  final List<ResourceEntry>? initialResources;

  @override
  State<SubjectPage> createState() => _SubjectPageState();
}

class _SubjectPageState extends State<SubjectPage> {
  late ResourceFilter _filter;

  @override
  void initState() {
    super.initState();
    _filter = ResourceFilter(subjectId: widget.subjectId);
  }

  @override
  void didUpdateWidget(covariant SubjectPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.subjectId != widget.subjectId) {
      _filter = _filter.copyWith(subjectId: () => widget.subjectId);
    }
  }

  bool get _hasAdditionalFilters => _filter.count > 1;

  void _applyFilter(ResourceFilter filter) {
    setState(
      () => _filter = filter.copyWith(subjectId: () => widget.subjectId),
    );
  }

  Future<void> _deleteSubject(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete subject?'),
        content: const Text(
          'Deleting this subject will permanently delete all its resources and their tag assignments. The tags themselves will remain.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete subject'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      try {
        await db.deleteSubject(widget.subjectId);

        if (context.mounted) {
          Navigator.pop(context);
        }
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not delete the subject. Please try again.'),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: Watch(
          stream: () => db.watchSubject(widget.subjectId),
          initialData: widget.initialSubject?.id == widget.subjectId
              ? widget.initialSubject
              : null,
          builder: (context, subject) => AppBar(
            title: Text(subject.name),
            actions: [
              IconButton(
                tooltip: 'Filter',
                icon: Badge(
                  isLabelVisible: _hasAdditionalFilters,
                  label: Text('${_filter.count - 1}'),
                  child: const Icon(Icons.filter_list),
                ),
                onPressed: () => showFilterSheet(
                  context,
                  filter: _filter,
                  fixedSubjectId: widget.subjectId,
                  onChanged: _applyFilter,
                ),
              ),
              IconButton(
                tooltip: 'Edit subject',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => showSubjectDialog(context, subject: subject),
              ),
              IconButton(
                tooltip: 'Delete subject',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _deleteSubject(context),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            openNewResourcePage(context, subjectId: widget.subjectId),
        icon: const Icon(Icons.add),
        label: const Text('Add resource'),
      ),
      body: ResourceList(
        filter: _filter,
        initialResources:
            !_hasAdditionalFilters &&
                (widget.initialResources?.every(
                      (entry) => entry.subject.id == widget.subjectId,
                    ) ??
                    false)
            ? widget.initialResources
            : null,
        emptyTitle: _hasAdditionalFilters
            ? 'No matching resources'
            : 'No resources yet',
        emptyHint: _hasAdditionalFilters
            ? 'Change or clear the filter.'
            : 'Add resources to this subject.',
      ),
    );
  }
}
