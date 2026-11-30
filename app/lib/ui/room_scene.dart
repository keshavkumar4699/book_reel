part of 'scenes.dart';

// --------------------------------------------------------------------------
// The reading room (docs/GROWTH_PLAN.md, A1): the girl from the study
// scenes at her desk, seen from the side, in a room that shows your
// reading. The books you finish line her shelf in their cover colours; a
// plant grows with your streak and droops (never dies) when you miss; her
// lamp is lit once you've read today, brighter as the goal nears; and she
// falls asleep at her desk while you're away, and wakes as you come back.
//
// Painted in a room 160 × 100 units across, scaled to fill. It holds still:
// motion comes only from the few values a view animates once (her waking,
// the lamp coming on, a finished book landing on the shelf).

/// What she's doing.
enum RoomMood {
  /// Waiting for you, the book closed on her desk.
  waiting,

  /// Reading with you today.
  reading,

  /// Today's goal is done.
  celebrating,
}

/// The light at her window.
enum RoomSky { day, evening, night }

/// The light at her window at [now]: day from 6 to 17 h, evening to 21 h.
RoomSky roomSkyAt(DateTime now) => switch (now.hour) {
      >= 6 && < 17 => RoomSky.day,
      >= 17 && < 21 => RoomSky.evening,
      _ => RoomSky.night,
    };

/// How the reading room looks (built from your reading by `roomFor`).
@immutable
class RoomState {
  const RoomState({
    this.shelf = const [],
    this.plant = 0,
    this.drooping = false,
    this.lamp = 0,
    this.mood = RoomMood.waiting,
    this.sky = RoomSky.evening,
    this.book,
    this.welcomeBack = false,
  });

  /// The books you've finished, oldest first: their spines' colours.
  final List<Color> shelf;

  /// How grown her plant is: 0 (a sprout) to [lastPlantStage] (in flower).
  final int plant;

  /// Thirsty: you've missed days (the streak still holds, or it restarted).
  final bool drooping;

  /// How bright her lamp is: 0 (off) to 1.
  final double lamp;

  final RoomMood mood;
  final RoomSky sky;

  /// The colour of the book on her desk, when you're reading one.
  final Color? book;

  /// You've been away: she fell asleep at her desk, and wakes as you come back.
  final bool welcomeBack;

  static const lastPlantStage = 5;

  @override
  bool operator ==(Object other) =>
      other is RoomState &&
      listEquals(other.shelf, shelf) &&
      other.plant == plant &&
      other.drooping == drooping &&
      other.lamp == lamp &&
      other.mood == mood &&
      other.sky == sky &&
      other.book == book &&
      other.welcomeBack == welcomeBack;

  @override
  int get hashCode => Object.hash(Object.hashAll(shelf), plant, drooping, lamp, mood, sky, book, welcomeBack);
}

/// Paints the reading room, filling its size (the room is [aspect] wide to
/// one high; a size of another shape crops it, centred).
class ReadingRoomPainter extends CustomPainter {
  const ReadingRoomPainter(this.room, {this.wake = 1, this.light = 1, this.landing = 1});

  final RoomState room;

  /// Her waking up: 0 asleep at the desk, 1 awake ([RoomState.welcomeBack]).
  final double wake;

  /// The lamp coming on: 0 off, 1 as bright as [RoomState.lamp].
  final double light;

  /// The newest book on the shelf sliding into place: 0 above it, 1 there.
  final double landing;

  static const width = 160.0, height = 100.0;
  static const aspect = width / height;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = math.max(size.width / width, size.height / height);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate((size.width - width * scale) / 2, (size.height - height * scale) / 2);
    canvas.scale(scale);
    _Room(canvas, room, wake: wake.clamp(0.0, 1.0), light: light.clamp(0.0, 1.0), landing: landing).paint();
    canvas.restore();
  }

  @override
  bool shouldRepaint(ReadingRoomPainter old) =>
      old.room != room || old.wake != wake || old.light != light || old.landing != landing;
}

/// Her pose: how far she leans over the desk, her head's tilt (down is
/// positive), where her near arm's elbow and hand are, and her face.
class _Pose {
  const _Pose({
    required this.lean,
    required this.tilt,
    required this.elbow,
    required this.hand,
    this.eyes = _Eyes.open,
    this.smile = 1,
    this.lookDown = 0,
  });

  final double lean, tilt;
  final Offset elbow, hand;
  final _Eyes eyes;

  /// 0 none, 1 a smile, 2 a laugh.
  final double smile;

  /// Her eyes on the book: 0 ahead, 1 down.
  final double lookDown;

  static const asleep = _Pose(lean: 0.9, tilt: 0.5, elbow: Offset(62, 59.6), hand: Offset(74, 59.8), eyes: _Eyes.asleep, smile: 0);
  static const waiting = _Pose(lean: 0.05, tilt: -0.06, elbow: Offset(50.5, 57.6), hand: Offset(59.4, 59.6));
  static const reading = _Pose(lean: 0.17, tilt: 0.32, elbow: Offset(51.6, 56.8), hand: Offset(60.6, 58.8), smile: 0.6, lookDown: 1);
  static const celebrating = _Pose(lean: -0.05, tilt: -0.2, elbow: Offset(48.6, 35.4), hand: Offset(53.4, 27.0), eyes: _Eyes.happy, smile: 2);

