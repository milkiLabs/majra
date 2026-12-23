import 'package:material_ui/material_ui.dart';
import 'package:lessons_tracker/router.dart';
// import db provider to initialize the singleton instance of the database?
import 'package:lessons_tracker/database_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LessonsTrackerApp());
}

class LessonsTrackerApp extends StatelessWidget {
  const LessonsTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'Lessons Tracker',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF39796B)),
        useMaterial3: true,
      ),
      routerConfig: router,
    );
  }
}
