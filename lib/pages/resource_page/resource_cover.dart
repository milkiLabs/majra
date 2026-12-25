import 'dart:io';

import 'package:majra/data/database.dart';
import 'package:majra/services/image_store.dart';
import 'package:material_ui/material_ui.dart';

class ResourceCover extends StatefulWidget {
  const ResourceCover({super.key, required this.resource});

  final Resource resource;

  @override
  State<ResourceCover> createState() => _ResourceCoverState();
}

class _ResourceCoverState extends State<ResourceCover> {
  late Future<File?>? _image = _loadImage();

  Future<File?>? _loadImage() {
    final imageUrl = widget.resource.imageUrl;
    return imageUrl == null
        ? null
        : resourceImage(widget.resource.id, imageUrl);
  }

  @override
  void didUpdateWidget(covariant ResourceCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resource.id != widget.resource.id ||
        oldWidget.resource.imageUrl != widget.resource.imageUrl) {
      _image = _loadImage();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_image == null) return const SizedBox.shrink();

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 220,
        width: double.infinity,
        child: FutureBuilder<File?>(
          future: _image,
          builder: (context, snapshot) {
            final file = snapshot.data;
            if (file == null) {
              return ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                child: Center(child: Icon(widget.resource.type.icon, size: 48)),
              );
            }
            return Image.file(
              file,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  Center(child: Icon(widget.resource.type.icon, size: 48)),
            );
          },
        ),
      ),
    );
  }
}
