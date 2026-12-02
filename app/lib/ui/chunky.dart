import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import 'dewey/dewey_pose.dart';
import 'dewey/dewey_view.dart';
import 'haptics.dart';
import 'library_palette.dart';

// Cloro's tactile parts (docs/DESIGN_LANGUAGE.md §4): depth from a lip, not
// a shadow; 2 px borders; radius 16; buttons that sink when pressed.

const _radius = 16.0;
const _lip = 4.0;

/// The display face (Fraunces, soft) at [size]: big numbers, celebration
/// titles and screen titles (docs/DESIGN_LANGUAGE.md §3.2).
TextStyle displayStyle(double size, {Color? color, FontWeight weight = FontWeight.w800, double height = 1.1}) => TextStyle(
      fontFamily: 'Fraunces',
      fontSize: size,
      height: height,
      color: color,
      fontWeight: weight,
      fontVariations: [
        FontVariation('wght', weight.value.toDouble()),
        const FontVariation('SOFT', 100),
        FontVariation('opsz', size.clamp(9.0, 144.0)),
        const FontVariation('WONK', 0),
      ],
    );

/// Interface text (Nunito) at [size] and [weight].
TextStyle uiStyle(double size, {Color? color, FontWeight weight = FontWeight.w600, double letterSpacing = 0, double height = 1.3}) => TextStyle(
      fontFamily: 'Nunito',
      fontSize: size,
      height: height,
      color: color,
      letterSpacing: letterSpacing,
      fontWeight: weight,
      fontVariations: [FontVariation('wght', weight.value.toDouble())],
    );

/// What a chunky button does, by its colour.
enum ChunkyKind {
  /// Coral: the one main action on a screen.
  primary,

  /// The card colour with a border: everything else.
  secondary,

  /// Lamp: claiming a reward.
  reward,

  /// Berry: something that can't be undone.
  danger,
}

/// A thick button on a darker lip that sinks when pressed (upper case,
/// Nunito 800). Disabled when [onPressed] is null.
class ChunkyButton extends StatefulWidget {
  const ChunkyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = ChunkyKind.primary,
    this.icon,
    this.expand = true,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final ChunkyKind kind;
  final IconData? icon;
  final bool expand;
  final bool compact;

  @override
  State<ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<ChunkyButton> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down && mounted) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final pal = LibraryPalette.of(context);
    final enabled = widget.onPressed != null;
    final (fill, lip, ink, border) = !enabled
        ? (pal.border, pal.borderLip, pal.disabled, null)
        : switch (widget.kind) {
            ChunkyKind.primary => (LibraryPalette.coral, LibraryPalette.coralLip, Colors.white, null),
            ChunkyKind.secondary => (pal.surface, pal.borderLip, pal.text, pal.border),
            ChunkyKind.reward => (LibraryPalette.lamp, LibraryPalette.lampLip, LibraryPalette.abyss, null),
            ChunkyKind.danger => (LibraryPalette.berry, LibraryPalette.berryLip, Colors.white, null),
          };
    final down = _down && enabled;
    final label = Text(
      widget.label.toUpperCase(),
      textAlign: TextAlign.center,
      style: uiStyle(widget.compact ? 14 : 16, color: ink, weight: FontWeight.w800, letterSpacing: 0.8, height: 1.15),
    );
    final face = Container(
      constraints: BoxConstraints(minHeight: widget.compact ? 40 : 50),
      padding: EdgeInsets.symmetric(horizontal: widget.compact ? 16 : 22, vertical: 10),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(_radius),
        border: border == null ? null : Border.all(color: border, width: 2),
      ),
      child: Row(mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        if (widget.icon != null) ...[Icon(widget.icon, size: widget.compact ? 18 : 20, color: ink), const SizedBox(width: 8)],
        Flexible(child: label),
      ]),
    );
    void activate() {
      Haptics.tap();
      widget.onPressed!();
    }

    // The tap is given to screen readers here: the children's own
    // semantics are left out.
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      onTap: enabled ? activate : null,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapCancel: () => _set(false),
        onTapUp: (_) => _set(false),
        onTap: enabled ? activate : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          margin: EdgeInsets.only(top: down ? _lip : 0),
          padding: EdgeInsets.only(bottom: down ? 0 : _lip),
          decoration: BoxDecoration(color: lip, borderRadius: BorderRadius.circular(_radius)),
          child: face,
        ),
      ),
    );
  }
}

