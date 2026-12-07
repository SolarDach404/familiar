import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../core/kv_store.dart';
import 'auto_theme.dart';
import 'briefing.dart';
import 'color_math.dart';
import 'familiar_theme.dart';
import 'palette.dart';
import 'theme_code.dart';
import 'themes/themes.dart';
import 'tokens.dart';
import 'wallpapers.dart';

/// Clés de réglages (préfixe `theme.`).
abstract final class ThemeKeys {
  static const id = 'theme.id';
  static const custom = 'theme.custom';
  static const wallpaper = 'theme.wallpaper';
  static const wallpapers = 'theme.wallpapers';
  static const veil = 'theme.veil';
  static const eco = 'theme.eco';
  static const auto = 'theme.auto';
  static const look = 'theme.look';
}

/// État du module thème.
@immutable
class ThemeSettings {
  const ThemeSettings({
    this.themeId = kDefaultThemeId,
    this.custom,
    this.wallpaperId,
    this.imported = const [],
    this.veil = FamiliarTokens.defaultVeil,
    this.eco = false,
    this.autoTheme = const AutoThemeConfig(),
    this.lastChangeAuto = false,
    this.look = BriefingLook.nocturne,
  });

  /// Thème courant (`calm` … `contraste`, ou `perso`).
  final String themeId;

  /// Les 8 couleurs `#rrggbb` du thème Perso, ou `null` s'il n'existe pas.
  final List<String>? custom;

  /// Fond choisi : `null` = par défaut (Calm → vagues noires, sinon fond
  /// animé), [kNoWallpaper] = aucun, sinon id d'un fond intégré/importé.
  final String? wallpaperId;

  /// Noms de fichiers des fonds importés (8 au plus).
  final List<String> imported;

  /// Voile (0–100) : opacité de la couleur bg posée sur le fond d'écran.
  final int veil;

  /// Mode économie : ni flou ni animation.
  final bool eco;

  final AutoThemeConfig autoTheme;

  /// Le dernier changement de thème vient du thème automatique
  /// (la transition dure alors `autoTheme.fade` secondes).
  final bool lastChangeAuto;

  /// Style des thèmes Briefing (Nocturne, Plasma, Verre liquide…).
  final BriefingLook look;

  bool get hasCustom => custom != null;

  /// Palette effective.
  FamiliarPalette get palette {
    if (themeId == kPersoThemeId && custom != null) return FamiliarPalette.custom(custom!);
    return builtinPalette(themeId, look: look) ?? briefingPalette(BriefingAccent.champagne, look);
  }

  /// Thèmes proposés (bouton « Thème suivant », menus) : les 16 intégrés,
  /// plus Perso s'il est défini.
  List<String> get themeIds => [for (final p in kBuiltinPalettes) p.id, if (hasCustom) kPersoThemeId];

  List<Wallpaper> get allWallpapers => [...kBuiltinWallpapers, for (final f in imported) Wallpaper.imported(f)];

  /// Fond réellement affiché, ou `null` pour le fond animé.
  Wallpaper? get effectiveWallpaper {
    final id = wallpaperId;
    if (id == null) return themeId == 'calm' ? kCalmDefaultWallpaper : null;
    if (id == kNoWallpaper) return null;
    for (final w in allWallpapers) {
      if (w.id == id) return w;
    }
    return null;
  }

  ThemeSettings copyWith({
    String? themeId,
    List<String>? custom,
    String? wallpaperId,
    bool clearWallpaper = false,
    List<String>? imported,
    int? veil,
    bool? eco,
    AutoThemeConfig? autoTheme,
    bool? lastChangeAuto,
    BriefingLook? look,
  }) => ThemeSettings(
    themeId: themeId ?? this.themeId,
    custom: custom ?? this.custom,
    wallpaperId: clearWallpaper ? null : (wallpaperId ?? this.wallpaperId),
    imported: imported ?? this.imported,
    veil: veil ?? this.veil,
    eco: eco ?? this.eco,
    autoTheme: autoTheme ?? this.autoTheme,
    lastChangeAuto: lastChangeAuto ?? false,
    look: look ?? this.look,
  );
}

/// Horloge du thème automatique (surchargeable en test).
final themeClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Générateur aléatoire de « Surprise me » (surchargeable en test).
final themeRandomProvider = Provider<math.Random>((ref) => math.Random());

/// Contrôleur du thème : choix, Perso, fonds, voile, éco, thème automatique.
class ThemeController extends Notifier<ThemeSettings> {
  Timer? _timer;
  String _lastAutoKey = '';

  KeyValueStore get _kv => ref.read(keyValueStoreProvider);

