import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/l10n.dart';
import '../../ui/chunky.dart';
import '../../ui/dewey.dart';
import '../../ui/haptics.dart';
import '../../ui/kit.dart';
import '../../ui/library_palette.dart';

/// A mood's name, for the chips on [MeetDeweyScreen].
String deweyMoodName(DeweyMood mood) => switch (mood) {
      DeweyMood.proud => tr('Proud'),
      DeweyMood.pleased => tr('Pleased'),
      DeweyMood.motivated => tr('Motivated'),
      DeweyMood.expectant => tr('Waiting'),
      DeweyMood.worried => tr('Worried'),
      DeweyMood.stern => tr('Stern'),
      DeweyMood.angry => tr('Angry'),
      DeweyMood.heartbroken => tr('Heartbroken'),
      DeweyMood.sleepy => tr('Sleepy'),
      DeweyMood.dusty => tr('Dusty'),
      DeweyMood.celebrating => tr('Celebrating'),
      DeweyMood.wise => tr('Wise'),
    };

/// What Dewey says in each mood (docs/DESIGN_LANGUAGE.md §2).
String deweyMoodLine(DeweyMood mood) => switch (mood) {
      DeweyMood.proud => tr('Goal done. Don’t let it go to your head.'),
      DeweyMood.pleased => tr('Better. Keep going.'),
      DeweyMood.motivated => tr('Up. Books won’t read themselves.'),
      DeweyMood.expectant => tr('Almost reading time. I’m counting.'),
      DeweyMood.worried => tr('Your streak is wobbling.'),
      DeweyMood.stern => tr('Shh! That’s not reading. Slow down.'),
      DeweyMood.angry => tr('I bookmarked yesterday for you. You owe me.'),
      DeweyMood.heartbroken => tr('Your streak is gone. I need a minute.'),
      DeweyMood.sleepy => tr('Bed. The book will be here tomorrow.'),
      DeweyMood.dusty => tr('Zzz…'),
      DeweyMood.celebrating => tr('A whole book. I’m not crying. It’s dust.'),
      DeweyMood.wise => tr('“Sanguine”: optimistic. Unlike me about your weekend.'),
    };

/// Meet Dewey, Cloro's librarian (Settings → About): every mood he has,
/// and what he says in each. Tap him for the next one.
class MeetDeweyScreen extends StatefulWidget {
  const MeetDeweyScreen({super.key});

  @override
  State<MeetDeweyScreen> createState() => _MeetDeweyScreenState();
}

class _MeetDeweyScreenState extends State<MeetDeweyScreen> {
  DeweyMood _mood = DeweyMood.motivated;

  void _show(DeweyMood mood) => setState(() => _mood = mood);

  @override
  Widget build(BuildContext context) {
    final pal = LibraryPalette.of(context);
    return Scaffold(
      backgroundColor: pal.page,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: KitIconButton(icon: Icons.arrow_back_rounded, semanticLabel: tr('Back'), glass: false, onPressed: () => context.pop()),
            ),
            const SizedBox(height: 4),
            Semantics(header: true, child: Text(tr('Meet Dewey'), style: displayStyle(34, color: pal.text))),
            const SizedBox(height: 6),
            Text(tr('Head librarian. He keeps track of your reading, and he isn’t shy about it.'), style: uiStyle(16, color: pal.textSoft)),
            const SizedBox(height: 16),
            Center(
              child: GestureDetector(
                onTap: () {
                  Haptics.tap();
                  _show(DeweyMood.values[(_mood.index + 1) % DeweyMood.values.length]);
                },
                child: DeweyView(mood: _mood, size: 230, speaking: true),
              ),
            ),
            const SizedBox(height: 8),
            Center(child: SpeechBubble(text: deweyMoodLine(_mood), tail: BubbleTail.down, maxWidth: 320)),
            const SizedBox(height: 20),
            Wrap(spacing: 8, runSpacing: 10, children: [
              for (final m in DeweyMood.values) ChunkyChip(label: deweyMoodName(m), selected: m == _mood, onTap: () => _show(m)),
            ]),
            const SizedBox(height: 24),
            ChunkyButton(label: tr('Read with Dewey'), onPressed: () => context.go('/reading')),
          ],
        ),
      ),
    );
  }
}