/// A card: Foam, a 2 px border and a lip (deeper, and pressable, when it
/// can be tapped).
class ChunkyCard extends StatefulWidget {
  const ChunkyCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16), this.colour, this.semanticLabel});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  /// A filled card instead of Foam (its lip follows).
  final Color? colour;
  final String? semanticLabel;

  @override
  State<ChunkyCard> createState() => _ChunkyCardState();
}

class _ChunkyCardState extends State<ChunkyCard> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final pal = LibraryPalette.of(context);
    final tappable = widget.onTap != null;
    final lip = tappable ? _lip : 2.0;
    final down = _down && tappable;
    final fill = widget.colour ?? pal.surface;
    final lipColour = widget.colour == null ? pal.borderLip : LibraryPalette.lipFor(widget.colour!);
    Widget card = AnimatedContainer(
      duration: const Duration(milliseconds: 90),
      margin: EdgeInsets.only(top: down ? lip : 0),
      padding: EdgeInsets.only(bottom: down ? 0 : lip),
      decoration: BoxDecoration(color: lipColour, borderRadius: BorderRadius.circular(_radius)),
      child: Container(
        padding: widget.padding,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(_radius),
          border: widget.colour == null ? Border.all(color: pal.border, width: 2) : null,
        ),
        child: widget.child,
      ),
    );
    if (tappable) {
      card = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: () {
          Haptics.tap();
          widget.onTap!();
        },
        child: card,
      );
    }
    return Semantics(button: tappable, label: widget.semanticLabel, child: card);
  }
}

/// A fat progress bar: a 16 px pill, Lamp filling it with a lighter stripe
/// along its top, springing a little as it grows.
class ChunkyProgressBar extends StatelessWidget {
  const ChunkyProgressBar({super.key, required this.value, this.height = 16, this.colour, this.semanticLabel});

  /// 0..1.
  final double value;
  final double height;

  /// The fill (Lamp on light pages, Lamp glow on dark).
  final Color? colour;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final pal = LibraryPalette.of(context);
    final fill = colour ?? pal.progress;
    final v = value.clamp(0.0, 1.0);
    return Semantics(
      label: semanticLabel,
      value: '${(v * 100).round()}%',
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: v),
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 600),
        curve: Curves.easeOutBack,
        builder: (context, t, _) => CustomPaint(
          size: Size(double.infinity, height),
          painter: _BarPainter(t.clamp(0.0, 1.0), track: pal.border, fill: fill),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.value, {required this.track, required this.fill});

  final double value;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, r), Paint()..color = track);
    if (value <= 0) return;
    final w = math.max(size.height, size.width * value);
    final bar = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, size.height), r);
    canvas.drawRRect(bar, Paint()..color = fill);
    // The shine along its top.
    final shine = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.height * 0.45, size.height * 0.2, math.max(0, w - size.height * 0.9), size.height * 0.22),
      Radius.circular(size.height * 0.11),
    );
    canvas.drawRRect(shine, Paint()..color = Colors.white.withValues(alpha: 0.42));
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.value != value || old.track != track || old.fill != fill;
}

/// A counter in the top bar: an icon (or Dewey) and a number in the display
/// face, on a pill with a lip.
class CounterPill extends StatelessWidget {
  const CounterPill({super.key, required this.leading, required this.value, this.colour, this.onTap, this.semanticLabel});

  final Widget leading;
  final String value;

