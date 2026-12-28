# Rapport de confidentialité — Mon budget

Vérifié le 7 décembre 2026 sur les APK `app-offline-release.apk` et `app-online-release.apk` (commande : `tool/privacy_check.sh`).

## En bref

- **Aucun compte, aucune pub, aucun traceur, aucune statistique d'usage, aucun rapport de plantage envoyé.**
- **Version offline : l'appli ne peut pas aller sur Internet** (la permission n'existe pas dans l'APK ; Android bloque toute connexion).
- **Version online : deux usages, éteints par défaut.** D'abord `api.frankfurter.app` (taux de la Banque centrale européenne), **seulement si tu l'actives** dans *Devises*, et **seulement des codes de devises** sont envoyés (ex. `from=EUR&to=USD,CHF`). Jamais de montant, de nom de compte ou de catégorie.
- **Second usage (depuis la 1.1.0) : ton site « second cerveau »**, seulement si tu colles un code de liaison dans *Plus → Relier au second cerveau*. Tes comptes, opérations, notes, catégories, budgets et réglages partent alors en HTTPS vers ce site, et nulle part ailleurs. Le code PIN et la clé de liaison ne sont jamais dans l'envoi. Depuis la 1.2.0, l'appli reçoit aussi de ce site les tickets de caisse que tu y as photographiés, et les ajoute en dépenses ; elle ne reçoit rien d'autre. *Délier* arrête tout.

## Ce que l'appli a le droit de faire (permissions Android de l'APK offline)

| Permission | Pourquoi |
|---|---|
| `POST_NOTIFICATIONS` | Rappel quotidien, paiements à confirmer, alertes de budget (si tu les actives). |
| `RECEIVE_BOOT_COMPLETED` | Reprogrammer ces rappels après un redémarrage du téléphone. |
| `USE_BIOMETRIC`, `USE_FINGERPRINT` | Déverrouiller avec l'empreinte (si tu l'actives). |
| `VIBRATE` | Vibration des notifications. |
| `…DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` | Permission interne ajoutée par Android lui-même (sécurité, non utilisable par d'autres applis). |

Pas d'Internet, pas d'accès aux fichiers du téléphone (les fichiers sont choisis par toi dans le sélecteur Android, un par un), pas de contacts, pas de localisation, pas de caméra.

La version online a en plus `INTERNET`, et rien d'autre.

## Où sont tes données

| Donnée | Où | Protection |
|---|---|---|
| Comptes, opérations, catégories, réglages | Base SQLite dans l'espace privé de l'appli | **Chiffrée** (SQLite3 Multiple Ciphers). La clé (256 bits, aléatoire) est gardée par le Keystore Android. L'appli refuse de démarrer si le chiffrement n'est pas disponible : elle n'ouvre jamais une base en clair. |
| Code de verrouillage | Dans la base chiffrée | Jamais stocké en clair : empreinte PBKDF2-SHA256 (120 000 itérations, sel aléatoire). Attente croissante après 5 codes faux. Jamais mis dans les sauvegardes. |
| Sauvegardes automatiques | Espace privé de l'appli | **Chiffrées** (AES-256-GCM) avec un secret propre au téléphone, gardé par le Keystore. Effacées si tu désinstalles. |
| Sauvegardes que tu exportes | Où tu choisis | Chiffrées AES-256-GCM si tu mets un mot de passe (PBKDF2 600 000 itérations). Sinon, lisibles par quiconque a le fichier. |
| Fichier `.mmbackup` importé | Lu en mémoire, la base est copiée dans un dossier temporaire ouvert en lecture seule, **supprimé juste après** ; la copie que le sélecteur de fichiers laisse dans le cache est effacée aussi | Ton e-mail et tes jetons de synchronisation de l'ancienne appli ne sont **jamais lus** (tables `user`, `user_profile`, `sync_*`… ignorées). |

## Ce qui est bloqué

- **Sauvegarde Google / transfert vers un autre téléphone** : désactivés (`allowBackup=false` + règles d'extraction vides). Tes données ne partent pas dans le cloud Google.
- **Captures d'écran et aperçu dans les applis récentes** : bloqués par défaut (`FLAG_SECURE`). Tu peux l'enlever dans *Verrouillage*.
- **Polices et images** : toutes intégrées à l'appli (Inter, JetBrains Mono, 2 fonds d'écran). Rien n'est téléchargé.

## Bibliothèques utilisées

140 paquets au total (dont outils de développement), listés par `tool/privacy_check.sh`. Le script échoue si l'un d'eux appartient à la liste noire : Firebase, Google Mobile Ads / AdMob, Sentry, AppsFlyer, Facebook, Amplitude, Mixpanel, Crashlytics, Bugsnag, Datadog, OneSignal, Branch, Flurry, Adjust, Unity Ads, AppLovin, ironSource, PostHog, Instabug, New Relic, Smartlook, UXCam, Google Sign-In, Play Install Referrer, et tout paquet contenant « analytics ». **Résultat : aucun.**

Seul paquet réseau : `http` (taux BCE et envoi vers ton site ; inutilisable dans la version offline faute de permission).

## Limites honnêtes

- Le chiffrement protège la base si quelqu'un copie les fichiers de l'appli (téléphone rooté, sauvegarde ADB). Il ne protège pas un téléphone **déverrouillé** dans de mauvaises mains : active le code de l'appli.
- Une sauvegarde exportée **sans mot de passe** est lisible par n'importe qui.
- Les notifications affichent un court texte (ex. « Loyer est prévu aujourd'hui ») sur l'écran verrouillé, selon les réglages Android de ton téléphone.
- Les APK ne passent pas par le Play Store : vérifie que tu installes bien les fichiers que je t'ai envoyés (empreinte du certificat de signature : `b1e9b4f2…daf018`, SHA-256 complet dans le résumé).
