import 'package:flutter/material.dart';

/// Cloro's colours, named after the library (docs/DESIGN_LANGUAGE.md §3.1).
///
/// The page colours change between light and dark; the accents don't, and
/// each has a darker *lip* for the chunky 3D edge under buttons, steps and
/// tappable cards. Rules: one [scarf] action per screen; [lamp] means
/// progress or reward and nothing else; [moss] only for success; [berry]
/// only for errors. Text is [ink] (light) or [cream] (dark), never black.
/// Every text pairing here is at least 4.5:1.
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

  /// Parchment (light) or Midnight (dark): the page.
  final Color page;

  /// Vellum (light) or Lamplit (dark): cards and sheets.
  final Color surface;

  /// Shelf dust: borders, tracks and dividers.
  final Color border;

  /// The lip under a bordered (secondary) card or button.
  final Color borderLip;

  /// Pencil: disabled items and placeholders only.
  final Color disabled;

  /// Graphite: secondary text.
  final Color textSoft;

  /// Ink (light) or Cream (dark): text.
  final Color text;

  /// Lamp (light) or Lamp glow (dark): progress on this page.
  final Color progress;

  /// Moss, Dusk and Berry as text on this page.
  final Color successText;
  final Color infoText;
  final Color errorText;

  // The accents, the same on both pages, each with its lip.
  static const scarf = Color(0xFFC8452D);
  static const scarfLip = Color(0xFF963220);
  static const tawny = Color(0xFF9A6234);
  static const tawnyLip = Color(0xFF73471F);
  static const lamp = Color(0xFFF2B544);
  static const lampLip = Color(0xFFC68A1E);
  static const moss = Color(0xFF4E7638);
  static const mossLip = Color(0xFF3A5929);
  static const dusk = Color(0xFF3F6497);
  static const duskLip = Color(0xFF2D4A73);
  static const berry = Color(0xFFB23A48);
  static const berryLip = Color(0xFF86283A);

  static const ink = Color(0xFF3A2C24);
  static const cream = Color(0xFFF3EAD8);
  static const lampGlow = Color(0xFFFFCE73);

  static const light = LibraryPalette._(
    dark: false,
    page: Color(0xFFF6EEDC),
    surface: Color(0xFFFFF9EE),
    border: Color(0xFFE6DAC3),
    borderLip: Color(0xFFCDBFA5),
    disabled: Color(0xFFA39383),
    textSoft: Color(0xFF6B5E53),
    text: ink,
    progress: lamp,
    successText: moss,
    infoText: dusk,
    errorText: berry,
  );

  static const darkPage = LibraryPalette._(
    dark: true,
    page: Color(0xFF1D2230),
    surface: Color(0xFF2A3142),
    border: Color(0xFF3A4256),
    borderLip: Color(0xFF141925),
    disabled: Color(0xFF6E7488),
    textSoft: Color(0xFFB9B2A6),
    text: cream,
    progress: lampGlow,
    successText: Color(0xFF8FBF73),
    infoText: Color(0xFF8FB3E6),
    errorText: Color(0xFFF08A93),
  );

  /// The palette for the page [context] is on.
  static LibraryPalette of(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? darkPage : light;

  /// The lip shade for one of the accents (a darker shade for any other).
  static Color lipFor(Color colour) => switch (colour) {
        scarf => scarfLip,
        tawny => tawnyLip,
        lamp => lampLip,
        moss => mossLip,
        dusk => duskLip,
        berry => berryLip,
        _ => Color.lerp(colour, const Color(0xFF000000), 0.28)!,
      };

  /// Text on a filled [colour]: Ink on Lamp, white on the other accents.
  static Color onFill(Color colour) => colour == lamp || colour == lampGlow ? ink : const Color(0xFFFFFFFF);
}
