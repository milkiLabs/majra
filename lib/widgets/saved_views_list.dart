import 'package:majra/data/database.dart';
import 'package:majra/widgets/watch.dart';
import 'package:material_ui/material_ui.dart';

class SavedViewsList extends StatelessWidget {
  const SavedViewsList({
    super.key,
    required this.filter,
    required this.onApply,
    required this.onRename,
    required this.onDelete,
  });
  final ResourceFilter filter;
  final ValueChanged<ResourceFilter> onApply;
  final ValueChanged<SavedView> onRename;
  final ValueChanged<SavedView> onDelete;

  @override
  Widget build(BuildContext context) {
    return Watch<List<SavedView>>(
      stream: db.watchSavedViews,
      initialData: const [],
      builder: (context, views) {
        if (views.isEmpty) return const SizedBox.shrink();

        return SizedBox(
          height: 56,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              Padding(
                padding: const EdgeInsets.all(4),
                child: ChoiceChip(
                  label: const Text('All'),
                  selected: filter.isEmpty,
                  onSelected: (_) => onApply(const ResourceFilter()),
                ),
              ),
              for (final view in views)
                Padding(
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InputChip(
                        label: Text(view.name),
                        selected: filter == ResourceFilter.fromView(view),
                        onPressed: () => onApply(ResourceFilter.fromView(view)),
                      ),
                      PopupMenuButton<_SavedViewAction>(
                        tooltip: 'Saved view options',
                        onSelected: (action) {
                          switch (action) {
                            case _SavedViewAction.rename:
                              onRename(view);
                            case _SavedViewAction.delete:
                              onDelete(view);
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: _SavedViewAction.rename,
                            child: Text('Rename'),
                          ),
                          PopupMenuItem(
                            value: _SavedViewAction.delete,
                            child: Text('Delete'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

enum _SavedViewAction { rename, delete }
