# Thème inspiré de Briefing

> **Note** : document repris de la branche `claude/appli-budget-briefing` pour ses **valeurs** (accents, styles, recette des cartes). Dans cette appli, le code n'a pas la même organisation : tout est dans `lib/theme/briefing.dart`, `lib/theme/widgets/glass_card.dart` et `lib/theme/familiar_theme.dart` (voir DECISIONS 26). Les noms de fichiers cités plus bas sont ceux de l'autre branche.

Source : l'APK de l'appli Android « Briefing » de Solar (paquet `com.kiki.briefing`,
Jetpack Compose). Valeurs lues dans le code compilé (androguard), pas devinées.
Tout le thème de l'appli budget tient dans `lib/theme/` :
`tokens.dart` (valeurs), `briefing_theme.dart` (ThemeData + extension),
`widgets.dart` (cartes, fond aurore, texte lumineux), `theme_settings.dart` (réglages, code BR-).

## Accents (principal, lueur 1, lueur 2)
| Accent | Principal | Lueur 1 | Lueur 2 |
|---|---|---|---|
| Champagne (défaut) | #E9C98B | #9D7CFF | #5CE1E6 |
| Néon | #FF5FD2 | #7C5CFF | #00E5FF |
| Émeraude | #5EF0B0 | #2FA8FF | #B4F06E |
| Braise | #FFA05A | #FF4F6D | #FFD36B |
| Océan | #7FB8FF | #5B6CFF | #4FE3D0 |
| Améthyste | #D3A6FF | #8B5CF6 | #F0ABFC |
| Argent | #DDE3EE | #7D8AA8 | #B8C6DE |

## Styles de surface (« Look »)
| Style | Aurore | Verre | Halo | Fond | Particularité |
|---|---|---|---|---|---|
| Nocturne (défaut) | 1,0 | 1,0 | 1,0 | #07080D | |
| Plasma | 1,8 | 0,8 | 1,6 | #05050A | |
| Verre liquide | 1,2 | 1,7 | 0,6 | #080A10 | cartes en verre |
| Neumorphisme | 0,25 | 1,0 | 0,35 | #13151D | ombres douces, pas de liseré |
| Porcelaine (ajout) | 0,55 | 0,9 | 0 | #F1F2F6 | style clair |

Encre #EEF0F7, texte secondaire #8E95AB, rouge #FF7A93, vert #7CE0B0.

## Recette d'une carte (comme Briefing)
- Ombres : noir 55 % flou 26 + accent × 0,1 × verre, flou 36.
- Remplissage en dégradé : blanc 8,5 % × verre → blanc 2,5 % → accent 5 % × verre.
- Liseré 1 dp en dégradé : blanc 30 % → blanc 4 % → accent 35 % × verre.
- Neumorphisme : ombres blanc 6 % (−6, −6, flou 10) et noir 70 % (5, 6, flou 12),
  fond +7 % → +1 % de blanc, liseré blanc 10 % → transparent.
- Titres lumineux : ombre de texte couleur accent, opacité 0,75 × halo.
- Rayons : cartes 24, grande carte 30.

## Ajouts par rapport à Briefing
- Style clair Porcelaine, suivi du mode du téléphone, bascule auto jour/nuit.
- Perso : 3 couleurs libres, « Surprends-moi », couleurs tirées d'une photo.
- Code de partage `BR-…` (copier / coller), « Thème suivant ».
- Couleurs de catégories ajustées pour rester lisibles (3:1) sur chaque fond.
