import 'dart:ui' show Color;

import '../palette.dart';

/// Thème « Rose » — valeurs de `[data-theme="rose"]` dans style.css.
const FamiliarPalette rosePalette = FamiliarPalette(
  id: 'rose',
  label: 'Rose',
  isLight: true,
  bg: Color(0xFFF6E9EE), // #f6e9ee
  bg2: Color(0xFFFFF6F8), // #fff6f8
  ink: Color(0xFF3A2530), // #3a2530
  // Ajusté pour WCAG AA : #8a6d79 → #866a76 (mute/bg2 4,35 → 4,56).
  mute: Color(0xFF866A76),
  acc: Color(0xFFD6336C), // #d6336c
  w1: Color(0xFFF4B6C8), // #f4b6c8
  w2: Color(0xFFD9C2F2), // #d9c2f2
  w3: Color(0xFFF7D9C4), // #f7d9c4
  // --glass: rgba(255,246,248,.6)
  glass: Color.from(alpha: 0.6, red: 255 / 255, green: 246 / 255, blue: 248 / 255),
);
