import 'dart:io';

import 'package:go_router/go_router.dart';
import 'package:majra/data/database.dart';
import 'package:majra/services/image_store.dart';
import 'package:majra/widgets/empty_state.dart';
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
  late Stream<List<ResourceEntry>> _stream;

  int? get _queryLimit =>
      widget.subjectId == null ? null : _visibleCount + _pageSize + 1;

  Stream<List<ResourceEntry>> _watchResources() =>
      db.watchResources(subjectId: widget.subjectId, limit: _queryLimit);

  @override
  void initState() {
    super.initState();
    _stream = _watchResources();
  }

  @override
  void didUpdateWidget(covariant ResourceList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.subjectId != widget.subjectId) {
      _visibleCount = _pageSize;
      _stream = _watchResources();
    }
  }

  void _loadMore(List<ResourceEntry> entries, bool queryReady, int queryLimit) {
    if (!queryReady ||
        queryLimit != _queryLimit ||
        entries.length <= _visibleCount) {
      return;
    }
    final hasFullPage = entries.length >= _visibleCount + _pageSize;
    final reachedEnd = entries.length < queryLimit;
    if (!hasFullPage && !reachedEnd) return;

    setState(() {
      _visibleCount += _pageSize;
      _stream = _watchResources();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isPaginated = widget.subjectId != null;

    return StreamBuilder<List<ResourceEntry>>(
      key: ValueKey(widget.subjectId),
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }
        if (!snapshot.hasData &&
            snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final queryEntries = snapshot.data as List<ResourceEntry>;
        final queryReady = snapshot.connectionState != ConnectionState.waiting;
        final queryLimit = _queryLimit;
        final hasReadyNextPage =
            isPaginated &&
            queryReady &&
            queryLimit != null &&
            queryEntries.length > _visibleCount &&
            (queryEntries.length >= _visibleCount + _pageSize ||
                queryEntries.length < queryLimit);
        final entries = isPaginated
            ? queryEntries.take(_visibleCount).toList()
            : queryEntries;

        final isSubjectList = widget.subjectId != null;
        final groups = isSubjectList
            ? const <({ResourceStatus status, List<ResourceEntry> entries})>[]
            : [
                for (final status in widget.statuses)
                  (
                    status: status,
                    entries: entries
                        .where((entry) => entry.resource.status == status)
                        .toList(),
                  ),
              ].where((group) => group.entries.isNotEmpty).toList();

        if (entries.isEmpty || (!isSubjectList && groups.isEmpty)) {
          return EmptyState(
            icon: Icons.task_alt,
            title: widget.emptyTitle,
            hint: widget.emptyHint,
          );
        }

        final slivers = <Widget>[];
        if (isSubjectList) {
          slivers.add(
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverList.builder(
                itemCount: entries.length,
                itemBuilder: (context, index) => _ResourceTile(
                  key: ValueKey(entries[index].resource.id),
                  entry: entries[index],
                  showSubject: false,
                  showStatusPill: true,
                ),
              ),
            ),
          );
        } else {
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
                      showSubject: true,
                      showStatusPill: false,
                    );
                  },
                ),
              ),
            );
          }
        }

        if (hasReadyNextPage) {
          slivers.add(
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: OutlinedButton(
                    onPressed: () =>
                        _loadMore(queryEntries, queryReady, queryLimit),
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

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final ResourceStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (background, foreground) = switch (status) {
      ResourceStatus.inProgress => (
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      ResourceStatus.later => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
      ResourceStatus.completed => (
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              status.label,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: foreground),
            ),
            const SizedBox(width: 2),
            Icon(Icons.arrow_drop_down, color: foreground, size: 18),
          ],
        ),
      ),
    );
  }
}

class _ResourceTile extends StatelessWidget {
  const _ResourceTile({
    super.key,
    required this.entry,
    required this.showSubject,
    required this.showStatusPill,
  });

  final ResourceEntry entry;
  final bool showSubject;
  final bool showStatusPill;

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
        trailing: showStatusPill
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PopupMenuButton<ResourceStatus>(
                    tooltip: 'Change status',
                    onSelected: (status) => db.setStatus(resource.id, status),
                    itemBuilder: (_) => [
                      for (final status in ResourceStatus.values)
                        CheckedPopupMenuItem<ResourceStatus>(
                          value: status,
                          checked: status == resource.status,
                          child: Text(status.label),
                        ),
                    ],
                    child: _StatusPill(status: resource.status),
                  ),
                  IconButton(
                    tooltip: 'Delete resource',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(context),
                  ),
                ],
              )
            : PopupMenuButton<void>(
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
