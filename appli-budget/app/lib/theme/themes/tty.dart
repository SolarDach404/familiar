import 'dart:ui' show Color;

import '../palette.dart';

/// Thème « TTY » — valeurs de `[data-theme="tty"]` dans style.css.
///
/// Police à chasse fixe (`--font: var(--mono)`).
const FamiliarPalette ttyPalette = FamiliarPalette(
  id: 'tty',
  label: 'TTY',
  isLight: false,
  bg: Color(0xFF020A04), // #020a04
  bg2: Color(0xFF06150A), // #06150a
  ink: Color(0xFFB7F5C4), // #b7f5c4
  mute: Color(0xFF4F8A5D), // #4f8a5d
  acc: Color(0xFF39FF6A), // #39ff6a
  w1: Color(0xFF03240E), // #03240e
  w2: Color(0xFF064D1C), // #064d1c
  w3: Color(0xFF021A09), // #021a09
  // --glass: rgba(3,16,7,.7)
  glass: Color.from(alpha: 0.7, red: 3 / 255, green: 16 / 255, blue: 7 / 255),
  mono: true,
);
