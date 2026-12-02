import 'package:flutter/material.dart';

/// Cloro's colours, built around Dewey's turquoise (docs/DESIGN_LANGUAGE.md
/// §3.1).
///
/// The page colours change between light and dark; the accents don't, and
/// each has a darker *lip* for the chunky 3D edge under buttons, steps and
/// tappable cards. Rules: one [coral] action per screen; [lamp] means
/// progress or reward and nothing else; [fern] only for success; [berry]
/// only for errors; [turquoise] is Dewey's and his things'. Text is
/// [abyss] (light pages) or [seafoam] (dark), never black. Every text
/// pairing here is at least 4.5:1.
@immutable
class LibraryPalette {
  const LibraryPalette._({
    required this.dark,
    required this.page,
    required this.surface,
    required this.border,
    required this.borderLip,
    required this.disabled,
    required this.textSoft,
    required this.text,
    required this.progress,
    required this.successText,
    required this.infoText,
    required this.errorText,
  });

  final bool dark;

  /// Mist (light) or Deep sea (dark): the page.
  final Color page;

  /// Foam (light) or Deep sea's cards (dark): cards and sheets.
  final Color surface;

  /// Sea glass: borders, tracks and dividers.
  final Color border;

  /// The lip under a bordered (secondary) card or button.
  final Color borderLip;

  /// Disabled items and placeholders only.
  final Color disabled;

  /// Slate: secondary text.
  final Color textSoft;

  /// Abyss (light) or Seafoam (dark): text.
  final Color text;

  /// Lamp (light) or Lamp glow (dark): progress on this page.
  final Color progress;

  /// Fern, Lagoon and Berry as text on this page.
  final Color successText;
  final Color infoText;
  final Color errorText;

  // The accents, the same on both pages, each with its lip.

  /// The one action colour: primary buttons, the current step.
  static const coral = Color(0xFFCF4330);
  static const coralLip = Color(0xFF9F2F20);

  /// Dewey's own colour (with Abyss text on it).
  static const turquoise = Color(0xFF2CB9BC);
  static const turquoiseLip = Color(0xFF1B8C8F);

  /// Turquoise deep enough for white text: chosen chips, the streak pill.
  static const turquoiseDeep = Color(0xFF0E7C82);
  static const turquoiseDeepLip = Color(0xFF09585D);

  /// Progress and rewards.
  static const lamp = Color(0xFFF2B544);
  static const lampLip = Color(0xFFC68A1E);

  /// Success.
  static const fern = Color(0xFF2B7D45);
  static const fernLip = Color(0xFF1E5C32);

  /// Links and information.
  static const lagoon = Color(0xFF2364A8);
  static const lagoonLip = Color(0xFF194B80);

  /// Errors and danger.
  static const berry = Color(0xFFBB2D44);
  static const berryLip = Color(0xFF8C1F32);

  static const abyss = Color(0xFF12333B);
  static const seafoam = Color(0xFFE3F6F4);
  static const lampGlow = Color(0xFFFFCE73);

  static const light = LibraryPalette._(
    dark: false,
    page: Color(0xFFEFF8F7),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFCBE4E2),
    borderLip: Color(0xFFA6CCCA),
    disabled: Color(0xFF8FA9AB),
    textSoft: Color(0xFF4D676C),
    text: abyss,
    progress: lamp,
    successText: fern,
    infoText: lagoon,
    errorText: berry,
  );

  static const darkPage = LibraryPalette._(
    dark: true,
    page: Color(0xFF0D2127),
    surface: Color(0xFF15313A),
    border: Color(0xFF23464F),
    borderLip: Color(0xFF061217),
    disabled: Color(0xFF5F7A80),
    textSoft: Color(0xFF9FC0C4),
    text: seafoam,
    progress: lampGlow,
    successText: Color(0xFF7FD69A),
    infoText: Color(0xFF8CC3F5),
    errorText: Color(0xFFFF8F9C),
  );

  /// The palette for the page [context] is on.
  static LibraryPalette of(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? darkPage : light;

  /// The lip shade for one of the accents (a darker shade for any other).
  static Color lipFor(Color colour) => switch (colour) {
        coral => coralLip,
        turquoise => turquoiseLip,
        turquoiseDeep => turquoiseDeepLip,
        lamp => lampLip,
        fern => fernLip,
        lagoon => lagoonLip,
        berry => berryLip,
        _ => Color.lerp(colour, const Color(0xFF000000), 0.28)!,
      };

  /// Text on a filled [colour]: Abyss on Lamp and Turquoise, white on the
  /// deeper accents.
  static Color onFill(Color colour) => colour == lamp || colour == lampGlow || colour == turquoise ? abyss : const Color(0xFFFFFFFF);
}
