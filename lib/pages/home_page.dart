import 'package:majra/data/database.dart';
import 'package:majra/pages/resource_page/new_resource_page.dart';
import 'package:majra/widgets/filter_sheet.dart';
import 'package:majra/widgets/resource/resource_list.dart';
import 'package:majra/widgets/watch.dart';
import 'package:material_ui/material_ui.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  ResourceFilter _filter = const ResourceFilter();

  void _apply(ResourceFilter filter) => setState(() => _filter = filter);

  Future<void> _saveView() async {
    var name = '';
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Save view'),
        content: TextField(
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Name',
            helperText: 'An existing name is replaced.',
          ),
          onChanged: (value) => name = value,
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, name),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    final trimmed = result?.trim() ?? '';
    if (trimmed.isNotEmpty) await db.saveView(trimmed, _filter);
  }

  Future<void> _deleteView(SavedView view) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete view "${view.name}"?'),
        content: const Text('Your resources are not affected.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) await db.deleteView(view.id);
  }

  Future<void> _renameView(SavedView view) async {
    var editedName = view.name;
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename saved view'),
        content: TextFormField(
          initialValue: view.name,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Name'),
          onChanged: (value) => editedName = value,
          onFieldSubmitted: (value) {
            final trimmed = value.trim();
            if (trimmed.isNotEmpty) Navigator.pop(context, trimmed);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final trimmed = editedName.trim();
              if (trimmed.isNotEmpty) Navigator.pop(context, trimmed);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    final name = result?.trim() ?? '';
    if (name.isEmpty || name == view.name) return;
    final renamed = await db.renameView(view.id, name);
    if (!renamed && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('A saved view named "$name" already exists.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: const Text('Home'),
        actions: [
          if (!_filter.isEmpty)
            IconButton(
              tooltip: 'Save view',
              icon: const Icon(Icons.bookmark_add_outlined),
              onPressed: _saveView,
            ),
          IconButton(
            tooltip: 'Filter',
            icon: Badge(
              isLabelVisible: !_filter.isEmpty,
              label: Text('${_filter.count}'),
              child: const Icon(Icons.filter_list),
            ),
            onPressed: () =>
                showFilterSheet(context, filter: _filter, onChanged: _apply),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openNewResourcePage(context),
        label: const Text('Add Resource'),
        icon: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          SavedViewsList(
            filter: _filter,
            onApply: _apply,
            onRename: _renameView,
            onDelete: _deleteView,
          ),
          Expanded(
            child: ResourceList(
              filter: _filter,
              emptyTitle: _filter.isEmpty
                  ? 'No resources yet'
                  : 'No matching resources',
              emptyHint: _filter.isEmpty
                  ? 'Add a resource to get started.'
                  : 'Change or clear the filter.',
            ),
          ),
        ],
      ),
    );
  }
}

class SavedViewsList extends StatelessWidget {
  const new({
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
