import 'dart:ui' show Color;

import '../palette.dart';

/// Thème « Nuit » — valeurs de `[data-theme="nuit"]` dans style.css.
const FamiliarPalette nuitPalette = FamiliarPalette(
  id: 'nuit',
  label: 'Nuit',
  isLight: false,
  bg: Color(0xFF0E1118), // #0e1118
  bg2: Color(0xFF1A2030), // #1a2030
  ink: Color(0xFFE8ECF4), // #e8ecf4
  mute: Color(0xFF8590A6), // #8590a6
  acc: Color(0xFF5EEAD4), // #5eead4
  w1: Color(0xFF1F4E79), // #1f4e79
  w2: Color(0xFF5B2A86), // #5b2a86
  w3: Color(0xFF0F766E), // #0f766e
  // --glass: rgba(24,30,44,.55)
  glass: Color.from(alpha: 0.55, red: 24 / 255, green: 30 / 255, blue: 44 / 255),
);
