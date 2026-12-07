import 'dart:ui' show Color;

import '../palette.dart';

/// Thème « Forêt » — valeurs de `[data-theme="foret"]` dans style.css.
const FamiliarPalette foretPalette = FamiliarPalette(
  id: 'foret',
  label: 'Forêt',
  isLight: false,
  bg: Color(0xFF0A140D), // #0a140d
  bg2: Color(0xFF15281A), // #15281a
  ink: Color(0xFFE8F3E6), // #e8f3e6
  mute: Color(0xFF86A88A), // #86a88a
  acc: Color(0xFF7BD36B), // #7bd36b
  w1: Color(0xFF1D5A2C), // #1d5a2c
  w2: Color(0xFF3B7F3A), // #3b7f3a
  w3: Color(0xFF0C2A16), // #0c2a16
  // --glass: rgba(21,40,26,.55)
  glass: Color.from(alpha: 0.55, red: 21 / 255, green: 40 / 255, blue: 26 / 255),
);
