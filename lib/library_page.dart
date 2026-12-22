import 'package:lessons_tracker/database.dart';
import 'package:lessons_tracker/database_provider.dart';
import 'package:material_ui/material_ui.dart';

class LibraryPage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final db = DatabaseProvider.instance.database;
    return Scaffold(
      appBar: AppBar(title: const Text('Library')),
      body: StreamBuilder<List<Resource>>(
        stream: db.watchResources(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final resources = snapshot.data ?? [];
          if (resources.isEmpty) {
            return const Center(child: Text('No resources found.'));
          }

          return ListView.builder(
            itemCount: resources.length,
            itemBuilder: (context, index) {
              final resource = resources[index];

              return ListTile(
                leading: const Icon(Icons.link),
                title: Text(resource.title),
                subtitle: Text(
                  resource.url,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Text(resource.type),
              );
            },
          );
        },
      ),
    );
  }
}
