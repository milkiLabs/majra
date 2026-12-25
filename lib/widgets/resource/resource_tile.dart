import 'dart:io';

import 'package:go_router/go_router.dart';
import 'package:majra/data/database.dart';
import 'package:majra/services/image_store.dart';
import 'package:majra/widgets/resource/resource_status_menu.dart';
import 'package:material_ui/material_ui.dart';

class ResourceTile extends StatelessWidget {
  const ResourceTile({
    super.key,
    required this.entry,
    required this.showSubject,
  });

  final ResourceEntry entry;
  final bool showSubject;

  @override
  Widget build(BuildContext context) {
    final (:resource, :subject) = entry;
    final details = [
      if (showSubject) subject.name,
      // TODO: show tags instead or url?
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
          showSubject
              ? '/resources/${resource.id}'
              : '/library/${subject.id}/resources/${resource.id}',
          extra: entry,
        ),
        trailing: ResourceStatusMenu(
          status: resource.status,
          onChanged: (status) => db.setStatus(resource.id, status),
        ),
      ),
    );
  }
}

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
    final fallback = Center(
      child: CircleAvatar(child: Icon(widget.resource.type.icon)),
    );

    return SizedBox.square(
      dimension: 56,
      child: FutureBuilder<File?>(
        future: _image,
        builder: (context, snapshot) {
          final file = snapshot.data;
          if (file == null) return fallback;

          return ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              file,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
            ),
          );
        },
      ),
    );
  }
}
