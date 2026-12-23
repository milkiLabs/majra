import 'package:go_router/go_router.dart';
import 'package:lessons_tracker/pages/home_page.dart';
import 'package:lessons_tracker/pages/library_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lessons_tracker/pages/resource_page.dart';
import 'package:lessons_tracker/pages/subject_page.dart';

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

                    // The key resets page state when the subject changes.
                    return SubjectPage(key: ValueKey(id), subjectId: id);
                  },
                  routes: [
                    GoRoute(
                      path: 'resources/:resourceId',
                      builder: (_, state) {
                        final resourceId = int.parse(
                          state.pathParameters['resourceId']!,
                        );
                        return ResourcePage(
                          key: ValueKey(resourceId),
                          resourceId: resourceId,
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
