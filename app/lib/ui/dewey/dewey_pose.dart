import 'dart:ui' show Offset, lerpDouble;

/// How Dewey, Cloro's librarian owl, feels (docs/DESIGN_LANGUAGE.md §2).
enum DeweyMood {
  /// Today's goal met.
  proud,

  /// Reading today, on track.
  pleased,

  /// A session starts, or a comeback.
  motivated,

  /// Nothing read yet, before your reading time.
  expectant,

  /// Evening, and the streak is at risk.
  worried,

  /// Still nothing late in the day, or you skim.
  stern,

  /// A missed day, saved by a bookmark.
  angry,

  /// The streak broke.
  heartbroken,

  /// Reading past bedtime.
  sleepy,

  /// Away four days or more: asleep on the shelf.
  dusty,

  /// A book finished, a milestone day.
  celebrating,

  /// Word meanings, tips, the report card.
  wise,
}

/// What he holds or wears, or what floats around him, by mood.
enum DeweyProp {
  /// A pocket watch, in his wing.
  watch,

  /// A book hugged to his chest.
  book,

  /// Puffs of steam above his head.
  steam,

  /// A tear under one eye.
  tear,

  /// Fogged-up glasses.
  fog,

  /// A floppy nightcap.
  nightcap,

  /// Z's drifting up.
  zzz,

  /// A cobweb from his head to the shelf.
  cobweb,

  /// A grey veil of dust.
  dust,

  /// Paper leaves falling around him.
  leaves,

  /// Little four-point sparkles.
  sparkles,

  /// A glint on his glasses.
  glint,

  /// Flushed cheeks.
  flush,
}

/// Dewey's pose: every value he blends between as his mood changes.
///
/// Eyes: [eyeOpen] (0 shut, 1 wide), [eyeSmile] (the lower lid pushing up;
/// shut and smiling draws happy arcs), [pupil] (size), [look] (where the
/// pupils point, each axis -1..1). Brows: [browTilt] (-1 angry, inner ends
/// down; 1 worried, inner ends up) and [browLift]. Ear tufts: [tuft]
/// (up and out when positive, flat back when negative) and [tuftDroop].
/// [beakOpen] (0 shut, 1 wide), [glassesDrop] (0 on his eyes, 1 slid down
/// the beak), [tilt] (radians, clockwise), [squash] (below 1 slumped, above
/// stretched), [puff] (feathers puffed out). Wings: radians from hanging
/// down, clockwise on screen, so a raised left wing is positive and a
/// raised right wing negative; crossing in front of him is the other sign.
/// [leftReach] and [rightReach] shorten a wing (1 its full length), so a
/// wing tip lands on his chin, his beak or what he holds.
class DeweyPose {
  const DeweyPose({
    this.eyeOpen = 0.85,
    this.eyeSmile = 0,
    this.pupil = 1,
    this.look = Offset.zero,
    this.browTilt = 0,
    this.browLift = 0.2,
    this.tuft = 0.1,
    this.tuftDroop = 0,
    this.beakOpen = 0,
    this.glassesDrop = 0,
    this.tilt = 0,
    this.squash = 1,
    this.puff = 0,
    this.leftWing = 0.05,
    this.rightWing = -0.05,
    this.leftReach = 1,
    this.rightReach = 1,
    this.props = const {},
  });

  final double eyeOpen;
  final double eyeSmile;
  final double pupil;
  final Offset look;
  final double browTilt;
  final double browLift;
  final double tuft;
  final double tuftDroop;
  final double beakOpen;
  final double glassesDrop;
  final double tilt;
  final double squash;
  final double puff;
  final double leftWing;
  final double rightWing;
  final double leftReach;
  final double rightReach;

  /// Each prop's strength, 0 (gone) to 1 (fully there): props fade in and
  /// out as he changes mood.
  final Map<DeweyProp, double> props;

  double prop(DeweyProp p) => props[p] ?? 0;

