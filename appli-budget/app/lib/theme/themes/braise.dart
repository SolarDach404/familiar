import 'dart:ui' show Color;

import '../palette.dart';

/// Thème « Braise » — valeurs de `[data-theme="braise"]` dans style.css.
const FamiliarPalette braisePalette = FamiliarPalette(
  id: 'braise',
  label: 'Braise',
  isLight: false,
  bg: Color(0xFF160B08), // #160b08
  bg2: Color(0xFF2A1510), // #2a1510
  ink: Color(0xFFF7E8DC), // #f7e8dc
  mute: Color(0xFFB38B78), // #b38b78
  acc: Color(0xFFFF8A3D), // #ff8a3d
  w1: Color(0xFF7A1F12), // #7a1f12
  w2: Color(0xFFB4491A), // #b4491a
  w3: Color(0xFF3B0F2A), // #3b0f2a
  // --glass: rgba(42,21,16,.55)
  glass: Color.from(alpha: 0.55, red: 42 / 255, green: 21 / 255, blue: 16 / 255),
);
