import 'dart:io';

import 'package:go_router/go_router.dart';
import 'package:majra/data/database.dart';
import 'package:majra/services/image_store.dart';
import 'package:majra/widgets/empty_state.dart';
import 'package:majra/widgets/watch.dart';
import 'package:material_ui/material_ui.dart';

/// Room at the bottom so the FAB never covers the last item.
const listPadding = EdgeInsets.fromLTRB(16, 16, 16, 96);

/// Resources grouped by status. Used by both Home and Subject pages.
class ResourceList extends StatefulWidget {
  const ResourceList({
    super.key,
    this.subjectId,
    this.statuses = ResourceStatus.values,
    required this.emptyTitle,
    required this.emptyHint,
  });

  /// Null lists every subject and shows the subject name on each item.
  final int? subjectId;

  final List<ResourceStatus> statuses;
  final String emptyTitle;
  final String emptyHint;

  @override
  State<ResourceList> createState() => _ResourceListState();
}

class _ResourceListState extends State<ResourceList> {
  static const _pageSize = 3;

  int _visibleCount = _pageSize;
  bool _loadingMore = false;
  List<ResourceEntry>? _cachedEntries;

  @override
  void didUpdateWidget(covariant ResourceList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.subjectId != widget.subjectId) {
      _visibleCount = _pageSize;
      _loadingMore = false;
      _cachedEntries = null;
    }
  }

  void _loadMore() {
    if (_loadingMore || _cachedEntries == null) return;
    setState(() {
      _loadingMore = true;
      _visibleCount += _pageSize;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isPaginated = widget.subjectId != null;
    // Keep one live query over the revealed prefix; the extra row is a lookahead.
    final queryLimit = isPaginated ? _visibleCount + 1 : null;

    return Watch<List<ResourceEntry>>(
      key: ValueKey(widget.subjectId),
      streamKey: queryLimit,
      stream: () =>
          db.watchResources(subjectId: widget.subjectId, limit: queryLimit),
      initialData: _cachedEntries,
      builder: (context, queryEntries) {
        final hasMore = isPaginated && queryEntries.length > _visibleCount;
        final entries = isPaginated
            ? queryEntries.take(_visibleCount).toList()
            : queryEntries;

        if (_loadingMore && entries.length > (_cachedEntries?.length ?? 0)) {
          _loadingMore = false;
        }
        _cachedEntries = entries;

        final groups = [
          for (final status in widget.statuses)
            (
              status: status,
              entries: entries
                  .where((entry) => entry.resource.status == status)
                  .toList(),
            ),
        ].where((group) => group.entries.isNotEmpty).toList();

        if (groups.isEmpty) {
          return EmptyState(
            icon: Icons.task_alt,
            title: widget.emptyTitle,
            hint: widget.emptyHint,
          );
        }

        final slivers = <Widget>[];
        for (var index = 0; index < groups.length; index++) {
          final group = groups[index];
          slivers.add(
            SliverPadding(
              padding: EdgeInsets.fromLTRB(20, index == 0 ? 24 : 8, 20, 8),
              sliver: SliverToBoxAdapter(
                child: Text(
                  group.status.label,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
          );
          slivers.add(
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.builder(
                itemCount: group.entries.length,
                itemBuilder: (context, itemIndex) {
                  final entry = group.entries[itemIndex];
                  return _ResourceTile(
                    key: ValueKey(entry.resource.id),
                    entry: entry,
                    showSubject: widget.subjectId == null,
                  );
                },
              ),
            ),
          );
        }

        if (hasMore || _loadingMore) {
          slivers.add(
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: _loadingMore
                      ? const CircularProgressIndicator()
                      : OutlinedButton(
                          onPressed: _loadMore,
                          child: const Text('Load more'),
                        ),
                ),
              ),
            ),
          );
        }
        slivers.add(const SliverToBoxAdapter(child: SizedBox(height: 96)));

        return CustomScrollView(slivers: slivers);
      },
    );
  }
}

/// The resource image, or its type icon when there is none or it fails to load.
class _Thumbnail extends StatefulWidget {
  const _Thumbnail({required this.resource});

  final Resource resource;

  @override
  State<_Thumbnail> createState() => _ThumbnailState();
}

class _ThumbnailState extends State<_Thumbnail> {
  late final Future<File?>? _image = switch (widget.resource.imageUrl) {
    final url? => resourceImage(widget.resource.id, url),
    null => null,
  };

  @override
  Widget build(BuildContext context) {
    final icon = Center(
      child: CircleAvatar(child: Icon(widget.resource.type.icon)),
    );

    return SizedBox.square(
      dimension: 56,
      child: FutureBuilder<File?>(
        future: _image,
        builder: (context, snapshot) {
          final file = snapshot.data;
          if (file == null) return icon;

          return ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              file,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => icon,
            ),
          );
        },
      ),
    );
  }
}

class _ResourceTile extends StatelessWidget {
  const _ResourceTile({
    super.key,
    required this.entry,
    required this.showSubject,
  });

  final ResourceEntry entry;
  final bool showSubject;

  Future<void> _delete(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final resource = entry.resource;
    final tagNames = await db.getTagNamesForResource(resource.id);

    await db.deleteResource(resource.id);
    final snackBar = messenger.showSnackBar(
      SnackBar(
        content: Text('Deleted "${resource.title}"'),
        persist: false,
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            await db.restoreResource(resource);
            await db.setResourceTags(resource.id, tagNames);
          },
        ),
      ),
    );

    // The image is kept until undo is no longer possible.
    if (await snackBar.closed != SnackBarClosedReason.action) {
      await deleteResourceImage(resource.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (:resource, :subject) = entry;
    final details = [
      if (showSubject) subject.name,
      if (resource.url.isNotEmpty) resource.url,
    ].join(' · ');

    return Card(
      child: ListTile(
        leading: _Thumbnail(resource: resource),
        title: Text(resource.title),
        subtitle: details.isEmpty
            ? null
            : Text(details, maxLines: 1, overflow: TextOverflow.ellipsis),
        onTap: () => context.push(
          '/library/${subject.id}/resources/${resource.id}',
          extra: entry,
        ),
        trailing: PopupMenuButton<void>(
          itemBuilder: (_) => [
            for (final status in ResourceStatus.values)
              CheckedPopupMenuItem<void>(
                checked: status == resource.status,
                onTap: () => db.setStatus(resource.id, status),
                child: Text(status.label),
              ),
            const PopupMenuDivider(),
            PopupMenuItem<void>(
              onTap: () => _delete(context),
              child: const Text('Delete'),
            ),
          ],
        ),
      ),
    );
  }
}