  /// His pose for [mood].
  static DeweyPose of(DeweyMood mood) => switch (mood) {
        DeweyMood.proud => const DeweyPose(
            eyeOpen: 0,
            eyeSmile: 1,
            browLift: 0.6,
            tuft: 0.28,
            tilt: -0.06,
            squash: 1.03,
            leftWing: 0.32,
            rightWing: -0.32,
            props: {DeweyProp.sparkles: 1, DeweyProp.flush: 0.35},
          ),
        DeweyMood.pleased => const DeweyPose(eyeOpen: 0.95, eyeSmile: 0.62, browTilt: 0.15, browLift: 0.45, tuft: 0.14, tilt: 0.04, props: {DeweyProp.flush: 0.2}),
        DeweyMood.motivated => const DeweyPose(
            eyeOpen: 1,
            eyeSmile: 0.15,
            pupil: 1.05,
            browTilt: -0.3,
            browLift: 0.6,
            tuft: 0.42,
            beakOpen: 0.45,
            tilt: -0.03,
            squash: 1.05,
            leftWing: 2.05,
            rightWing: -2.05,
          ),
        DeweyMood.expectant => const DeweyPose(
            eyeOpen: 0.86,
            pupil: 0.95,
            look: Offset(-0.35, 0.6),
            browTilt: -0.15,
            browLift: 0.2,
            tuft: 0.15,
            tilt: 0.05,
            leftWing: -0.47,
            rightWing: -0.08,
            leftReach: 0.8,
            props: {DeweyProp.watch: 1},
          ),
        DeweyMood.worried => const DeweyPose(
            eyeOpen: 1,
            pupil: 0.78,
            look: Offset(0, -0.1),
            browTilt: 0.95,
            browLift: 0.35,
            tuft: -0.15,
            tuftDroop: 0.2,
            beakOpen: 0.18,
            squash: 0.97,
            leftWing: -0.56,
            rightWing: 0.56,
            leftReach: 0.79,
            rightReach: 0.79,
            props: {DeweyProp.book: 1},
          ),
        DeweyMood.stern => const DeweyPose(
            eyeOpen: 0.48,
            pupil: 0.9,
            look: Offset(0, 0.15),
            browTilt: -0.7,
            browLift: 0,
            tuft: 0,
            glassesDrop: 1,
            tilt: -0.02,
            leftWing: 0.05,
            rightWing: 1.87,
            rightReach: 0.72,
          ),
        DeweyMood.angry => const DeweyPose(
            eyeOpen: 0.72,
            pupil: 0.72,
            browTilt: -1,
            browLift: 0,
            tuft: -0.6,
            beakOpen: 0.35,
            squash: 1.06,
            puff: 1,
            leftWing: 0.55,
            rightWing: -0.55,
            props: {DeweyProp.steam: 1, DeweyProp.flush: 0.85},
          ),
        DeweyMood.heartbroken => const DeweyPose(
            eyeOpen: 0.7,
            pupil: 0.9,
            look: Offset(0, 0.55),
            browTilt: 1,
            browLift: 0.1,
            tuft: -0.1,
            tuftDroop: 1,
            beakOpen: 0.12,
            glassesDrop: 0.25,
            tilt: 0.09,
            squash: 0.94,
            leftWing: 0.18,
            rightWing: -0.18,
            props: {DeweyProp.tear: 1, DeweyProp.fog: 0.7},
          ),
        DeweyMood.sleepy => const DeweyPose(
            eyeOpen: 0.16,
            look: Offset(0, 0.2),
            browTilt: 0.3,
            browLift: 0,
            tuft: 0,
            tuftDroop: 0.55,
            beakOpen: 0.55,
            glassesDrop: 0.35,
            tilt: 0.1,
            squash: 0.98,
            leftWing: 0.08,
            rightWing: -0.08,
            props: {DeweyProp.nightcap: 1, DeweyProp.zzz: 0.6},
          ),
        DeweyMood.dusty => const DeweyPose(
            eyeOpen: 0,
            browTilt: 0.2,
            browLift: 0,
            tuft: 0,
            tuftDroop: 0.85,
            glassesDrop: 0.65,
            tilt: 0.15,
            squash: 0.95,
            leftWing: 0.1,
            rightWing: -0.1,
            props: {DeweyProp.cobweb: 1, DeweyProp.dust: 1, DeweyProp.zzz: 1},
          ),
        DeweyMood.celebrating => const DeweyPose(
            eyeOpen: 0,
            eyeSmile: 1,
            browLift: 0.8,
            tuft: 0.5,
            beakOpen: 0.75,
            tilt: -0.04,
            squash: 1.07,
            leftWing: 2.5,
            rightWing: -2.5,
            props: {DeweyProp.leaves: 1, DeweyProp.sparkles: 1, DeweyProp.flush: 0.3},
          ),
        DeweyMood.wise => const DeweyPose(
            eyeOpen: 0.78,
            eyeSmile: 0.1,
            pupil: 0.95,
            look: Offset(-0.45, -0.45),
            browTilt: -0.1,
            browLift: 0.55,
            tuft: 0.2,
            tilt: -0.07,
            leftWing: -1.67,
            rightWing: -0.05,
            leftReach: 0.8,
            props: {DeweyProp.glint: 1},
          ),
      };

