import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The reels: the reader's pages, one above the other. The tabs are pages
/// too (side by side), so `find.byType(PageView)` alone may find those.
final reelPages = find.byWidgetPredicate((w) => w is PageView && w.scrollDirection == Axis.vertical, description: 'the reels');
