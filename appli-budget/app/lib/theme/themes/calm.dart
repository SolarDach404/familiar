import 'dart:ui' show Color;

import '../palette.dart';

/// Thème « Calm » — valeurs de `[data-theme="calm"]` dans style.css.
///
/// Thème par défaut. Le flou du verre est plus fort (blur 24, saturate 180 %).
const FamiliarPalette calmPalette = FamiliarPalette(
  id: 'calm',
  label: 'Calm',
  isLight: false,
  bg: Color(0xFF0F0F0E), // #0f0f0e
  bg2: Color(0xFF1A1A18), // #1a1a18
  ink: Color(0xFFF5F5F2), // #f5f5f2
  mute: Color(0xFF9B9B93), // #9b9b93
  acc: Color(0xFFD83C30), // #d83c30
  w1: Color(0xFF2B1511), // #2b1511
  w2: Color(0xFF1B1B1A), // #1b1b1a
  w3: Color(0xFF3A1A16), // #3a1a16
  // --glass: rgba(20,20,19,.55)
  glass: Color.from(alpha: 0.55, red: 20 / 255, green: 20 / 255, blue: 19 / 255),
  glassBlur: 24,
  glassSaturation: 1.8,
);
