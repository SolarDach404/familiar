import 'dart:ui' show Color;

import '../palette.dart';

/// Thème « Contraste » — valeurs de `[data-theme="contraste"]` dans style.css.
///
/// Cartes bordées de blanc sur 2 px.
const FamiliarPalette contrastePalette = FamiliarPalette(
  id: 'contraste',
  label: 'Contraste',
  isLight: false,
  bg: Color(0xFF000000), // #000000
  bg2: Color(0xFF101010), // #101010
  ink: Color(0xFFFFFFFF), // #ffffff
  mute: Color(0xFFE0E0E0), // #e0e0e0
  acc: Color(0xFFFFE600), // #ffe600
  w1: Color(0xFF000000), // #000000
  w2: Color(0xFF000000), // #000000
  w3: Color(0xFF000000), // #000000
  // --glass: rgba(0,0,0,.92)
  glass: Color.from(alpha: 0.92, red: 0 / 255, green: 0 / 255, blue: 0 / 255),
  cardBorderWidth: 2,
  cardBorderColor: Color(0xFFFFFFFF),
);
