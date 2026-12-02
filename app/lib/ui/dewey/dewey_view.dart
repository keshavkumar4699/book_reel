import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import 'dewey_painter.dart';
import 'dewey_pose.dart';

/// How Dewey looks, for screen readers: "Dewey looks worried".
String deweyMoodLabel(DeweyMood mood) => switch (mood) {
      DeweyMood.proud => tr('Dewey looks proud'),
      DeweyMood.pleased => tr('Dewey looks pleased'),
      DeweyMood.motivated => tr('Dewey looks ready to go'),
      DeweyMood.expectant => tr('Dewey is checking his watch'),
      DeweyMood.worried => tr('Dewey looks worried'),
      DeweyMood.stern => tr('Dewey looks stern'),
      DeweyMood.angry => tr('Dewey looks angry'),
      DeweyMood.heartbroken => tr('Dewey looks heartbroken'),
      DeweyMood.sleepy => tr('Dewey looks sleepy'),
      DeweyMood.dusty => tr('Dewey is asleep on the shelf'),
      DeweyMood.celebrating => tr('Dewey is celebrating'),
      DeweyMood.wise => tr('Dewey looks thoughtful'),
    };

/// Dewey, alive (docs/DESIGN_LANGUAGE.md §2). He blends into a new mood,
/// and when he appears or changes mood he blinks twice and catches the
/// light once (hopping when he celebrates, ruffling when angry), then holds
/// still: nothing loops forever. [speaking] turning true (or a new mood
/// while speaking) moves his beak for a few syllables. Still from the start when [animate] is off or the phone
/// asks for reduced motion.
///
/// [size] is his height (the full figure is [DeweyPainter.aspect] as wide),
/// or the side of the square for the [mark].
class DeweyView extends StatefulWidget {
  const DeweyView({
    super.key,
    required this.mood,
    this.size = 160,
    this.mark = false,
    this.onDark,
    this.speaking = false,
    this.animate = true,
    this.semanticLabel,
    this.excludeSemantics = false,
  });

  final DeweyMood mood;
  final double size;
  final bool mark;

  /// On a dark page (null: from the theme).
  final bool? onDark;
  final bool speaking;
  final bool animate;

  /// What a screen reader says (by default, his mood).
  final String? semanticLabel;
  final bool excludeSemantics;

  @override
  State<DeweyView> createState() => _DeweyViewState();
}

class _DeweyViewState extends State<DeweyView> with TickerProviderStateMixin {
  late DeweyPose _from = DeweyPose.of(widget.mood);
  late DeweyPose _to = _from;
  late final AnimationController _change = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  late final AnimationController _idle = AnimationController(vsync: this, duration: const Duration(milliseconds: 6000));
  late final AnimationController _talk = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));
  bool _still = true;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = !widget.animate || MediaQuery.disableAnimationsOf(context);
    if (!_still && !_started) {
      _started = true;
      _idle.forward();
      if (widget.speaking) _talk.forward();
    }
  }

  @override
  void didUpdateWidget(DeweyView old) {
    super.didUpdateWidget(old);
    if (old.mood != widget.mood) {
      _from = _still ? DeweyPose.of(widget.mood) : _current;
      _to = DeweyPose.of(widget.mood);
      if (!_still) {
        _change.forward(from: 0);
        _idle.forward(from: 0);
        if (widget.speaking) _talk.forward(from: 0);
      }
    }
    if (widget.speaking && !old.speaking && !_still) _talk.forward(from: 0);
  }

  @override
  void dispose() {
    _change.dispose();
    _idle.dispose();
    _talk.dispose();
    super.dispose();
  }

  DeweyPose get _current => DeweyPose.lerp(_from, _to, Curves.easeOutCubic.transform(_change.value));

  /// 0..1..0 across [width] centred on [at].
  static double _pulse(double t, double at, double width) {
    final d = (t - at).abs() / (width / 2);
    return d >= 1 ? 0 : 1 - d;
  }

  /// 0..1 through the window [from, to] (0 outside it).
  static double _through(double t, double from, double to) => t <= from || t >= to ? 0 : (t - from) / (to - from);

  Widget _paint(Size size, bool dark) {
    if (_still) {
      return CustomPaint(size: size, painter: DeweyPainter(DeweyPose.of(widget.mood), mark: widget.mark, onDark: dark));
    }
    final t = _idle.value;
    final blink = math.max(_pulse(t, 0.2, 0.05), _pulse(t, 0.68, 0.05));
    final glint = _through(t, 0.34, 0.5);
    final hop = widget.mood == DeweyMood.celebrating || widget.mood == DeweyMood.motivated ? math.sin(math.pi * _through(t, 0.0, 0.1)) : 0.0;
    final ruffle = widget.mood == DeweyMood.angry ? math.sin(math.pi * _through(t, 0.0, 0.12)) : 0.0;
    final k = _talk.value;
    final talk = k <= 0 || k >= 1 ? 0.0 : (math.sin(k * math.pi * 6)).abs() * (1 - k);
    final pose = _current.blinking(blink).talking(talk);
    return CustomPaint(size: size, painter: DeweyPainter(pose, mark: widget.mark, onDark: dark, glint: glint, hop: hop, ruffle: ruffle));
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.onDark ?? Theme.of(context).brightness == Brightness.dark;
    final size = widget.mark ? Size.square(widget.size) : Size(widget.size * DeweyPainter.aspect, widget.size);
    final picture = _still
        ? _paint(size, dark)
        : AnimatedBuilder(animation: Listenable.merge([_change, _idle, _talk]), builder: (_, _) => _paint(size, dark));
    final sized = SizedBox.fromSize(size: size, child: RepaintBoundary(child: picture));
    if (widget.excludeSemantics) return ExcludeSemantics(child: sized);
    return Semantics(label: widget.semanticLabel ?? deweyMoodLabel(widget.mood), image: true, child: ExcludeSemantics(child: sized));
  }
}

/// Dewey's face (his mark), still: for the logo, the tab bar, badges and
/// lists.
class DeweyMark extends StatelessWidget {
  const DeweyMark({super.key, this.mood = DeweyMood.pleased, this.size = 32, this.onDark, this.semanticLabel, this.excludeSemantics = false});

  final DeweyMood mood;
  final double size;
  final bool? onDark;
  final String? semanticLabel;
  final bool excludeSemantics;

  @override
  Widget build(BuildContext context) => DeweyView(
        mood: mood,
        size: size,
        mark: true,
        animate: false,
        onDark: onDark,
        semanticLabel: semanticLabel,
        excludeSemantics: excludeSemantics,
      );
}
