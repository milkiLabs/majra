import 'dart:async';

import 'package:majra/data/database.dart';
import 'package:majra/widgets/empty_state.dart';
import 'package:majra/widgets/resource/resource_tile.dart';
import 'package:material_ui/material_ui.dart';

/// Live list of filtered resources that grows one page at a time.
class PagedResourceList extends StatefulWidget {
  const PagedResourceList({super.key, required this.filter});

  final ResourceFilter filter;

  @override
  State<PagedResourceList> createState() => _PagedResourceListState();
}

class _PagedResourceListState extends State<PagedResourceList> {
  static const _pageSize = 30;
  // The next page is requested this many items before the end.
  static const _preloadDistance = 10;

  StreamSubscription<List<ResourceEntry>>? _subscription;
  int _limit = _pageSize;
  List<ResourceEntry>? _items;
  // The filter that _items belongs to.
  ResourceFilter? _shownFilter;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(PagedResourceList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.filter != oldWidget.filter) {
      _limit = _pageSize;
      _subscribe();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  // The old items stay on screen until the new ones arrive, so no spinner.
  void _subscribe() {
    final filter = widget.filter;
    _subscription?.cancel();
    _subscription = db
        .watchResources(
          subjectId: filter.subjectId,
          tagIds: filter.tagIds,
          type: filter.type,
          status: filter.status,
          limit: _limit,
        )
        .listen(
          (items) => setState(() {
            _items = items;
            _shownFilter = filter;
            _error = null;
          }),
          onError: (Object error) => setState(() => _error = error),
        );
  }

  void _loadMore() {
    // Fewer items than the limit: nothing left, or a page is still loading.
    if (_shownFilter != widget.filter || _items!.length < _limit) return;
    _limit += _pageSize;
    _subscribe();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) return Center(child: Text('Error: $_error'));

    final items = _items;
    if (items == null) return const SizedBox.shrink();

    if (items.isEmpty) {
      final filtered = !(_shownFilter?.isEmpty ?? true);
      return EmptyState(
        icon: Icons.library_books_outlined,
        title: filtered ? 'No matching resources' : 'No resources yet',
        hint: filtered
            ? 'Change or clear the filter.'
            : 'Add a resource to get started.',
      );
    }

    return ListView.builder(
      // A new filter starts at the top.
      key: ValueKey(_shownFilter),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      itemCount: items.length,
      itemBuilder: (context, index) {
        if (index >= items.length - _preloadDistance) _loadMore();
        final entry = items[index];
        return ResourceTile(
          key: ValueKey(entry.resource.id),
          entry: entry,
          showSubject: true,
        );
      },
    );
  }
}
