import 'package:majra/data/database.dart';
import 'package:majra/widgets/empty_state.dart';
import 'package:majra/widgets/resource/resource_tile.dart';
import 'package:material_ui/material_ui.dart';

class ResourceList extends StatefulWidget {
  const ResourceList({
    super.key,
    this.filter = const ResourceFilter(),
    this.subjectId,
    this.status,
    this.initialResources,
    required this.emptyTitle,
    required this.emptyHint,
  });

  static const _pageSize = 3;
  static const initialQueryLimit = _pageSize * 2;

  /// Without a subject in the filter, each tile shows its subject name.
  final ResourceFilter filter;
  // Kept for existing callers. Prefer passing `filter` for new code.
  final int? subjectId;
  final ResourceStatus? status;
  final List<ResourceEntry>? initialResources;
  final String emptyTitle;
  final String emptyHint;

  @override
  State<ResourceList> createState() => _ResourceListState();
}

class _ResourceListState extends State<ResourceList> {
  int _visibleCount = ResourceList._pageSize;
  late Stream<List<ResourceEntry>> _resources;

  ResourceFilter get _filter => widget.filter == const ResourceFilter()
      ? ResourceFilter(subjectId: widget.subjectId, status: widget.status)
      : widget.filter;

  int get _queryLimit => _visibleCount + ResourceList._pageSize;

  Stream<List<ResourceEntry>> _watchResources() => db.watchResources(
    subjectId: _filter.subjectId,
    tagIds: _filter.tagIds,
    type: _filter.type,
    status: _filter.status,
    limit: _queryLimit,
  );

  @override
  void initState() {
    super.initState();
    _resources = _watchResources();
  }

  @override
  void didUpdateWidget(covariant ResourceList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_effectiveFilter(oldWidget) != _filter) {
      _visibleCount = ResourceList._pageSize;
      _resources = _watchResources();
    }
  }

  ResourceFilter _effectiveFilter(ResourceList widget) =>
      widget.filter == const ResourceFilter()
      ? ResourceFilter(subjectId: widget.subjectId, status: widget.status)
      : widget.filter;

  void _loadNextPage() {
    setState(() {
      _visibleCount += ResourceList._pageSize;
      _resources = _watchResources();
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ResourceEntry>>(
      key: ValueKey(_filter),
      stream: _resources,
      initialData: widget.initialResources,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }
        if (!snapshot.hasData) return const SizedBox.shrink();

        final queryEntries = snapshot.data!;
        final visibleEntries = queryEntries.take(_visibleCount).toList();
        final hasNextPage =
            (snapshot.connectionState != ConnectionState.waiting ||
                _visibleCount == ResourceList._pageSize) &&
            queryEntries.length > _visibleCount;

        if (visibleEntries.isEmpty) {
          return EmptyState(
            icon: Icons.bookmark_add,
            title: widget.emptyTitle,
            hint: widget.emptyHint,
          );
        }

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverList.builder(
                itemCount: visibleEntries.length,
                itemBuilder: (context, index) {
                  final entry = visibleEntries[index];
                  return ResourceTile(
                    key: ValueKey(entry.resource.id),
                    entry: entry,
                    showSubject: _filter.subjectId == null,
                  );
                },
              ),
            ),
            if (hasNextPage)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: OutlinedButton(
                      onPressed: _loadNextPage,
                      child: const Text('Load more'),
                    ),
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 96)),
          ],
        );
      },
    );
  }
}
