import 'dart:ui' show Color;

import '../palette.dart';

/// Thème « Papier » — valeurs de `[data-theme="papier"]` dans style.css.
const FamiliarPalette papierPalette = FamiliarPalette(
  id: 'papier',
  label: 'Papier',
  isLight: true,
  bg: Color(0xFFEFE9DC), // #efe9dc
  bg2: Color(0xFFFBF8F1), // #fbf8f1
  ink: Color(0xFF26231E), // #26231e
  mute: Color(0xFF756E60), // #756e60
  acc: Color(0xFF2848D8), // #2848d8
  w1: Color(0xFFF5C9A8), // #f5c9a8
  w2: Color(0xFFC9D7F2), // #c9d7f2
  w3: Color(0xFFE8DCB8), // #e8dcb8
  // --glass: rgba(255,252,246,.6)
  glass: Color.from(alpha: 0.6, red: 255 / 255, green: 252 / 255, blue: 246 / 255),
);