  /// The number's colour (by default the page's text).
  final Color? colour;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final pal = LibraryPalette.of(context);
    final pill = Container(
      padding: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(color: pal.borderLip, borderRadius: BorderRadius.circular(999)),
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
        decoration: BoxDecoration(color: pal.surface, borderRadius: BorderRadius.circular(999), border: Border.all(color: pal.border, width: 2)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          leading,
          const SizedBox(width: 6),
          Text(value, style: displayStyle(17, color: colour ?? pal.text)),
        ]),
      ),
    );
    void activate() {
      Haptics.tap();
      onTap!();
    }

    return Semantics(
      button: onTap != null,
      label: semanticLabel,
      onTap: onTap == null ? null : activate,
      excludeSemantics: semanticLabel != null,
      child: onTap == null ? pill : GestureDetector(behavior: HitTestBehavior.opaque, onTap: activate, child: pill),
    );
  }
}

/// Dewey's face for the streak (docs/DESIGN_LANGUAGE.md §4): in his current
/// [mood], a Lamp ring filling to today's [goal] progress, and the
/// [streak] on a little pill under him. Replaces the flame.
class DeweyBadge extends StatelessWidget {
  const DeweyBadge({super.key, required this.mood, required this.streak, required this.goal, this.size = 48, this.onTap});

  final DeweyMood mood;
  final int streak;

  /// Today's goal, 0..1.
  final double goal;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pal = LibraryPalette.of(context);
    final g = goal.clamp(0.0, 1.0);
    final label = [
      trn(streak, '{n}-day streak', '{n}-day streak'),
      tr("Today's goal: {percent}%", {'percent': (g * 100).round()}),
      deweyMoodLabel(mood),
    ].join('. ');
    final badge = SizedBox(
      width: size,
      height: size * 1.18,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        CustomPaint(
          size: Size.square(size),
          painter: _RingPainter(g, track: pal.border, fill: pal.progress),
          child: Padding(
            padding: EdgeInsets.all(size * 0.14),
            child: DeweyMark(mood: mood, size: size * 0.72, onDark: pal.dark, excludeSemantics: true),
          ),
        ),
        Positioned(
          bottom: 0,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: size * 0.12, vertical: size * 0.01),
            decoration: BoxDecoration(
              color: LibraryPalette.turquoiseDeep,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: pal.page, width: 2),
            ),
            child: Text('$streak', style: displayStyle(math.max(11, size * 0.26), color: Colors.white, height: 1.15)),
          ),
        ),
      ]),
    );
    void activate() {
      Haptics.tap();
      onTap!();
    }

    return Semantics(
      button: onTap != null,
      label: label,
      onTap: onTap == null ? null : activate,
      excludeSemantics: true,
      child: onTap == null ? badge : GestureDetector(behavior: HitTestBehavior.opaque, onTap: activate, child: badge),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, {required this.track, required this.fill});

  final double value;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.09;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    canvas.drawArc(rect, 0, math.pi * 2, false, Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke);
    if (value <= 0) return;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * value, false, Paint()
      ..color = fill
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.track != track || old.fill != fill;
}

/// Where a speech bubble's tail points: towards Dewey.
enum BubbleTail { left, right, down }

/// Something Dewey says: Foam, a 2 px border and a rounded tail.
class SpeechBubble extends StatelessWidget {
  const SpeechBubble({super.key, required this.text, this.tail = BubbleTail.left, this.maxWidth = 280});

  final String text;
  final BubbleTail tail;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final pal = LibraryPalette.of(context);
    const t = 10.0;
    final pad = switch (tail) {
      BubbleTail.left => const EdgeInsets.fromLTRB(t + 14, 12, 16, 12),
      BubbleTail.right => const EdgeInsets.fromLTRB(16, 12, t + 14, 12),
      BubbleTail.down => const EdgeInsets.fromLTRB(16, 12, 16, t + 12),
    };
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: CustomPaint(
        painter: _BubblePainter(tail, fill: pal.surface, border: pal.border, tailSize: t),
        child: Padding(padding: pad, child: Text(text, style: uiStyle(16, color: pal.text, weight: FontWeight.w700))),
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.tail, {required this.fill, required this.border, required this.tailSize});

