import 'package:material_ui/material_ui.dart';
import 'package:majra/app/router.dart';
import 'package:majra/app/theme.dart';

void main() {
  runApp(const MajraApp());
}

class MajraApp extends StatelessWidget {
  const MajraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'Majra',
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      routerConfig: router,
    );
  }
}
