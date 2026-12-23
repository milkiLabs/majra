import 'package:material_ui/material_ui.dart';
import 'package:lessons_tracker/app/router.dart';
import 'package:lessons_tracker/app/theme.dart';

void main() {
  runApp(const LessonsTrackerApp());
}

class LessonsTrackerApp extends StatelessWidget {
  const LessonsTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'Lessons Tracker',
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      routerConfig: router,
    );
  }
}
