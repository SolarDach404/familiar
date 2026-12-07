import 'dart:ui' show Color;

import '../palette.dart';

/// Thème « Océan » — valeurs de `[data-theme="ocean"]` dans style.css.
const FamiliarPalette oceanPalette = FamiliarPalette(
  id: 'ocean',
  label: 'Océan',
  isLight: false,
  bg: Color(0xFF06141F), // #06141f
  bg2: Color(0xFF0D2A3D), // #0d2a3d
  ink: Color(0xFFE6F4FB), // #e6f4fb
  mute: Color(0xFF7FA6BD), // #7fa6bd
  acc: Color(0xFF35C2D8), // #35c2d8
  w1: Color(0xFF0B4A6B), // #0b4a6b
  w2: Color(0xFF1A7A8C), // #1a7a8c
  w3: Color(0xFF08243A), // #08243a
  // --glass: rgba(13,42,61,.55)
  glass: Color.from(alpha: 0.55, red: 13 / 255, green: 42 / 255, blue: 61 / 255),
);