  final BubbleTail tail;
  final Color fill;
  final Color border;
  final double tailSize;

  @override
  void paint(Canvas canvas, Size size) {
    final t = tailSize;
    final body = switch (tail) {
      BubbleTail.left => Rect.fromLTWH(t, 0, size.width - t, size.height),
      BubbleTail.right => Rect.fromLTWH(0, 0, size.width - t, size.height),
      BubbleTail.down => Rect.fromLTWH(0, 0, size.width, size.height - t),
    };
    final path = Path()..addRRect(RRect.fromRectAndRadius(body, const Radius.circular(_radius)));
    final mid = body.center.dy;
    final tailPath = switch (tail) {
      BubbleTail.left => Path()
        ..moveTo(t + 2, mid - 8)
        ..quadraticBezierTo(t * 0.4, mid - 1, 0, mid + 6)
        ..quadraticBezierTo(t * 0.9, mid + 6, t + 2, mid + 6)
        ..close(),
      BubbleTail.right => Path()
        ..moveTo(size.width - t - 2, mid - 8)
        ..quadraticBezierTo(size.width - t * 0.4, mid - 1, size.width, mid + 6)
        ..quadraticBezierTo(size.width - t * 0.9, mid + 6, size.width - t - 2, mid + 6)
        ..close(),
      BubbleTail.down => Path()
        ..moveTo(28, body.bottom - 2)
        ..quadraticBezierTo(30, body.bottom + t * 0.6, 22, size.height)
        ..quadraticBezierTo(38, body.bottom + t * 0.4, 44, body.bottom - 2)
        ..close(),
    };
    final shape = Path.combine(PathOperation.union, path, tailPath);
    canvas.drawPath(shape, Paint()..color = fill);
    canvas.drawPath(shape, Paint()
      ..color = border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.tail != tail || old.fill != fill || old.border != border;
}

/// A figure on its own card: a label in capitals on a coloured band, the
/// number in the display face.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.colour = LibraryPalette.lamp});

  final String label;
  final String value;

  /// The band's colour.
  final Color colour;

  @override
  Widget build(BuildContext context) {
    final pal = LibraryPalette.of(context);
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.only(bottom: 2),
        decoration: BoxDecoration(color: LibraryPalette.lipFor(colour), borderRadius: BorderRadius.circular(_radius)),
        child: Container(
          decoration: BoxDecoration(color: colour, borderRadius: BorderRadius.circular(_radius)),
          padding: const EdgeInsets.all(2),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
              child: Text(label.toUpperCase(),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: uiStyle(11.5, color: LibraryPalette.onFill(colour), weight: FontWeight.w800, letterSpacing: 1)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              decoration: BoxDecoration(color: pal.surface, borderRadius: BorderRadius.circular(_radius - 2)),
              child: Text(value, textAlign: TextAlign.center, style: displayStyle(26, color: pal.text)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A chip: chunky with a lip; the chosen one sinks and fills with deep turquoise.
class ChunkyChip extends StatelessWidget {
  const ChunkyChip({super.key, required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pal = LibraryPalette.of(context);
    final fill = selected ? LibraryPalette.turquoiseDeep : pal.surface;
    final lip = selected ? LibraryPalette.turquoiseDeepLip : pal.borderLip;
    void activate() {
      Haptics.select();
      onTap!();
    }

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap == null ? null : activate,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null ? null : activate,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          margin: EdgeInsets.only(top: selected ? 3 : 0),
          padding: EdgeInsets.only(bottom: selected ? 0 : 3),
          decoration: BoxDecoration(color: lip, borderRadius: BorderRadius.circular(12)),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(12),
              border: selected ? null : Border.all(color: pal.border, width: 2),
            ),
            child: Text(label, style: uiStyle(14, color: selected ? Colors.white : pal.text, weight: FontWeight.w800)),
          ),
        ),
      ),
    );
  }
}
