import 'package:flutter/material.dart';

import '../../ui/kit.dart';
import '../../ui/motion.dart';
import '../../l10n/l10n.dart';

/// Another reader's picture: their emoji, or their initial. (Photos stay on
/// their own phone.)
class PersonAvatar extends StatelessWidget {
  const PersonAvatar({super.key, required this.name, this.emoji = '', this.size = 40});

  final String name;
  final String emoji;
  final double size;

  @override
  Widget build(BuildContext context) {
    final kit = Kit.of(context);
    final n = name.trim();
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: ColoredBox(
          color: kit.field,
          child: Center(
            child: emoji.isNotEmpty
                ? Text(emoji, style: TextStyle(fontSize: size * 0.5))
                : Text(n.isEmpty || n == 'Reader' ? '📖' : n.characters.first.toUpperCase(),
                    style: kit.title.copyWith(color: kit.ink, fontSize: size * 0.42)),
          ),
        ),
      ),
    );
  }
}

/// A figure under a profile's name (followers, a streak, books…), Strava
/// style; tapping it opens what it counts.
typedef ProfileStat = ({String value, String label, VoidCallback? onTap});

/// A profile's header, Strava-style (Cloro plan §11), for yours and other
/// readers':
///
/// ```
/// [ photo ]  Name
///            (she/her)
///  12        3        40
///  streak  | books  | reading days      (followers and following when known)
///
/// Short bio
/// [cover] Reading now                   >
///         Pride and Prejudice · 12 %
/// (Fantasy) (History) (Poetry)
/// [ actions ]
/// ```
///
/// Each group has room around it; counts that aren't known (offline) are
/// left out rather than shown as false zeros.
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.avatar,
    required this.name,
    this.pronouns = '',
    this.stats = const [],
    this.bio = '',
    this.onAddBio,
    this.reading,
    this.readingCover,
    this.readingProgress,
    this.onReading,
    this.genres = const [],
    this.extra,
    this.actions = const [],
  });

  final Widget avatar;
  final String name;
  final String pronouns;

  /// Up to 3 figures under the name.
  final List<ProfileStat> stats;
  final String bio;

  /// Your own profile with no bio yet: a gentle prompt instead.
  final VoidCallback? onAddBio;
  final String? reading;

  /// The book's cover beside "Reading now", and how far into it.
  final Widget? readingCover;
  final double? readingProgress;
  final VoidCallback? onReading;

  /// Up to 3 are shown.
  final List<String> genres;

  /// A line under the name (e.g. "Follows you").
  final Widget? extra;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final kit = Kit.of(context);
    final shown = genres.take(3).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        avatar,
        const SizedBox(width: 18),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: kit.title.copyWith(fontSize: 21, height: 1.2)),
            if (pronouns.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              _Pill(text: pronouns.trim()),
            ],
            if (extra != null) ...[const SizedBox(height: 6), extra!],
          ]),
        ),
      ]),
      if (stats.isNotEmpty) ...[
        const SizedBox(height: 18),
        _StatRow(stats: stats.take(3).toList()),
      ],
      const SizedBox(height: 18),
      if (bio.trim().isNotEmpty)
        Text(bio.trim(), style: kit.body.copyWith(height: 1.45))
      else if (onAddBio != null)
        _Tappable(onTap: onAddBio, child: Text(tr('Add a bio: what you love to read, and why'), style: kit.caption)),
      if (reading != null && reading!.isNotEmpty) ...[
        const SizedBox(height: 14),
        _ReadingRow(title: reading!, cover: readingCover, progress: readingProgress, onTap: onReading),
      ],
      if (shown.isNotEmpty) ...[
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final g in shown) _Pill(text: tr(g), large: true)]),
      ],
      if (actions.isNotEmpty) ...[
        const SizedBox(height: 18),
        Row(children: [
          for (final (i, a) in actions.indexed) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: a)],
        ]),
      ],
    ]);
  }
}

/// A line of text you can tap, with a touch target at least 48 dp tall.
class _Tappable extends StatelessWidget {
  const _Tappable({required this.onTap, required this.child});
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => KitPressable(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Align(alignment: AlignmentDirectional.centerStart, child: child),
        ),
      );
}

/// Pronouns or a genre: a small outlined pill.
class _Pill extends StatelessWidget {
  const _Pill({required this.text, this.large = false});
  final String text;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final kit = Kit.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(border: Border.all(color: kit.stroke), borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: large ? 12 : 9, vertical: large ? 6 : 3),
        child: Text(text, style: kit.caption.copyWith(fontSize: large ? 13 : 12, color: large ? kit.ink : null)),
      ),
    );
  }
}

/// The figures under the name, side by side with a hairline between them.
class _StatRow extends StatelessWidget {
  const _StatRow({required this.stats});
  final List<ProfileStat> stats;

  @override
  Widget build(BuildContext context) {
    final kit = Kit.of(context);
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, st) in stats.indexed) ...[
          if (i > 0) VerticalDivider(width: 1, thickness: 1, color: kit.stroke),
          Expanded(
            child: KitPressable(
              onTap: st.onTap,
              semanticLabel: '${st.value} ${st.label}',
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(children: [
                  KitCountUp(st.value, style: kit.title.copyWith(fontSize: 19)),
                  const SizedBox(height: 2),
                  Text(st.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: kit.caption.copyWith(fontSize: 12.5)),
                ]),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

/// "Reading now": the cover, the title and how far in, and a way there.
class _ReadingRow extends StatelessWidget {
  const _ReadingRow({required this.title, this.cover, this.progress, this.onTap});
  final String title;
  final Widget? cover;
  final double? progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final kit = Kit.of(context);
    final p = progress;
    return KitPressable(
      onTap: onTap,
      semanticLabel: [
        tr('Reading now: {title}', {'title': title}),
        if (p != null) tr('{percent}% read', {'percent': (p * 100).round()}),
      ].join(', '),
      excludeSemantics: true,
      child: Row(children: [
        SizedBox(
          width: 40,
          height: 56,
          child: cover ??
              DecoratedBox(
                decoration: BoxDecoration(color: kit.field, borderRadius: BorderRadius.circular(6)),
                child: const Center(child: Text('📖', style: TextStyle(fontSize: 20))),
              ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('Reading now'), style: kit.caption.copyWith(fontSize: 12.5)),
            const SizedBox(height: 2),
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: kit.body.copyWith(fontWeight: FontWeight.w600)),
            if (p != null) ...[
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    // Fills to where you are as it shows.
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: p.clamp(0.0, 1.0)),
                      duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 900),
                      curve: Curves.easeOutCubic,
                      builder: (context, v, _) => LinearProgressIndicator(
                        value: v,
                        minHeight: 4,
                        color: kit.hue(KitHue.books),
                        backgroundColor: kit.shade(KitHue.books),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text('${(p * 100).round()}%', style: kit.caption.copyWith(fontSize: 12)),
              ]),
            ],
          ]),
        ),
        if (onTap != null) ...[const SizedBox(width: 8), Icon(Icons.chevron_right_rounded, color: kit.inkSoft)],
      ]),
    );
  }
}