  @override
  ThemeSettings build() {
    final kv = ref.watch(keyValueStoreProvider);
    ref.onDispose(() {
      _timer?.cancel();
      _timer = null;
    });
    List<String>? custom;
    final rawCustom = kv.get(ThemeKeys.custom);
    if (rawCustom != null) {
      try {
        final v = jsonDecode(rawCustom);
        if (v is List && v.length == 8 && v.every((x) => x is String && isHex6(x))) custom = v.cast<String>();
      } on FormatException {
        custom = null;
      }
    }
    List<String> imported = const [];
    final rawImported = kv.get(ThemeKeys.wallpapers);
    if (rawImported != null) {
      try {
        final v = jsonDecode(rawImported);
        if (v is List) imported = v.whereType<String>().take(kMaxImportedWallpapers).toList();
      } on FormatException {
        imported = const [];
      }
    }
    var s = ThemeSettings(
      themeId: kv.get(ThemeKeys.id) ?? kDefaultThemeId,
      custom: custom,
      wallpaperId: kv.get(ThemeKeys.wallpaper),
      imported: imported,
      veil: kv.getInt(ThemeKeys.veil, fallback: FamiliarTokens.defaultVeil).clamp(0, 100),
      eco: kv.getBool(ThemeKeys.eco),
      autoTheme: AutoThemeConfig.decode(kv.get(ThemeKeys.auto)),
      look: BriefingLook.byName(kv.get(ThemeKeys.look)),
    );
    if (!s.themeIds.contains(s.themeId)) s = s.copyWith(themeId: kDefaultThemeId);
    // Au démarrage, le thème automatique s'applique sans fondu.
    final slot = s.autoTheme.on ? slotAt(s.autoTheme.slots, ref.read(themeClockProvider)()) : null;
    if (slot != null) {
      _lastAutoKey = slot.from + slot.themeId;
      if (s.themeIds.contains(slot.themeId)) s = s.copyWith(themeId: slot.themeId);
    }
    _syncTimer(s.autoTheme.on);
    return s;
  }

  void _syncTimer(bool on) {
    if (on && _timer == null) {
      _timer = Timer.periodic(const Duration(seconds: 30), (_) => runAuto());
    } else if (!on) {
      _timer?.cancel();
      _timer = null;
    }
  }

  /// Vérifie la plage horaire et applique son thème si elle vient de
  /// commencer (ou toujours si [force]). Un choix manuel reste valable
  /// jusqu'à la plage suivante, comme dans le tableau de bord.
  void runAuto({bool force = false}) {
    final cfg = state.autoTheme;
    if (!cfg.on) return;
    final slot = slotAt(cfg.slots, ref.read(themeClockProvider)());
    if (slot == null) return;
    final key = slot.from + slot.themeId;
    if (!force && key == _lastAutoKey) return;
    _lastAutoKey = key;
    if (state.themeId != slot.themeId && state.themeIds.contains(slot.themeId)) {
      _applyTheme(slot.themeId, auto: true);
    }
  }

  void _applyTheme(String id, {bool auto = false}) {
    state = state.copyWith(themeId: id, lastChangeAuto: auto);
    unawaited(_kv.set(ThemeKeys.id, id));
  }

  /// Applique le thème [id] (ignoré s'il est inconnu, ou `perso` non défini).
  void setTheme(String id) {
    if (!state.themeIds.contains(id)) return;
    _applyTheme(id);
  }

  /// Style des thèmes Briefing. Si le thème courant n'est pas un thème
  /// Briefing, passe aussi à Briefing Champagne pour voir le résultat.
  void setLook(BriefingLook look) {
    state = state.copyWith(look: look, themeId: isBriefingId(state.themeId) ? null : kDefaultThemeId);
    unawaited(_kv.set(ThemeKeys.look, look.name));
    unawaited(_kv.set(ThemeKeys.id, state.themeId));
  }

  /// Thème suivant dans la liste (Perso compris s'il est défini).
  void nextTheme() {
    final list = state.themeIds;
    _applyTheme(list[(list.indexOf(state.themeId) + 1) % list.length]);
  }

  /// Définit le thème Perso (8 couleurs `#rrggbb`, ordre bg, bg2, ink, mute,
  /// acc, w1, w2, w3) et l'applique, comme `applyCustom()`.
  void setCustom(List<String> hexes) {
    if (hexes.length != 8 || !hexes.every(isHex6)) {
      throw ArgumentError.value(hexes, 'hexes', '8 couleurs #rrggbb attendues');
    }
    final v = List<String>.unmodifiable(hexes);
    state = state.copyWith(custom: v, themeId: kPersoThemeId);
    unawaited(_kv.set(ThemeKeys.custom, jsonEncode(v)));
    unawaited(_kv.set(ThemeKeys.id, kPersoThemeId));
  }

  /// Change une des 8 couleurs du thème Perso (créé à partir du thème
  /// courant s'il n'existe pas encore).
  void setCustomColor(int index, String hex) {
    final base = List<String>.of(state.custom ?? state.palette.hexes);
    base[index] = hex;
    setCustom(base);
  }

  /// « Surprise me » : palette aléatoire (algorithme exact du tableau de bord).
  void surprise() => setCustom(surpriseColors(ref.read(themeRandomProvider)));

  /// Code de partage `FD-…` du thème Perso (ou du thème courant si Perso
  /// n'existe pas encore).
  String exportCode() => exportThemeCode(state.custom ?? state.palette.hexes);