  /// Between [a] and [b], [t] of the way (props cross-fade).
  static DeweyPose lerp(DeweyPose a, DeweyPose b, double t) {
    if (t <= 0) return a;
    if (t >= 1) return b;
    double l(double x, double y) => lerpDouble(x, y, t)!;
    return DeweyPose(
      eyeOpen: l(a.eyeOpen, b.eyeOpen),
      eyeSmile: l(a.eyeSmile, b.eyeSmile),
      pupil: l(a.pupil, b.pupil),
      look: Offset.lerp(a.look, b.look, t)!,
      browTilt: l(a.browTilt, b.browTilt),
      browLift: l(a.browLift, b.browLift),
      tuft: l(a.tuft, b.tuft),
      tuftDroop: l(a.tuftDroop, b.tuftDroop),
      beakOpen: l(a.beakOpen, b.beakOpen),
      glassesDrop: l(a.glassesDrop, b.glassesDrop),
      tilt: l(a.tilt, b.tilt),
      squash: l(a.squash, b.squash),
      puff: l(a.puff, b.puff),
      leftWing: l(a.leftWing, b.leftWing),
      rightWing: l(a.rightWing, b.rightWing),
      leftReach: l(a.leftReach, b.leftReach),
      rightReach: l(a.rightReach, b.rightReach),
      props: {
        for (final p in {...a.props.keys, ...b.props.keys}) p: l(a.prop(p), b.prop(p)),
      },
    );
  }

  /// This pose with its eyes shut by [blink] (0 as posed, 1 shut): blinking
  /// never opens shut eyes.
  DeweyPose blinking(double blink) {
    if (blink <= 0) return this;
    return DeweyPose(
      eyeOpen: eyeOpen * (1 - blink.clamp(0.0, 1.0)),
      eyeSmile: eyeSmile,
      pupil: pupil,
      look: look,
      browTilt: browTilt,
      browLift: browLift,
      tuft: tuft,
      tuftDroop: tuftDroop,
      beakOpen: beakOpen,
      glassesDrop: glassesDrop,
      tilt: tilt,
      squash: squash,
      puff: puff,
      leftWing: leftWing,
      rightWing: rightWing,
      leftReach: leftReach,
      rightReach: rightReach,
      props: props,
    );
  }

  /// This pose with the beak moving as he talks: [talk] 0..1 of a syllable.
  DeweyPose talking(double talk) {
    if (talk <= 0) return this;
    final open = (beakOpen + 0.5 * talk).clamp(0.0, 1.0);
    return DeweyPose(
      eyeOpen: eyeOpen,
      eyeSmile: eyeSmile,
      pupil: pupil,
      look: look,
      browTilt: browTilt,
      browLift: browLift,
      tuft: tuft,
      tuftDroop: tuftDroop,
      beakOpen: open,
      glassesDrop: glassesDrop,
      tilt: tilt,
      squash: squash,
      puff: puff,
      leftWing: leftWing,
      rightWing: rightWing,
      leftReach: leftReach,
      rightReach: rightReach,
      props: props,
    );
  }
}