  static _Pose of(RoomMood mood) => switch (mood) {
        RoomMood.waiting => waiting,
        RoomMood.reading => reading,
        RoomMood.celebrating => celebrating,
      };

  /// From asleep ([t] 0) to [to] (1): her face changes as her eyes open.
  static _Pose wake(_Pose to, double t) {
    if (t >= 1) return to;
    if (t <= 0) return asleep;
    double mix(double a, double b) => a + (b - a) * t;
    return _Pose(
      lean: mix(asleep.lean, to.lean),
      tilt: mix(asleep.tilt, to.tilt),
      elbow: Offset.lerp(asleep.elbow, to.elbow, t)!,
      hand: Offset.lerp(asleep.hand, to.hand, t)!,
      eyes: t < 0.55 ? _Eyes.asleep : to.eyes,
      smile: t < 0.55 ? 0 : to.smile,
      lookDown: to.lookDown,
    );
  }
}

enum _Eyes { open, asleep, happy }

class _Room {
  _Room(this.c, this.room, {required this.wake, required this.light, required this.landing});

  final Canvas c;
  final RoomState room;
  final double wake, light, landing;

  /// How bright the lamp is now.
  double get lit => room.lamp * light;

  static const _desk = 61.5;
  static const _floor = 84.0;
  static const _hip = Offset(40, 64.6);
  static const _window = Rect.fromLTRB(98, 9, 150, 50);
  static const _planks = [24.0, 45.5];
  static const _shelfLeft = 9.0, _shelfRight = 63.0;
  static const _lampPivot = Offset(95.5, 35.5);
  static const _hair = Color(0xFF2B1B16);
  static const _sweater = Color(0xFF3F6F73);
  static const _sleeve = Color(0xFF365F62);
  static const _trousers = Color(0xFF2E3452);
  static const _ink = Color(0xFF2B1B16);
  static const _lips = Color(0xFF9A4B3C);

  void paint() {
    _wall();
    _windowAndSky();
    _shelf();
    _floorAndRug();
    _plant();
    _chair();
    _deskAndThings();
    _girl();
    _lampLight();
    _extras();
  }

  // ---------------------------------------------------------------- the room

