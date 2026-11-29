import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Holds the tabs still while something on screen needs sideways drags (a
/// highlight being adjusted on a reel).
class TabSwipeLock extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool locked) {
    if (ref.mounted && state != locked) state = locked;
  }
}

final tabSwipeLockProvider = NotifierProvider<TabSwipeLock, bool>(TabSwipeLock.new);

/// The tabs side by side, as pages: a sideways swipe anywhere (a reel's own
/// swipes are up and down) moves to the next or previous tab, following the
/// finger, and the dock follows. A tab picked in the dock, a link or Back
/// goes straight there. Things that scroll sideways inside a tab (the row of
/// pictures, chips, the Profile's days) keep their own swipes.
///
/// Each tab keeps its state (and its place) when another is shown, as with
/// the dock alone; only the one on screen has its tickers running, which is
/// how the reader knows it's out of sight.
class SwipeTabs extends ConsumerStatefulWidget {
  const SwipeTabs({super.key, required this.shell, required this.children});

  final StatefulNavigationShell shell;

  /// The branch navigators, in tab order.
  final List<Widget> children;

  @override
  ConsumerState<SwipeTabs> createState() => _SwipeTabsState();
}

class _SwipeTabsState extends ConsumerState<SwipeTabs> {
  late final PageController _pages = PageController(initialPage: widget.shell.currentIndex);

  /// A swipe is under way (or settling): the tab changes when it rests.
  bool _swiping = false;

  @override
  void didUpdateWidget(SwipeTabs old) {
    super.didUpdateWidget(old);
    final index = widget.shell.currentIndex;
    if (_swiping || !_pages.hasClients) return;
    // Picked in the dock, a link or Back: straight there, no slide across
    // the tabs in between.
    if ((_pages.page ?? index.toDouble()).round() != index) _pages.jumpToPage(index);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    if (n is ScrollStartNotification && n.dragDetails != null) _swiping = true;
    if (n is ScrollEndNotification) {
      _swiping = false;
      final page = (_pages.page ?? widget.shell.currentIndex.toDouble()).round();
      if (page != widget.shell.currentIndex) widget.shell.goBranch(page);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.shell.currentIndex;
    final locked = ref.watch(tabSwipeLockProvider);
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: PageView(
        controller: _pages,
        physics: locked ? const NeverScrollableScrollPhysics() : const PageScrollPhysics(parent: ClampingScrollPhysics()),
        children: [
          for (final (i, child) in widget.children.indexed) TickerMode(enabled: i == current, child: child),
        ],
      ),
    );
  }
}
