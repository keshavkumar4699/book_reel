import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Small movements that make the app feel alive, never in the way: each is
/// short and plays once (when something comes into view or changes), waits
/// in tabs out of sight (their tickers are off) and holds still when the
/// phone asks for reduced motion. None uses a timer, so nothing is left
/// running when a screen goes.

/// Comes into view once, [index] steps after the page: a fade and a short
/// rise. Rebuilds don't replay it. Screen readers see it from the start.
class KitEntrance extends StatefulWidget {
  const KitEntrance({super.key, required this.child, this.index = 0, this.rise = 10});

  final Widget child;

  /// Its place in the page: each step comes a little later (up to eight).
  final int index;

  /// How far it rises, in logical pixels.
  final double rise;

  static const step = Duration(milliseconds: 45);
  static const length = Duration(milliseconds: 340);

  @override
  State<KitEntrance> createState() => _KitEntranceState();
}

class _KitEntranceState extends State<KitEntrance> with SingleTickerProviderStateMixin {
  late final int _delay = KitEntrance.step.inMilliseconds * math.min(widget.index, 8);
  late final AnimationController _c =
      AnimationController(vsync: this, duration: Duration(milliseconds: _delay + KitEntrance.length.inMilliseconds));
  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: Interval(_delay / (_delay + KitEntrance.length.inMilliseconds), 1, curve: Curves.easeOutCubic),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.value = 1;
    } else if (_c.status == AnimationStatus.dismissed) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _t,
        alwaysIncludeSemantics: true,
        child: AnimatedBuilder(
          animation: _t,
          builder: (context, child) => Transform.translate(offset: Offset(0, widget.rise * (1 - _t.value)), child: child),
          child: widget.child,
        ),
      );
}

/// [text] with its leading whole number counting up to it (from 0 the first
/// time, from the old value after a change): "26", "1,450", "33 min". Text
/// without one, or with a fraction ("4.6k"), shows as it is.
class KitCountUp extends StatefulWidget {
  const KitCountUp(this.text, {super.key, this.style, this.textAlign, this.maxLines});

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;

  static final _number = RegExp(r'^(\d{1,3}(?:,\d{3})+|\d+)(?![.,]\d)');

  @override
  State<KitCountUp> createState() => _KitCountUpState();
}

class _KitCountUpState extends State<KitCountUp> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final Animation<double> _t = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  int _from = 0;
  int? _to;
  String _rest = '';
  bool _commas = false;

  void _read(String text) {
    final m = KitCountUp._number.firstMatch(text);
    if (m == null) {
      _to = null;
      return;
    }
    _commas = m.group(1)!.contains(',');
    _to = int.parse(m.group(1)!.replaceAll(',', ''));
    _rest = text.substring(m.end);
  }

  @override
  void initState() {
    super.initState();
    _read(widget.text);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.value = 1;
    } else if (_c.status == AnimationStatus.dismissed && (_to ?? 0) > 0) {
      _c.forward();
    }
  }

  @override
  void didUpdateWidget(KitCountUp old) {
    super.didUpdateWidget(old);
    if (old.text == widget.text) return;
    final was = _to == null ? null : _value();
    _read(widget.text);
    if (_to == null || was == null || was == _to) {
      _c.value = 1;
      return;
    }
    _from = was;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.value = 1;
    } else {
      _c.forward(from: 0);
    }
  }

  int _value() => (_from + ((_to ?? 0) - _from) * _t.value).round();

  String _format(int n) {
    final s = '$n';
    if (!_commas) return s;
    final out = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
      out.write(s[i]);
    }
    return out.toString();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_to == null) return Text(widget.text, style: widget.style, textAlign: widget.textAlign, maxLines: widget.maxLines);
    // Read as the final figure, however far the count has got.
    return Semantics(
      label: widget.text,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _t,
        builder: (context, _) => Text('${_format(_value())}$_rest', style: widget.style, textAlign: widget.textAlign, maxLines: widget.maxLines),
      ),
    );
  }
}

/// One breath: a swell and ease as it first shows, and again whenever
/// [trigger] changes (a streak that grew, a goal met).
class KitPulse extends StatefulWidget {
  const KitPulse({super.key, required this.child, this.trigger, this.amount = 0.12, this.onShow = true});

  final Widget child;
  final Object? trigger;

  /// How much larger at the top of the breath (0.12: 12 %).
  final double amount;

  /// Also as it first shows.
  final bool onShow;

  @override
  State<KitPulse> createState() => _KitPulseState();
}

class _KitPulseState extends State<KitPulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.onShow && !_still && _c.status == AnimationStatus.dismissed) _c.forward();
  }

  @override
  void didUpdateWidget(KitPulse old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger && !_still) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, child) =>
            Transform.scale(scale: 1 + widget.amount * math.sin(Curves.easeOut.transform(_c.value) * math.pi), child: child),
        child: widget.child,
      );
}
