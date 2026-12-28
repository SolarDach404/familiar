# Décisions

Chaque choix fait sans demander, avec sa raison. Le plus récent en bas.

## Thème
- **Thème « Briefing » au lieu des thèmes du dashboard Familiar.** Demande de Solar
  (« Je veux dans ce thème la » + Briefing.apk). La section 4 de PROMPT_FINAL.md
  (9 thèmes Familiar, code `FD-`, fonds d'écran) est remplacée. Détail : THEME_BRIEFING.md.
- **Valeurs extraites de l'APK, pas devinées.** Lecture du code compilé avec androguard
  (jadx refusé dans le conteneur). Couleurs, intensités et recette des cartes reprises telles quelles.
- **5 styles de surface** : les 4 de Briefing (Nocturne, Plasma, Verre liquide, Neumorphisme)
  **+ Porcelaine**, un style clair ajouté pour « suivre le mode clair/sombre » et le mode
  automatique jour/nuit. Briefing n'a que des styles sombres.
- **7 accents de Briefing + Perso** (3 couleurs libres, « Surprends-moi », couleurs d'une photo).
- **Code de thème `BR-`** (base64url d'un JSON `{look, p, a, b}`) au lieu de `FD-`,
  puisque le thème n'est plus celui du dashboard.
- **Pas de fonds d'écran** : Briefing n'en a pas ; le fond est le dégradé « aurore » animé.
- **Police système** (Roboto sur Android), comme Briefing qui n'embarque aucune police.
- **Contraste** : test automatique pour chaque style × accent (texte AA 4,5:1, accent 3:1).
  Tout passe. En clair, l'accent est assombri automatiquement s'il manque de contraste.
  Correction faite : la « surface de carte » utilisée pour ce calcul était fausse en clair.
- **Mode économie** et « réduire les animations » coupent l'aurore animée.

## Données
- **Montants en centimes (entiers)** pour toutes les devises, y compris JPY (×100 aussi) :
  un seul format, pas d'arrondi flottant.
- **Taux de change en millionièmes** (1,08 → 1 080 000).
- **Base drift chiffrée** (SQLite3 Multiple Ciphers), clé aléatoire dans le Keystore
  (flutter_secure_storage).
- **Sous-catégories sur un niveau**, réordonnancement des catégories principales seulement.
- **Récurrences** : le jour du mois vient de la date de début (un « le 31 » repasse au 31
  après février). Les échéances dues sont créées au lancement : payées (mode auto) ou
  « prévues » à confirmer (mode rappel).
- **Courbe du solde** arrêtée à aujourd'hui (sinon un long plat trompeur jusqu'à la fin du mois).

## Import .mmbackup
- **Lecture seule**, dans une transaction : tout ou rien.
- Tables jamais lues : user, user_profile, sync_*, in_remote_settings, app_notifications_*,
  android_metadata.
- **Récurrences de l'ancienne appli non importées** sauf le rappel quotidien (devient le
  réglage « Rappel quotidien ») : leur format n'est pas documenté. Les autres sont comptées
  et signalées.
- Réimport : mise à jour par identifiant d'origine (legacyUid), pas de doublons.
- **La vraie sauvegarde n'était pas dans le conteneur** : import testé avec la fausse
  sauvegarde et comparé au lecteur Python de référence. À tester avec la vraie.

## Sauvegardes
- Format `.budgetbackup` : zip + JSON, chiffrement **AES-256-GCM**, clé **PBKDF2-HMAC-SHA256
  600 000 tours**. Argon2id non retenu : pas de paquet Dart pur assez sûr et rapide sur téléphone.
- **Sauvegardes auto** dans le dossier de l'appli (Android/data/…/files/sauvegardes),
  N dernières gardées. Copie de sécurité automatique avant chaque restauration.
- Restauration = **remplacement complet** (pas de mélange).

## Sécurité
- Code PIN : SHA-256 itéré 20 000 fois avec sel aléatoire. Empreinte via local_auth.
- FLAG_SECURE activé par défaut (aperçu masqué, captures bloquées), désactivable.
- `allowBackup=false` + règles d'extraction vides : rien ne part dans la sauvegarde Google.

## Android
- Deux variantes : **offline** (aucune permission INTERNET) et **online** (INTERNET pour
  api.frankfurter.dev et, si elle est reliée, le second cerveau ; compilée avec `--dart-define=ONLINE=true`).
  Les deux s'installent côte à côte (`fr.solar.budget` et `fr.solar.budget.cerveau`, voir version 1.3).
- Notifications : rappels programmés un par un (30 jours d'avance, reprogrammés à chaque
  lancement) plutôt qu'une répétition native, pour respecter l'heure choisie.
- Signature : clé locale créée par `tool/build_apks.sh`, hors Git.

## Outils
- **Démo web** (`flutter build web`) avec données inventées, uniquement pour les captures.
  Paramètres `?look=&accent=&route=`. Jamais de vraies données.
- Avertissements « material.dart est obsolète » (Flutter 3.47+, passage à `material_ui`)
  laissés tels quels : migration hors sujet, sans effet sur l'appli.
- **Pas de pull request** : PROMPT_FINAL dit « pas de PR sauf si je la demande ». Travail
  poussé sur la branche `claude/appli-budget-briefing`.

## Thèmes Familiar (ajoutés à la demande de Solar)
- Solar a choisi « Briefing + thèmes Familiar » : les 9 thèmes du dashboard Familiar Perso
  sont **en plus** de Briefing, dans une « famille » à part (bouton Briefing / Familiar).
  Le dashboard n'est **pas modifié** : ses couleurs et ses 2 fonds d'écran sont copiés
  dans l'appli (`lib/theme/tokens.dart`, `assets/wallpapers/`).
- Valeurs relues dans `familiar-perso/src/style.css` ; Contraste vient de PROMPT_FINAL
  (absent de style.css).
- Cartes en verre dépoli comme le dashboard : bg2 à 58 %, flou 18 + saturation 1,3
  (Calm : 24 et 1,8), liseré encre 12 %, coins 22, ombre douce. Fond animé : les 3 lueurs
  w1-w3 avec la même formule que app.js (boucle de 10 min 28 sans saut).
- **Calm** : le dashboard charge une photo depuis Internet (Unsplash) ; interdit ici.
  Calm utilise donc « Vagues noires » par défaut. Fonds au choix : aucun, Topographie,
  Vagues noires, avec un voile réglable. Import de ses propres images : pas fait (à demander).
- Code **`FD-`** identique au dashboard (btoa du JSON des 8 couleurs) : testé.
  « Surprends-moi » et « Couleurs d'une photo » reprennent les algorithmes de app.js.
- Thème automatique selon l'heure et « suivre le système » : seulement pour Briefing.
- Texte sur l'accent : noir pur quand l'encre sombre de Briefing passe sous 4,5:1
  (accent rouge de Calm).
- TTY : police monospace du téléphone (pas de police téléchargée). Sur la démo web,
  pas de police mono disponible hors ligne : rendu normal.

## Relecture du 2026-12-07 (bugs corrigés)
- Dates : jamais `add(Duration(days: n))` sur une date locale (jour de 23 h ou 25 h au
  changement d'heure). Utiliser `addDays` et `daysBetween` de `core/period.dart`.
- Prévision et courbe du solde : comptes archivés exclus, comme le total de l'accueil.
- Sous-catégorie : le parent doit être du même type (aussi à la modification).
- Récurrence : changer la date d'une récurrence change aussi son jour de référence.
- Montant saisi de plus de 13 chiffres : refusé (null) au lieu de planter.
- Code de verrouillage : interrupteur oui/non dans Plus > Sécurité. L'empreinte
  ne s'active qu'après une vraie lecture d'empreinte réussie (le code reste en secours).
- Widget d'écran d'accueil « Solde du compte » (Android natif, sans dépendance) :
  compte choisi dans Plus > Widget (réglage `widgetAccountId`, sinon favori, sinon
  premier). L'appli envoie le texte par le canal `budget/widget` à chaque changement.
  Le montant est visible même si l'appli est verrouillée (choix de Solar : voir le solde).
- Accueil : puces Jour / Semaine / Mois / Année / Période… (dates au choix) au-dessus
  de la période. Revenus et dépenses suivent ce choix. Le choix est retenu
  (préférences `home_period_kind`, `home_period_custom`).

## Version 1.3 : second cerveau et relecture (2026-12-28)
- Solar garde **cette** appli (« Budget »), pas « Mon budget » (`fr.familiar.perso.budget`, branche
  `claude/budget-second-cerveau`). Leurs fichiers `.budgetbackup` portent le même nom mais
  ne sont **pas** compatibles : chaque lecteur le dit clairement.
- **Installation à côté de l'ancienne** : la clé qui a signé la 1.0 n'a pas été retrouvée, et Android
  refuse une mise à jour signée autrement. La variante online s'appelle donc « Budget + »
  (`fr.solar.budget.cerveau`). L'ancienne appli n'est désinstallée qu'après vérification.
- **Second cerveau** (variante online seulement, `lib/features/sync/`) : rien ne part sans code de
  liaison. `site_export.dart` traduit nos tables dans le format lu par le site ; ni le code PIN
  ni la clé d'envoi ne partent. Les tickets du site deviennent des dépenses.
- Réglages propres au téléphone (`security.*`, code PIN, empreinte) : jamais dans une sauvegarde,
  gardés lors d'une restauration (`isDeviceSetting`).
- Les virements apparaissent dans l'accueil, les opérations et la vue d'un compte. Ils ne comptent
  toujours ni en dépense ni en revenu, et disparaissent si on filtre par type ou catégorie.
- Recherche faite en Dart (sans accents ni majuscules) : SQLite ne connaît que l'ASCII.
- Un seul compte favori. Un taux saisi remplace celui de sens inverse.
- Travail quotidien (échéances, sauvegarde automatique, rappels) dans `core/upkeep.dart` : au
  lancement et au retour dans l'appli, une fois par jour.
- Total des budgets : une sous-catégorie compte si sa catégorie parente n'a pas de budget.
- Dépendance directe `http` ajoutée (déjà présente indirectement).
