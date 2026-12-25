import 'package:majra/data/database.dart';
import 'package:majra/pages/resource_page/new_resource_page.dart';
import 'package:majra/widgets/resource/resource_list.dart';
import 'package:material_ui/material_ui.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(title: const Text('Home')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openNewResourcePage(context),
        label: const Text('Add Resource'),
        icon: const Icon(Icons.add),
      ),
      body: const ResourceList(
        status: ResourceStatus.inProgress,
        emptyTitle: 'Nothing in progress',
        emptyHint: 'Resources marked as in progress will show up here.',
      ),
    );
  }
}
