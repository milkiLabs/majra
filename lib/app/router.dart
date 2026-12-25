import 'dart:ui' show PointerDeviceKind;

import 'package:go_router/go_router.dart';
import 'package:majra/data/database.dart';
import 'package:majra/pages/home_page.dart';
import 'package:majra/pages/library_page.dart';
import 'package:majra/pages/resource_page/resource_page.dart';
import 'package:majra/pages/subject_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:swipeable_page_route/swipeable_page_route.dart';

Page<void> _resourcePage(
  GoRouterState state, {
  required bool updateSubjectRouteOnChange,
}) {
  final resourceId = int.parse(state.pathParameters['resourceId']!);
  final extra = state.extra;
  final entry = extra is ResourceEntry ? extra : null;

  return SwipeablePage<void>(
    key: state.pageKey,
    builder: (_) => ResourcePage(
      key: ValueKey(resourceId),
      resourceId: resourceId,
      initialEntry: entry?.resource.id == resourceId ? entry : null,
      updateSubjectRouteOnChange: updateSubjectRouteOnChange,
    ),
  );
}

// GoRouter configuration
final router = GoRouter(
  routes: [
    StatefulShellRoute(
      builder: (_, _, shell) => shell,
      navigatorContainerBuilder: (_, shell, children) =>
          _AppShell(shell: shell, children: children),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) => const HomePage(),
              routes: [
                GoRoute(
                  path: 'resources/:resourceId',
                  pageBuilder: (_, state) =>
                      _resourcePage(state, updateSubjectRouteOnChange: false),
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          // Build the library up front, so it isn't blank on the first swipe.
          preload: true,
          routes: [
            GoRoute(
              path: '/library',
              builder: (_, _) => const LibraryPage(),
              routes: [
                GoRoute(
                  path: ':subjectId',
                  pageBuilder: (_, state) {
                    final id = int.parse(state.pathParameters['subjectId']!);
                    final (subject, initialResources) = switch (state.extra) {
                      Subject subject => (subject, null),
                      ResourceEntry entry => (entry.subject, null),
                      SubjectExtra extra => (extra.subject, extra.resources),
                      _ => (null, null),
                    };

                    return SwipeablePage(
                      key: state.pageKey,
                      builder: (_) => SubjectPage(
                        key: ValueKey(id),
                        subjectId: id,
                        initialSubject: subject?.id == id ? subject : null,
                        initialResources: subject?.id == id
                            ? initialResources
                            : null,
                      ),
                    );
                  },
                  routes: [
                    GoRoute(
                      path: 'resources/:resourceId',
                      pageBuilder: (_, state) => _resourcePage(
                        state,
                        updateSubjectRouteOnChange: true,
                      ),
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

class _AppShell extends StatefulWidget {
  const _AppShell({required this.shell, required this.children});

  final StatefulNavigationShell shell;
  final List<Widget> children;

  @override
  State<_AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<_AppShell> {
  late final _controller = PageController(
    initialPage: widget.shell.currentIndex,
  );

  // Highlighted tab. It can change before the branch does, during a swipe.
  late int _selectedIndex = widget.shell.currentIndex;

  @override
  void didUpdateWidget(_AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    final index = widget.shell.currentIndex;
    if (index == oldWidget.shell.currentIndex) return;
    _selectedIndex = index;

    // The tab changed from the nav bar or a route, so move the PageView.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      if (_controller.page?.round() == index) return;
      _controller.animateToPage(
        index,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Switch branch only once a swipe has settled, not halfway through it.
  bool _onScrollEnd(ScrollEndNotification notification) {
    if (notification.depth != 0) return false; // Ignore scrolls inside pages.
    final index = _controller.page!.round();
    if (index != widget.shell.currentIndex) widget.shell.goBranch(index);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    final path = router.routerDelegate.currentConfiguration.uri.path;
    // Deeper in a stack, a horizontal swipe means "back", not "change tab".
    final atRoot = path == '/' || path == '/library';

    return Scaffold(
      // Keep the shell and bottom bar pinned when a dialog opens the keyboard.
      resizeToAvoidBottomInset: false,
      body: NotificationListener<ScrollEndNotification>(
        onNotification: _onScrollEnd,
        child: PageView(
          controller: _controller,
          onPageChanged: (index) => setState(() => _selectedIndex = index),
          // Also allow dragging with a mouse (desktop and web).
          scrollBehavior: ScrollConfiguration.of(context).copyWith(
            dragDevices: PointerDeviceKind.values.toSet(),
            scrollbars: false,
          ),
          physics: atRoot ? null : const NeverScrollableScrollPhysics(),
          children: widget.children,
        ),
      ),
      bottomNavigationBar: NavigationBar(
        maintainBottomViewPadding: true,
        selectedIndex: _selectedIndex,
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
