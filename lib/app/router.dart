import 'package:go_router/go_router.dart';
import 'package:majra/data/database.dart';
import 'package:majra/pages/home_page.dart';
import 'package:majra/pages/library_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:majra/pages/resource_page.dart';
import 'package:majra/pages/subject_page.dart';

// GoRouter configuration
final router = GoRouter(
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => _AppShell(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [GoRoute(path: '/', builder: (_, _) => const HomePage())],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/library',
              builder: (_, _) => LibraryPage(),
              routes: [
                GoRoute(
                  path: ':subjectId',
                  builder: (_, state) {
                    final id = int.parse(state.pathParameters['subjectId']!);
                    final extra = state.extra;
                    final subject = switch (extra) {
                      Subject subject => subject,
                      ResourceEntry entry => entry.subject,
                      _ => null,
                    };

                    // The key resets page state when the subject changes.
                    return SubjectPage(
                      key: ValueKey(id),
                      subjectId: id,
                      initialSubject: subject?.id == id ? subject : null,
                    );
                  },
                  routes: [
                    GoRoute(
                      path: 'resources/:resourceId',
                      builder: (_, state) {
                        final resourceId = int.parse(
                          state.pathParameters['resourceId']!,
                        );
                        final extra = state.extra;
                        final entry = extra is ResourceEntry ? extra : null;

                        return ResourcePage(
                          key: ValueKey(resourceId),
                          resourceId: resourceId,
                          initialEntry: entry?.resource.id == resourceId
                              ? entry
                              : null,
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);

class _AppShell extends StatelessWidget {
  const _AppShell({required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (index) =>
            shell.goBranch(index, initialLocation: index == shell.currentIndex),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(
            icon: Icon(Icons.library_books_outlined),
            label: 'Library',
          ),
        ],
      ),
    );
  }
}
