import 'package:majra/data/database.dart';
import 'package:majra/pages/resource_page/resource_details.dart';
import 'package:majra/widgets/watch.dart';
import 'package:material_ui/material_ui.dart';

class ResourcePage extends StatelessWidget {
  const ResourcePage({
    super.key,
    required this.resourceId,
    required this.updateSubjectRouteOnChange,
    this.initialEntry,
  });

  final int resourceId;
  final bool updateSubjectRouteOnChange;
  final ResourceEntry? initialEntry;

  @override
  Widget build(BuildContext context) {
    return Watch<ResourceEntry?>(
      key: ValueKey(resourceId),
      stream: () => db.watchResource(resourceId),
      initialData: initialEntry?.resource.id == resourceId
          ? initialEntry
          : null,
      builder: (context, entry) {
        if (entry == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Resource')),
            body: const Center(
              child: Text('This resource is no longer available.'),
            ),
          );
        }
        return ResourceDetails(
          entry: entry,
          updateSubjectRouteOnChange: updateSubjectRouteOnChange,
        );
      },
    );
  }
}