  void _wall() {
    final (top, bottom) = switch (room.sky) {
      RoomSky.day => (const Color(0xFFF1E3CF), const Color(0xFFE2CDB0)),
      RoomSky.evening => (const Color(0xFF8C6E74), const Color(0xFF6F5462)),
      RoomSky.night => (const Color(0xFF3A3052), const Color(0xFF2A2340)),
    };
    const wall = Rect.fromLTWH(0, 0, 160, _floor);
    c.drawRect(
        wall, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, bottom]).createShader(wall));
    // A soft shaft of daylight across the wall and floor.
    if (room.sky == RoomSky.day) {
      final shaft = Path()
        ..moveTo(_window.left, _window.bottom)
        ..lineTo(_window.right, _window.bottom)
        ..lineTo(_window.right - 26, 100)
        ..lineTo(_window.left - 40, 100)
        ..close();
      c.drawPath(shaft, Paint()..color = const Color(0x14FFFFFF));
    }
  }

  void _windowAndSky() {
    const pane = _window;
    c.save();
    c.clipRect(pane);
    final sky = switch (room.sky) {
      RoomSky.day => const [Color(0xFF79B9E2), Color(0xFFCDE8F4)],
      RoomSky.evening => const [Color(0xFF5B4C8A), Color(0xFFC77B97), Color(0xFFF5B47C)],
      RoomSky.night => const [Color(0xFF0B1330), Color(0xFF1B2A5C), Color(0xFF2C3F78)],
    };
    c.drawRect(pane, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: sky).createShader(pane));
    switch (room.sky) {
      case RoomSky.day:
        _glow(c, const Offset(139, 19), 13, const Color(0x99FFF3C4));
        c.drawCircle(const Offset(139, 19), 4, Paint()..color = const Color(0xFFFFF6D6));
        _cloud(const Offset(111, 21), 1);
        _cloud(const Offset(132, 32), 0.8);
      case RoomSky.evening:
        _glow(c, const Offset(117, 43), 18, const Color(0x99FFD49A));
        c.drawCircle(const Offset(117, 43), 5.5, Paint()..color = const Color(0xFFFFDDA6));
      case RoomSky.night:
        _glow(c, const Offset(138, 18), 11, const Color(0x55FFF0C8));
        c.drawCircle(const Offset(138, 18), 3.4, Paint()..color = const Color(0xFFFFF3D2));
        final star = Paint()..color = const Color(0xCCFFFFFF);
        for (var i = 0; i < 14; i++) {
          final sd = _seeds[i + 40];
          c.drawCircle(Offset(pane.left + sd[0] * pane.width, pane.top + sd[1] * pane.height * 0.55), 0.25 + sd[2] * 0.35, star);
        }
    }
    // Rooftops and a tree beyond the glass; lit windows after dark.
    final (roofs, tree) = switch (room.sky) {
      RoomSky.day => (const Color(0xFFA9BFD0), const Color(0xFF7FA585)),
      RoomSky.evening => (const Color(0xFF5B4568), const Color(0xFF4A3A58)),
      RoomSky.night => (const Color(0xFF121A38), const Color(0xFF0E1530)),
    };
    final skyline = Path()
      ..moveTo(98, 50)
      ..lineTo(98, 42)
      ..lineTo(104, 42)
      ..lineTo(107, 38.5)
      ..lineTo(112, 38.5)
      ..lineTo(112, 43)
      ..lineTo(118, 43)
      ..lineTo(121, 40)
      ..lineTo(124, 43)
      ..lineTo(131, 43)
      ..lineTo(131, 38.5)
      ..lineTo(137, 38.5)
      ..lineTo(137, 44)
      ..lineTo(143, 44)
      ..lineTo(146, 41)
      ..lineTo(150, 41)
      ..lineTo(150, 50)
      ..close();
    c.drawPath(skyline, Paint()..color = roofs);
    final leaves = Paint()..color = tree;
    c.drawCircle(const Offset(101, 41), 4.4, leaves);
    c.drawCircle(const Offset(105.5, 43.5), 3.6, leaves);
    if (room.sky != RoomSky.day) {
      final glow = Paint()..color = Color.fromRGBO(255, 207, 122, room.sky == RoomSky.night ? 0.85 : 0.5);
      for (final at in const [Offset(108.6, 41), Offset(127.4, 45.5), Offset(133.2, 41.2), Offset(140.2, 46.2), Offset(147, 44)]) {
        c.drawRect(Rect.fromLTWH(at.dx, at.dy, 1.2, 1.5), glow);
      }
    }
    c.restore();
    // The frame, its bars and the sill.
    final frame = switch (room.sky) {
      RoomSky.day => const Color(0xFFFFF8EE),
      RoomSky.evening => const Color(0xFFE3CFC0),
      RoomSky.night => const Color(0xFF55496D),
    };
    final bar = Paint()
      ..style = PaintingStyle.stroke
      ..color = frame;
    c.drawRect(pane, bar..strokeWidth = 2.2);
    c.drawLine(Offset(pane.center.dx, pane.top), Offset(pane.center.dx, pane.bottom), bar..strokeWidth = 1.3);
    c.drawLine(Offset(pane.left, 29), Offset(pane.right, 29), bar);
    c.drawRRect(RRect.fromLTRBR(95.5, 50, 152.5, 52.8, const Radius.circular(0.6)), Paint()..color = Color.lerp(frame, const Color(0xFF000000), 0.12)!);
    // A curtain gathered at the right, on its rod.
    c.drawLine(const Offset(93, 6), const Offset(159, 6), Paint()
      ..color = const Color(0xFF6A4A36)
      ..strokeWidth = 0.9
      ..strokeCap = StrokeCap.round);
    final cloth = switch (room.sky) {
      RoomSky.day => const Color(0xFFD98C74),
      RoomSky.evening => const Color(0xFFB86E6A),
      RoomSky.night => const Color(0xFF6B4A63),
    };
    final curtain = Path()
      ..moveTo(146.5, 6.5)
      ..lineTo(157, 6.5)
      ..lineTo(157, 56)
      ..quadraticBezierTo(152, 57, 148.6, 55)
      ..quadraticBezierTo(150.6, 40, 151.4, 31)
      ..quadraticBezierTo(148.4, 18, 146.5, 6.5)
      ..close();
    c.drawPath(curtain, Paint()..color = cloth);
    final fold = Paint()
      ..color = const Color(0x22000000)
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;
    c.drawPath(Path()..moveTo(151, 7)..quadraticBezierTo(153.2, 30, 152.4, 55), fold);
    c.drawPath(Path()..moveTo(154.6, 7)..quadraticBezierTo(155.2, 30, 155, 56), fold);
  }

  void _cloud(Offset at, double s) {
    final p = Paint()..color = const Color(0xE6FFFFFF);
    c.drawCircle(at + Offset(-3 * s, 0.4 * s), 2.3 * s, p);
    c.drawCircle(at + Offset(0, -0.9 * s), 3.0 * s, p);
    c.drawCircle(at + Offset(3.2 * s, 0.5 * s), 2.2 * s, p);
    c.drawRRect(RRect.fromLTRBR(at.dx - 5 * s, at.dy, at.dx + 5.2 * s, at.dy + 2.7 * s, Radius.circular(1.3 * s)), p);
  }

  // --------------------------------------------------------------- the shelf

  void _shelf() {
    final wood = Paint()..color = const Color(0xFF8A5E40);
    final edge = Paint()..color = const Color(0xFFA97A57);
    final bracket = Paint()..color = const Color(0xFF6A4632);
    for (final y in _planks) {
      for (final x in const [15.0, 57.0]) {
        c.drawPath(Path()..moveTo(x - 1, y + 1.8)..lineTo(x + 1.2, y + 1.8)..lineTo(x - 1, y + 6)..close(), bracket);
      }
      c.drawRRect(RRect.fromLTRBR(_shelfLeft, y, _shelfRight, y + 1.8, const Radius.circular(0.5)), wood);
      c.drawRect(Rect.fromLTRB(_shelfLeft, y, _shelfRight, y + 0.5), edge);
    }
    // Places for books, left to right on the top shelf, then the lower one.
    final places = <Rect>[];
    var plank = 0;
    var x = _shelfLeft + 1.2;
    for (var i = 0; places.length < 64; i++) {
      final sd = _seeds[i % 160];
      final bw = 2.6 + sd[0] * 1.1;
      final bh = 10.5 + sd[1] * 4.5;
      if (x + bw > _shelfRight - 1) {
        if (++plank == _planks.length) break;
        x = _shelfLeft + 1.2;
      }
      places.add(Rect.fromLTWH(x, _planks[plank] - bh, bw, bh));
      x += bw + 0.3;
    }
    final books = room.shelf;
    if (books.isEmpty) {
      // A space kept for the first book you finish.
      c.drawRRect(
          RRect.fromRectAndRadius(places.first, const Radius.circular(0.4)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.35
            ..color = room.sky == RoomSky.day ? const Color(0x55000000) : const Color(0x55FFFFFF));
      return;
    }
    // More than fit: the newest, and how many more there are on the last place.
    final more = books.length > places.length ? books.length - (places.length - 1) : 0;
    final shown = more > 0 ? books.sublist(more) : books;
    for (final (i, colour) in shown.indexed) {
      final newest = i == shown.length - 1;
      final drop = newest ? (1 - landing) * 18 : 0.0;
      final alpha = newest ? landing.clamp(0.0, 1.0) : 1.0;
      if (alpha <= 0) continue;
      _spine(places[i].translate(0, -drop), colour, alpha);
    }
    if (more > 0) {
      final last = places[shown.length];
      _text('+$more', Offset(last.left + 0.6, _planks[1] - 4.6), 3.4,
          room.sky == RoomSky.day ? const Color(0xAA3A2A20) : const Color(0xCCFFFFFF));
    }
    // A sparkle as the newest one settles.
    if (landing > 0.75 && landing < 1) {
      final place = places[shown.length - 1];
      _sparkle(Offset(place.center.dx, place.top - 2), 2.2 * math.sin((landing - 0.75) / 0.25 * math.pi), const Color(0xFFFFE3A0));
    }
  }

  void _spine(Rect r, Color colour, double alpha) {
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(0.4)), Paint()..color = colour.withValues(alpha: alpha));
    final band = Paint()..color = Color.lerp(colour, const Color(0xFFFFFFFF), 0.4)!.withValues(alpha: 0.8 * alpha);
    c.drawRect(Rect.fromLTWH(r.left + 0.3, r.top + 1.3, r.width - 0.6, 0.45), band);
    c.drawRect(Rect.fromLTWH(r.left + 0.3, r.bottom - 1.8, r.width - 0.6, 0.45), band);
    // The title, a thin line down the spine, and shade on its left edge.
    c.drawRect(Rect.fromLTWH(r.center.dx - 0.2, r.top + 3, 0.4, r.height * 0.42), band);
    c.drawRect(Rect.fromLTWH(r.left, r.top, 0.45, r.height), Paint()..color = Color.fromRGBO(0, 0, 0, 0.18 * alpha));
  }

  // ------------------------------------------------------- floor and plant

  void _floorAndRug() {
    final (floor, floorDark) = switch (room.sky) {
      RoomSky.day => (const Color(0xFFA77B58), const Color(0xFF8A6244)),
      RoomSky.evening => (const Color(0xFF7A5541), const Color(0xFF5E3F30)),
      RoomSky.night => (const Color(0xFF4E3A33), const Color(0xFF3A2A25)),
    };
    const f = Rect.fromLTRB(0, _floor, 160, 100);
    c.drawRect(f, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [floor, floorDark]).createShader(f));
    final board = Paint()
      ..color = const Color(0x22000000)
      ..strokeWidth = 0.3;
    for (final y in const [88.5, 93.5, 98.5]) {
      c.drawLine(Offset(0, y), Offset(160, y), board);
    }
    c.drawRect(const Rect.fromLTRB(0, _floor - 1.6, 160, _floor), Paint()..color = Color.lerp(floor, const Color(0xFFFFFFFF), 0.25)!);
    final rug = Rect.fromCenter(center: const Offset(46, 91.5), width: 62, height: 8);
    c.drawOval(rug, Paint()..color = const Color(0xFFB65A48));
    c.drawOval(
        rug.deflate(1.6),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.5
          ..color = const Color(0xFFE8B48A));
  }

  void _plant() {
    const root = Offset(14.5, 73.2);
    final stage = room.plant.clamp(0, RoomState.lastPlantStage);
    final droop = room.drooping ? 1.0 : 0.0;
    final count = const [2, 3, 5, 7, 9, 11][stage];
    final reach = const [4.0, 7.0, 10.5, 14.0, 18.0, 22.0][stage];
    final spread = const [1.0, 1.2, 1.6, 1.9, 2.1, 2.3][stage];
    final (green, deep) = room.drooping
        ? (const Color(0xFF8C9A4E), const Color(0xFF6F7C3A))
        : (const Color(0xFF3E8B58), const Color(0xFF2E6B44));
    // Its flowers (a bud first) on stems behind the leaves.
    if (stage >= 4) {
      final stem = Paint()
        ..color = deep
        ..strokeWidth = 0.5
        ..style = PaintingStyle.stroke;
      final flowers = stage == 5 ? const [Offset(-3.2, 1.0), Offset(3.6, 0.88)] : const [Offset(1.2, 0.95)];
      for (final f in flowers) {
        final top = root + Offset(f.dx, -reach * f.dy - 2) + Offset(droop * f.dx * 0.8, droop * reach * 0.3);
        c.drawPath(Path()..moveTo(root.dx, root.dy)..quadraticBezierTo(root.dx + f.dx * 0.3, (root.dy + top.dy) / 2, top.dx, top.dy), stem);
        c.save();
        c.translate(top.dx, top.dy);
        c.rotate(f.dx * 0.06 + droop * f.dx.sign * 0.8);
        final open = stage == 5;
        c.drawOval(Rect.fromCenter(center: Offset(0, open ? -1.8 : -1.2), width: open ? 2.6 : 1.4, height: open ? 4.2 : 2.6),
            Paint()..color = open ? const Color(0xFFF7F3E8) : const Color(0xFFDDE8C8));
        if (open) {
          c.drawLine(const Offset(0, -0.4), const Offset(0.2, -2.4), Paint()
            ..color = const Color(0xFFE8C55A)
            ..strokeWidth = 0.6
            ..strokeCap = StrokeCap.round);
        }
        c.restore();
      }
    }
    // Leaves fanning out from the soil: they bend outward and down when thirsty.
    for (var i = 0; i < count; i++) {
      final side = count == 1 ? 0.0 : i / (count - 1) - 0.5;
      var a = -math.pi / 2 + side * spread;
      a += droop * (side == 0 ? 0.5 : side.sign * (0.7 + side.abs() * 0.6));
      final len = reach * (0.72 + 0.28 * math.cos(side * 2.2)) * (1 - droop * 0.12);
      final dir = Offset(math.cos(a), math.sin(a));
      final tip = root + dir * len + Offset(0, droop * len * 0.3);
      final mid = root + dir * len * 0.55;
      final n = Offset(-dir.dy, dir.dx) * math.max(1.0, len * 0.2);
      c.drawPath(
          Path()
            ..moveTo(root.dx, root.dy)
            ..quadraticBezierTo(mid.dx + n.dx, mid.dy + n.dy, tip.dx, tip.dy)
            ..quadraticBezierTo(mid.dx - n.dx, mid.dy - n.dy, root.dx, root.dy),
          Paint()..color = i.isOdd ? deep : green);
    }
    // The pot, in front of the stems.
    c.drawPath(Path()..moveTo(8.2, 74.6)..lineTo(20.8, 74.6)..lineTo(19.4, 85.2)..lineTo(9.6, 85.2)..close(), Paint()..color = const Color(0xFFC0704E));
    c.drawPath(Path()..moveTo(17.4, 75.2)..lineTo(20.7, 75.2)..lineTo(19.4, 85.2)..lineTo(16.8, 85.2)..close(), Paint()..color = const Color(0x22000000));
    c.drawRRect(RRect.fromLTRBR(7.4, 72.8, 21.6, 75.2, const Radius.circular(0.6)), Paint()..color = const Color(0xFFD4845F));
  }

  // ------------------------------------------------------- chair and desk

  void _chair() {
    final wood = Paint()..color = const Color(0xFF7A5038);
    final dark = Paint()..color = const Color(0xFF5E3C2A);
    c.drawRect(const Rect.fromLTRB(30.2, 69.4, 32.0, _floor + 1.2), dark);
    c.drawRect(const Rect.fromLTRB(48.6, 69.4, 50.4, _floor + 1.2), dark);
    c.drawPath(Path()..moveTo(29.6, 69)..lineTo(31.6, 69)..lineTo(30.4, 43.5)..lineTo(28.4, 43.5)..close(), wood);
    c.drawRRect(RRect.fromLTRBR(27.4, 44, 31.4, 56, const Radius.circular(1.2)), wood);
    c.drawRRect(RRect.fromLTRBR(28.6, 67.2, 52.2, 69.6, const Radius.circular(0.8)), wood);
    c.drawRect(const Rect.fromLTRB(28.6, 68.8, 52.2, 69.6), dark);
  }

  void _deskAndThings() {
    final legs = Paint()..color = const Color(0xFF6E4A30);
    c.drawRect(const Rect.fromLTRB(58.6, _desk + 2.6, 61.2, _floor + 1.6), legs);
    c.drawRect(const Rect.fromLTRB(152.6, _desk + 2.6, 155.2, _floor + 1.6), legs);
    c.drawRect(const Rect.fromLTRB(106, _desk + 2.6, 155.2, _desk + 10.5), Paint()..color = const Color(0xFF7C5335));
    c.drawRRect(RRect.fromLTRBR(126.5, _desk + 5.6, 133.5, _desk + 6.8, const Radius.circular(0.6)), Paint()..color = const Color(0xFFD9B58A));
    c.drawRRect(RRect.fromLTRBR(56, _desk, 158, _desk + 2.6, const Radius.circular(0.6)), Paint()..color = const Color(0xFF8B5E3C));
    c.drawRect(const Rect.fromLTRB(56, _desk, 158, _desk + 0.5), Paint()..color = const Color(0xFFA87650));

    // Books to read next, at the far end.
    var y = _desk;
    for (final (i, colour) in const [Color(0xFF2F5D7C), Color(0xFFC79A4B), Color(0xFF8E3B3B)].indexed) {
      final x = 139.0 + (i.isOdd ? 1.2 : 0);
      final w = 15.0 - i * 1.4;
      c.drawRRect(RRect.fromLTRBR(x, y - 2.3, x + w, y, const Radius.circular(0.4)), Paint()..color = colour);
      c.drawRect(Rect.fromLTRB(x + w - 0.9, y - 1.8, x + w - 0.3, y - 0.5), Paint()..color = const Color(0x66FFFFFF));
      y -= 2.3;
    }

    // Her tea, still warm.
    final mug = room.sky == RoomSky.night ? const Color(0xFF9FB0C4) : const Color(0xFFB9C7D6);
    c.drawRRect(RRect.fromLTRBR(117, _desk - 6, 123, _desk, const Radius.circular(1.2)), Paint()..color = mug);
    c.drawCircle(const Offset(123.9, _desk - 3.4), 1.4, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = mug);
    c.drawOval(Rect.fromCenter(center: const Offset(120, _desk - 6), width: 6, height: 1.3), Paint()..color = const Color(0xFF4A2C1D));
    final steam = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5
      ..strokeCap = StrokeCap.round
      ..color = Color.fromRGBO(255, 255, 255, room.sky == RoomSky.day ? 0.5 : 0.35);
    for (final x0 in const [119.0, 121.2]) {
      final p = Path()..moveTo(x0, _desk - 7);
      for (var k = 1; k <= 5; k++) {
        p.lineTo(x0 + math.sin(k * 1.1 + x0) * 0.8, _desk - 7 - k * 1.3);
      }
      c.drawPath(p, steam);
    }

    // The lamp: its foot, its arm and the shade, turned to her book.
    final metal = Paint()
      ..color = const Color(0xFF283131)
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    c.drawOval(Rect.fromCenter(center: const Offset(100, _desk - 0.4), width: 9, height: 1.8), Paint()..color = const Color(0xFF283131));
    c.drawPath(Path()..moveTo(100, _desk - 0.8)..lineTo(106, 42)..lineTo(_lampPivot.dx, _lampPivot.dy), metal);
    final (b1, b2, f1, f2) = _shade();
    c.drawPath(Path()..moveTo(b1.dx, b1.dy)..lineTo(f1.dx, f1.dy)..lineTo(f2.dx, f2.dy)..lineTo(b2.dx, b2.dy)..close(), Paint()..color = const Color(0xFF2F4A46));
    if (lit > 0) {
      c.drawLine(f1, f2, Paint()
        ..color = Color.fromRGBO(255, 226, 168, lit)
        ..strokeWidth = 0.7
        ..strokeCap = StrokeCap.round);
    }

    // The book you're reading: open in her hands, or closed and waiting.
    final book = room.book;
    if (book == null) return;
    final reading = room.mood != RoomMood.waiting && wake >= 1;
    if (reading) {
      c.drawRect(const Rect.fromLTRB(57.6, _desk - 0.8, 75.6, _desk), Paint()..color = book);
      final pages = Path()
        ..moveTo(58, _desk - 0.8)
        ..quadraticBezierTo(62.2, _desk - 3.6, 66.6, _desk - 2.2)
        ..quadraticBezierTo(71, _desk - 3.6, 75.2, _desk - 0.8)
        ..close();
      c.drawPath(pages, Paint()..color = const Color(0xFFF6EEDC));
      final line = Paint()
        ..color = const Color(0x33000000)
        ..strokeWidth = 0.25;
      c.drawLine(const Offset(66.6, _desk - 2.2), const Offset(66.6, _desk - 0.8), line);
      for (var k = 0; k < 3; k++) {
        c.drawLine(Offset(60 + k * 0.4, _desk - 1.9 + k * 0.35), Offset(65, _desk - 2.4 + k * 0.35), line);
        c.drawLine(Offset(68.2, _desk - 2.4 + k * 0.35), Offset(73.4 - k * 0.4, _desk - 1.9 + k * 0.35), line);
      }
    } else {
      c.drawRRect(RRect.fromLTRBR(58.5, _desk - 2.4, 73, _desk, const Radius.circular(0.4)), Paint()..color = book);
      c.drawRect(const Rect.fromLTRB(59.2, _desk - 1.9, 72.6, _desk - 0.5), Paint()..color = const Color(0xFFF2E8D4));
      c.drawRect(const Rect.fromLTRB(70.4, _desk - 2.4, 71, _desk + 2), Paint()..color = const Color(0xFFC0473A));
    }
  }

  /// The shade's back corners and its opening, pointed at her book.
  (Offset, Offset, Offset, Offset) _shade() {
    const target = Offset(68, 60);
    final d = (target - _lampPivot) / (target - _lampPivot).distance;
    final n = Offset(d.dy, -d.dx);
    return (_lampPivot + n * 1.4, _lampPivot - n * 1.4, _lampPivot + d * 6.5 + n * 3.8, _lampPivot + d * 6.5 - n * 3.8);
  }

  // ----------------------------------------------------------------- her

  void _girl() {
    final pose = room.welcomeBack ? _Pose.wake(_Pose.of(room.mood), wake) : _Pose.of(room.mood);
    // Her legs: the near one, under the desk.
    final trousers = Paint()
      ..color = _trousers
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    const knee = Offset(53.2, 66.2), ankle = Offset(54.4, 82.2);
    c.drawLine(knee, ankle, trousers..strokeWidth = 4.4);
    c.drawRRect(RRect.fromLTRBR(52.4, 81.6, 59.4, 84.6, const Radius.circular(1.3)), Paint()..color = const Color(0xFF5A3A2E));

    // Her body, leaning from the hip (her back rounds as she leans).
    final hunch = pose.lean.clamp(0.0, 1.0) * 3.0;
    c.save();
    c.translate(_hip.dx, _hip.dy);
    c.rotate(pose.lean);
    c.drawRect(const Rect.fromLTRB(-0.2, -24.6, 2.6, -20.4), Paint()..color = _skinShade);
    final torso = Path()
      ..moveTo(-5.6, 1.6)
      ..lineTo(-5.8, -8)
      ..quadraticBezierTo(-6.0 - hunch, -16.5, -2.2, -20.6)
      ..quadraticBezierTo(1.2, -22.4, 3.6, -20.4)
      ..quadraticBezierTo(6.4, -16.5, 5.9, -10.5)
      ..quadraticBezierTo(5.4, -4, 5.6, 1.6)
      ..close();
    c.drawPath(
        torso,
        Paint()
          ..shader = const LinearGradient(colors: [Color(0xFF2E5357), _sweater, Color(0xFF4F8A86)], stops: [0, 0.5, 1])
              .createShader(const Rect.fromLTRB(-6, -22, 6, 2)));
    c.drawRRect(RRect.fromLTRBR(-1.4, -22.8, 3.4, -20.2, const Radius.circular(1.2)), Paint()..color = const Color(0xFF4F8A86));
    c.restore();
    // Her hips on the seat, under the sweater's hem.
    c.drawOval(Rect.fromCenter(center: _hip + const Offset(-1.2, 0.9), width: 11.6, height: 6.6), Paint()..color = _trousers);
    c.drawLine(_hip + const Offset(-1, 0.4), knee, trousers..strokeWidth = 6.2);

    // Her near arm: under her head while she sleeps on it, over it otherwise.
    final asleep = pose.lean > 0.5;
    if (!asleep) _headAt(pose);
    final shoulder = _hip + _rotate(const Offset(1.2, -19), pose.lean);
    final sleeve = Paint()
      ..color = _sleeve
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    c.drawLine(shoulder, pose.elbow, sleeve..strokeWidth = 3.8);
    c.drawLine(pose.elbow, pose.hand, sleeve..strokeWidth = 3.3);
    c.drawCircle(pose.hand, 1.7, Paint()..color = _skin);
    if (asleep) _headAt(pose);
  }

  void _headAt(_Pose pose) {
    c.save();
    c.translate(_hip.dx, _hip.dy);
    c.rotate(pose.lean);
    _head(pose);
    c.restore();
  }

  /// Her head, in the body's frame (from the hip), turned to the right.
  void _head(_Pose pose) {
    const neck = Offset(1.2, -22.2);
    c.save();
    c.translate(neck.dx, neck.dy);
    c.rotate(pose.tilt);
    c.translate(0.6, -7.4);
    final hair = Paint()..color = _hair;
    c.drawCircle(const Offset(-6.4, -3.6), 3.0, hair);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(-4.4, -2.9), width: 1.4, height: 2.8), const Radius.circular(0.5)),
        Paint()..color = const Color(0xFFD0604A));
    c.drawCircle(Offset.zero, 6.2, Paint()..color = _skin);
    c.drawCircle(const Offset(6.1, 1.0), 1.0, Paint()..color = _skin);
    c.drawPath(
        Path()
          ..arcTo(Rect.fromCircle(center: Offset.zero, radius: 6.7), -0.61, -3.58, true)
          ..lineTo(-1.8, 3.4)
          ..quadraticBezierTo(-0.6, -1.2, 2.2, -2.5)
          ..quadraticBezierTo(4.4, -3.0, 5.5, -3.7)
          ..close(),
        hair);
    c.drawPath(Path()..moveTo(1.0, -6.0)..quadraticBezierTo(5.0, -5.2, 6.4, -1.8)..quadraticBezierTo(4.2, -3.4, 1.6, -3.2)..close(), hair);
    c.drawOval(Rect.fromCenter(center: const Offset(-0.4, 1.2), width: 2.0, height: 2.8), Paint()..color = _skinShade);
    c.drawCircle(const Offset(2.9, 2.0), 1.1, Paint()..color = const Color(0x4DF2917F));
    // Her eyes and mouth.
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.42
      ..strokeCap = StrokeCap.round;
    final eye = Offset(3.8, -0.2 + pose.lookDown * 0.5);
    switch (pose.eyes) {
      case _Eyes.open:
        c.drawCircle(eye, 0.62, Paint()..color = _ink);
      case _Eyes.asleep:
        c.drawArc(Rect.fromCircle(center: eye, radius: 0.9), 0.2, 2.6, false, stroke..color = _ink);
      case _Eyes.happy:
        c.drawArc(Rect.fromCircle(center: eye + const Offset(0, 0.4), radius: 0.9), math.pi + 0.25, math.pi - 0.5, false, stroke..color = _ink);
    }
    if (pose.smile >= 1.5) {
      c.drawPath(Path()..addArc(Rect.fromCircle(center: const Offset(4.3, 2.6), radius: 1.0), 0, math.pi)..close(), Paint()..color = _lips);
    } else if (pose.smile > 0) {
      c.drawArc(Rect.fromCircle(center: const Offset(4.0, 2.2), radius: 1.0), 0.3, 1.3 * pose.smile, false, stroke..color = _lips);
    } else {
      c.drawLine(const Offset(4.2, 3.0), const Offset(5.0, 3.0), stroke..color = _lips);
    }
    c.restore();
  }

  static Offset _rotate(Offset p, double a) => Offset(p.dx * math.cos(a) - p.dy * math.sin(a), p.dx * math.sin(a) + p.dy * math.cos(a));

  // ------------------------------------------------------------ the light

  void _lampLight() {
    // The room darkens as the light outside goes, unless her lamp is on.
    final dim = switch (room.sky) {
          RoomSky.day => 0.0,
          RoomSky.evening => 0.22,
          RoomSky.night => 0.36,
        } *
        (1 - lit);
    if (dim > 0) {
      c.drawPath(
          Path()
            ..fillType = PathFillType.evenOdd
            ..addRect(const Rect.fromLTWH(0, 0, 160, 100))
            ..addRect(_window),
          Paint()..color = Color.fromRGBO(12, 8, 26, dim));
    }
    if (lit <= 0) return;
    // The warmth of it across the room, its beam, the pool on the desk and the bulb.
    _glow(c, const Offset(80, 52), 64, Color.fromRGBO(255, 186, 110, 0.2 * lit));
    final (b1, b2, f1, f2) = _shade();
    Offset hit(Offset back, Offset front) {
      final dir = front - back;
      return front + dir * ((_desk - front.dy) / dir.dy);
    }

    final beam = Path()
      ..moveTo(f1.dx, f1.dy)
      ..lineTo(hit(b1, f1).dx, _desk)
      ..lineTo(hit(b2, f2).dx, _desk)
      ..lineTo(f2.dx, f2.dy)
      ..close();
    c.drawPath(
        beam,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color.fromRGBO(255, 217, 160, 0.34 * lit), Color.fromRGBO(255, 217, 160, 0.06 * lit)],
          ).createShader(beam.getBounds()));
    c.drawOval(Rect.fromCenter(center: const Offset(67, _desk + 0.2), width: 36, height: 3.4), Paint()..color = Color.fromRGBO(255, 222, 160, 0.38 * lit));
    final bulb = _lampPivot + (f1 + f2 - b1 - b2) / 2 * 0.82;
    _glow(c, bulb, 8, Color.fromRGBO(255, 228, 170, 0.85 * lit));
    c.drawCircle(bulb, 1.1, Paint()..color = Color.lerp(const Color(0xFF77706A), const Color(0xFFFFF1C9), lit)!);
  }

  void _extras() {
    final pose = room.welcomeBack ? _Pose.wake(_Pose.of(room.mood), wake) : _Pose.of(room.mood);
    // Asleep: z's above her head, fading as she wakes.
    final z = room.welcomeBack ? (1 - wake * 1.8).clamp(0.0, 1.0) : 0.0;
    if (z > 0) {
      final head = _hip + _rotate(const Offset(5.3, -28.4), pose.lean);
      for (final (i, (at, size)) in const [(Offset(4, -8), 3.0), (Offset(7.4, -12.4), 3.6), (Offset(11.2, -17.4), 4.2)].indexed) {
        _zee(head + at, size * 0.62, Color.fromRGBO(255, 255, 255, z * (0.9 - i * 0.2)));
      }
    }
    // Today's goal done: a few sparkles.
    if (pose.eyes == _Eyes.happy) {
      const gold = Color(0xFFFFE3A0);
      _sparkle(pose.hand + const Offset(3.6, -2.6), 2.0, gold);
      _sparkle(pose.hand + const Offset(7.0, 3.4), 1.3, gold);
      _sparkle(const Offset(84, 24), 1.6, gold);
    }
  }

  /// A "z", [size] across, drawn (no font needed).
  void _zee(Offset at, double size, Color colour) {
    c.drawPath(
        Path()
          ..moveTo(at.dx, at.dy)
          ..lineTo(at.dx + size, at.dy)
          ..lineTo(at.dx, at.dy + size)
          ..lineTo(at.dx + size, at.dy + size),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = size * 0.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = colour);
  }

  void _sparkle(Offset at, double size, Color colour) {
    if (size <= 0) return;
    final s = size, w = size * 0.28;
    c.drawPath(
        Path()
          ..moveTo(at.dx, at.dy - s)
          ..quadraticBezierTo(at.dx + w, at.dy - w, at.dx + s, at.dy)
          ..quadraticBezierTo(at.dx + w, at.dy + w, at.dx, at.dy + s)
          ..quadraticBezierTo(at.dx - w, at.dy + w, at.dx - s, at.dy)
          ..quadraticBezierTo(at.dx - w, at.dy - w, at.dx, at.dy - s)
          ..close(),
        Paint()..color = colour);
  }

  void _text(String text, Offset at, double size, Color colour) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontSize: size, color: colour, fontWeight: FontWeight.w800, height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(c, at);
    painter.dispose();
  }
}
