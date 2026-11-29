import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/settings_provider.dart';
import '../../l10n/l10n.dart';
import '../../services/music.dart';
import '../../ui/haptics.dart';
import '../../ui/kit.dart';

/// Every track, to try one and keep it (from the music at the bottom of a
/// reel): a tap plays it at once, and the music goes on from it; a tap on
/// the one playing pauses or plays it. Previous, play/pause and next stay
/// on the reel.
Future<void> showMusicList(BuildContext context) => showKitSheet<void>(
      context,
      title: tr('Music'),
      subtitle: tr('Tap a track to hear it; it plays on from there'),
      builder: (_) => const MusicList(),
    );

class MusicList extends ConsumerWidget {
  const MusicList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kit = Kit.of(context);
    final music = ref.watch(musicProvider);
    final player = ref.read(musicProvider.notifier);
    final on = ref.watch(settingsProvider.select((s) => s.music));
    if (music.tracks.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(tr('There’s no music in the app yet: tracks added to its sounds folder play while you read.'), style: kit.caption),
      );
    }
    return KitGroup(children: [
      for (final (i, t) in music.tracks.indexed)
        Builder(builder: (context) {
          final current = i == music.index;
          final sounding = current && music.playing;
          return KitRow(
            icon: sounding ? Icons.graphic_eq_rounded : (current ? Icons.pause_rounded : Icons.play_arrow_rounded),
            iconColor: current ? kit.ink : kit.inkSoft,
            title: t.title,
            subtitle: t.artist,
            selected: current,
            chevron: false,
            value: current ? (sounding ? tr('Playing') : tr('Paused')) : null,
            onTap: () {
              Haptics.select();
              player.select(i);
              // Picking a track means wanting music (switched on after it
              // plays, so the setting doesn't start it a second time).
              if (!on) ref.read(settingsProvider.notifier).update((s) => s.copyWith(music: true));
            },
          );
        }),
    ]);
  }
}
