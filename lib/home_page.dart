import 'package:lessons_tracker/database.dart';
import 'package:lessons_tracker/dialogs.dart';
import 'package:lessons_tracker/widgets.dart';
import 'package:material_ui/material_ui.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showResourceDialog(context),
        label: const Text('Add Resource'),
        icon: const Icon(Icons.add),
      ),
      body: const ResourceList(
        statuses: [ResourceStatus.inProgress],
        emptyTitle: 'Nothing in progress',
        emptyHint: 'Queue a resource to see it here',
      ),
    );
  }
}
