import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/book.dart';
import '../../data/library.dart';
import '../../data/settings.dart';
import '../../data/settings_provider.dart';
import '../../ui/kit.dart';
import '../../l10n/l10n.dart';

/// ≤ 60 seconds to the first card: a welcome, pick interests, then straight
/// into a starter book. The daily goal is asked later, after the first cards;
/// each book opens on a picture of its own. Onboarding wears the app's light
/// or dark theme; pictures belong to reading.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _step = 0;
  final Set<String> _interests = {};
  bool _starting = false;

  /// The first book couldn't be prepared: said, with Try again and the Library.
  bool _failed = false;

  static const _options = readingGenres;

  Future<void> _start() async {
    setState(() {
      _starting = true;
      _failed = false;
    });
    final library = ref.read(libraryProvider.notifier);
    BookMeta? starter;
    try {
      starter = await library.ensureStarterBook() ?? library.current;
    } catch (e) {
      debugPrint('Starter book: $e');
      if (mounted) {
        setState(() {
          _starting = false;
          _failed = true;
        });
      }
      return;
    }
    _finish();
    if (!mounted) return;
    // Straight into the first book, in the Reading tab.
    context.go(starter != null ? '/read/${starter.id}' : '/library');
  }

  void _finish() => ref.read(settingsProvider.notifier).update(
        (s) => s.copyWith(onboardingDone: true, interests: _interests.toList()),
      );

  /// Where you are: a way back, and which step of how many.
  Widget _top(Kit kit, {required bool back}) => Row(children: [
        if (back)
          KitIconButton(icon: Icons.arrow_back_rounded, semanticLabel: tr('Back'), glass: false, onPressed: () => setState(() => _step = 0))
        else
          const SizedBox(height: 48),
        const Spacer(),
        Text(tr('{n} of {total}', {'n': _step + 1, 'total': 2}), style: kit.caption),
      ]);

  @override
  Widget build(BuildContext context) {
    final kit = Kit.of(context);
    final titleStyle = kit.display;
    final bodyStyle = kit.body.copyWith(fontSize: 17, color: kit.inkSoft);
    Widget primary(String label, VoidCallback? onPressed) => KitButton(label: label, expand: true, onPressed: onPressed);

    final steps = [
      // 1. Welcome
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _top(kit, back: false),
        const Spacer(),
        const CloroLogo(size: 56, wordmark: true),
        const SizedBox(height: 28),
        Text(tr('Scroll books\nlike reels.'), style: titleStyle),
        const SizedBox(height: 14),
        Text(tr('Real books in short, beautiful cards. A few calm minutes a day, and a habit that sticks.'), style: bodyStyle),
        const SizedBox(height: 32),
        primary(tr('Get started'), () => setState(() => _step = 1)),
      ]),
      // 2. Interests
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _top(kit, back: !_starting),
        const Spacer(),
        Text(tr('What do you like to read?'), style: titleStyle),
        const SizedBox(height: 8),
        Text(tr('Pick up to 3. We’ll start you with a short classic.'), style: bodyStyle),
        const SizedBox(height: 20),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final o in _options)
            KitChip(
              label: tr(o),
              selected: _interests.contains(o),
              // Up to 3, as on the profile.
              onTap: !_interests.contains(o) && _interests.length >= 3
                  ? null
                  : () => setState(() => _interests.contains(o) ? _interests.remove(o) : _interests.add(o)),
            ),
        ]),
        const SizedBox(height: 28),
        if (_failed) ...[
          Text(tr('Couldn’t prepare your first book. Try again, or pick one in the Library.'), style: kit.body.copyWith(color: kit.danger)),
          const SizedBox(height: 12),
        ],
        primary(_starting ? tr('Preparing your first cards…') : (_failed ? tr('Try again') : tr('Start reading')), _starting ? null : _start),
        if (_failed) ...[
          const SizedBox(height: 8),
          KitButton.ghost(
            label: tr('Go to Library'),
            expand: true,
            onPressed: () {
              _finish();
              context.go('/library');
            },
          ),
        ],
      ]),
    ];

    return AnnotatedRegion(
      value: kit.statusBar,
      child: Scaffold(
        backgroundColor: kit.base,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              child: KeyedSubtree(key: ValueKey(_step), child: steps[_step]),
            ),
          ),
        ),
      ),
    );
  }
}