  /// Importe un code `FD-…`. Renvoie `false` si le code est invalide.
  bool importCode(String raw) {
    final v = importThemeCode(raw);
    if (v == null) return false;
    setCustom(v);
    return true;
  }

  /// Thème Perso tiré des couleurs dominantes d'une image.
  Future<void> themeFromImage(Uint8List bytes) async => setCustom(await paletteFromImageBytes(bytes));

  /// Thème Perso tiré du fond affiché. Renvoie `false` s'il n'y a pas de fond.
  Future<bool> themeFromCurrentWallpaper() async {
    final w = state.effectiveWallpaper;
    if (w == null) return false;
    final dir = w.isBuiltin ? null : await ref.read(wallpaperDirProvider.future);
    await themeFromImage(await readWallpaperBytes(w, dir));
    return true;
  }

  /// Choisit le fond [id] (intégré, importé ou [kNoWallpaper]).
  void setWallpaper(String id) {
    state = state.copyWith(wallpaperId: id);
    unawaited(_kv.set(ThemeKeys.wallpaper, id));
  }

  /// Copie une image dans `<documents>/wallpapers/` et l'affiche.
  /// Lève [StateError] au-delà de 8 fonds importés.
  Future<void> addWallpaper(Uint8List bytes, String extension) async {
    if (state.imported.length >= kMaxImportedWallpapers) {
      throw StateError('8 fonds importés maximum : supprimez-en un d’abord.');
    }
    final ext = extension.toLowerCase();
    if (!kWallpaperExtensions.contains(ext)) {
      throw const FormatException('Format non pris en charge (PNG, JPEG ou WebP).');
    }
    final dir = await ref.read(wallpaperDirProvider.future);
    final name = 'w${DateTime.now().millisecondsSinceEpoch}.$ext';
    await File(p.join(dir, name)).writeAsBytes(bytes, flush: true);
    final list = [...state.imported, name];
    state = state.copyWith(imported: list, wallpaperId: name);
    unawaited(_kv.set(ThemeKeys.wallpapers, jsonEncode(list)));
    unawaited(_kv.set(ThemeKeys.wallpaper, name));
  }

  /// Supprime un fond importé (les fonds intégrés ne sont pas supprimables).
  Future<void> deleteWallpaper(String id) async {
    if (!state.imported.contains(id)) return;
    try {
      final dir = await ref.read(wallpaperDirProvider.future);
      final f = File(p.join(dir, id));
      if (await f.exists()) await f.delete();
    } on FileSystemException {
      // Fichier déjà absent : on retire quand même l'entrée.
    }
    final list = [...state.imported]..remove(id);
    final wasCurrent = state.wallpaperId == id;
    state = state.copyWith(imported: list, wallpaperId: wasCurrent ? kNoWallpaper : null);
    unawaited(_kv.set(ThemeKeys.wallpapers, jsonEncode(list)));
    if (wasCurrent) unawaited(_kv.set(ThemeKeys.wallpaper, kNoWallpaper));
  }

  /// Voile 0–100 sur le fond d'écran.
  void setVeil(int veil) {
    final v = veil.clamp(0, 100);
    state = state.copyWith(veil: v);
    unawaited(_kv.setInt(ThemeKeys.veil, v));
  }

  /// Mode économie (pas de flou, pas d'animation).
  void setEco(bool on) {
    state = state.copyWith(eco: on);
    unawaited(_kv.setBool(ThemeKeys.eco, on));
  }

  /// Remplace la configuration du thème automatique.
  void setAutoTheme(AutoThemeConfig cfg) {
    final c = cfg.copyWith(
      fade: cfg.fade.clamp(0, AutoThemeConfig.maxFade).toDouble(),
      slots: cfg.slots.take(AutoThemeConfig.maxSlots).toList(),
    );
    final turnedOn = c.on && !state.autoTheme.on;
    state = state.copyWith(autoTheme: c);
    unawaited(_kv.set(ThemeKeys.auto, c.encode()));
    _syncTimer(c.on);
    if (turnedOn) runAuto(force: true);
  }
}

/// Fournisseur principal du module thème.
final themeControllerProvider = NotifierProvider<ThemeController, ThemeSettings>(ThemeController.new);

/// Palette effective (thème courant).
final familiarPaletteProvider = Provider<FamiliarPalette>(
  (ref) => ref.watch(themeControllerProvider.select((s) => s.palette)),
);

/// [ThemeData] à passer à `MaterialApp(theme: …)`.
final familiarThemeDataProvider = Provider<ThemeData>((ref) {
  final palette = ref.watch(familiarPaletteProvider);
  final eco = ref.watch(themeControllerProvider.select((s) => s.eco));
  return buildFamiliarTheme(palette, eco: eco);
});

/// Durée de la transition de thème à passer à
/// `MaterialApp(themeAnimationDuration: …)` : le fondu réglé pour le thème
/// automatique, sinon une transition courte.
final themeAnimationDurationProvider = Provider<Duration>((ref) {
  final s = ref.watch(themeControllerProvider);
  return s.lastChangeAuto ? s.autoTheme.fadeDuration : FamiliarTokens.themeChange;
});
