import 'package:majra/data/database.dart';
import 'package:majra/widgets/watch.dart';
import 'package:material_ui/material_ui.dart';

/// Changes apply immediately, so the list updates behind the sheet.
Future<void> showFilterSheet(
  BuildContext context, {
  required ResourceFilter filter,
  required ValueChanged<ResourceFilter> onChanged,
  int? fixedSubjectId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _FilterSheet(
      filter: filter,
      onChanged: onChanged,
      fixedSubjectId: fixedSubjectId,
    ),
  );
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.filter,
    required this.onChanged,
    this.fixedSubjectId,
  });

  final ResourceFilter filter;
  final ValueChanged<ResourceFilter> onChanged;
  final int? fixedSubjectId;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late ResourceFilter _filter = widget.filter;

  void _set(ResourceFilter filter) {
    setState(() => _filter = filter);
    widget.onChanged(filter);
  }

  Widget _section(String title, List<Widget> chips) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: chips),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, ValueChanged<bool> onSelected) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: onSelected,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.fixedSubjectId == null)
            Watch<List<Subject>>(
              stream: db.watchSubjects,
              initialData: const [],
              builder: (context, subjects) => _section('Subject', [
                for (final subject in subjects)
                  _chip(
                    subject.name,
                    _filter.subjectId == subject.id,
                    (on) => _set(
                      _filter.copyWith(subjectId: () => on ? subject.id : null),
                    ),
                  ),
              ]),
            ),
          Watch<List<Tag>>(
            stream: () => db.watchTagsMatching(''),
            initialData: const [],
            builder: (context, tags) => _section('Tags (match all)', [
              for (final tag in tags)
                _chip(
                  tag.name,
                  _filter.tagIds.contains(tag.id),
                  (on) => _set(
                    _filter.copyWith(
                      tagIds: on
                          ? {..._filter.tagIds, tag.id}
                          : _filter.tagIds.difference({tag.id}),
                    ),
                  ),
                ),
            ]),
          ),
          _section('Type', [
            for (final type in ResourceType.values)
              _chip(
                type.label,
                _filter.type == type,
                (on) => _set(_filter.copyWith(type: () => on ? type : null)),
              ),
          ]),
          _section('Status', [
            for (final status in ResourceStatus.values)
              _chip(
                status.label,
                _filter.status == status,
                (on) =>
                    _set(_filter.copyWith(status: () => on ? status : null)),
              ),
          ]),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed:
                  _filter == ResourceFilter(subjectId: widget.fixedSubjectId)
                  ? null
                  : () =>
                        _set(ResourceFilter(subjectId: widget.fixedSubjectId)),
              child: const Text('Clear all'),
            ),
          ),
        ],
      ),
    );
  }
}
