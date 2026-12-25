import 'dart:io';

import 'package:go_router/go_router.dart';
import 'package:majra/data/database.dart';
import 'package:majra/services/image_store.dart';
import 'package:majra/widgets/empty_state.dart';
import 'package:material_ui/material_ui.dart';

/// Room at the bottom so the FAB never covers the last item.
const listPadding = EdgeInsets.fromLTRB(16, 16, 16, 96);

/// Resources for a subject, or all resources when [subjectId] is null.
class ResourceList extends StatefulWidget {
  const ResourceList({
    super.key,
    this.subjectId,
    this.status,
    required this.emptyTitle,
    required this.emptyHint,
  });

  /// When null, lists every subject and shows the subject name on each item.
  final int? subjectId;
  final ResourceStatus? status;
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

  Stream<List<ResourceEntry>> _watchResources() => db.watchResources(
    subjectId: widget.subjectId,
    status: widget.status,
    limit: _queryLimit,
  );

  @override
  void initState() {
    super.initState();
    _stream = _watchResources();
  }

  @override
  void didUpdateWidget(covariant ResourceList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.subjectId != widget.subjectId ||
        oldWidget.status != widget.status) {
      _visibleCount = _pageSize;
      _stream = _watchResources();
    }
  }

  void _loadMore(
    List<ResourceEntry> entries,
    bool queryReady,
    int? queryLimit,
  ) {
    if (!queryReady ||
        queryLimit == null ||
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
      key: ValueKey((widget.subjectId, widget.status)),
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

        if (entries.isEmpty) {
          return EmptyState(
            icon: Icons.task_alt,
            title: widget.emptyTitle,
            hint: widget.emptyHint,
          );
        }

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverList.builder(
                itemCount: entries.length,
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  return _ResourceTile(
                    key: ValueKey(entry.resource.id),
                    entry: entry,
                    showSubject: widget.subjectId == null,
                  );
                },
              ),
            ),
            if (hasReadyNextPage)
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
            const SliverToBoxAdapter(child: SizedBox(height: 96)),
          ],
        );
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
        trailing: Row(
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
        ),
      ),
    );
  }
}
