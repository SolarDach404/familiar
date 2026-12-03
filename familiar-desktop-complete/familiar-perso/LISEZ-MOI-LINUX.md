# Familiar Perso sous Linux

> **État : écrit, jamais compilé ni lancé sous Linux.** Le code Linux a été vérifié par relecture et par des tests isolés
> (lecture des `.desktop`, icônes, volume, lecteur de musique simulé), mais pas dans l'application complète.
> La version Windows reste inchangée côté logique.

**Fedora / RHEL** : `./INSTALLER.sh` crée et installe un vrai paquet `.rpm` ; cherchez « Familiar » dans Activités, clic droit › Ajouter aux favoris. `./METTRE-A-JOUR.sh` réinstalle ensuite le paquet tout seul. Sans paquet : `./INSTALLER.sh --no-rpm`.

## Ce qu'il faut
- Distribution récente : **Ubuntu 22.04+, Debian 12+, Fedora 38+, Arch / Manjaro** (WebKitGTK 4.1 est obligatoire). openSUSE : essai possible, noms de paquets à vérifier.
- Environnement graphique **X11 recommandé** (voir « Mode Bureau » plus bas). GNOME, KDE, Xfce, Cinnamon fonctionnent pour l'essentiel.
- Accès internet pour la première installation (paquets, Rust, dépendances npm).

## Installer et lancer
Dans un terminal, dans le dossier du projet :

```
chmod +x *.sh
./INSTALLER.sh      # paquets, Node.js, Rust, dépendances, icônes, compilation (10 à 30 min la première fois)
./LANCER.sh         # démarre Familiar Perso ; recompile tout seul si le code a changé
```

- `./LANCER.sh dev` : mode développement.
- `./LANCER.sh --safe-gpu` : si la fenêtre reste **blanche ou noire** (fréquent avec une carte NVIDIA).
- `./METTRE-A-JOUR.sh [mise-a-jour.zip]` : applique un zip de mise à jour (avec sauvegarde dans `sauvegardes/`).
- `INSTALLER.sh` ajoute « Familiar Perso » au menu des applications. Il demande `sudo` seulement pour les paquets système.
- En cas d'échec, le script indique l'étape fautive : copiez le message rouge qui la précède.
- L'application compilée est `src-tauri/target/release/familiar-perso` (pas d'installeur : on garde le dossier).

## Programmes utilisés (déjà présents sur la plupart des bureaux)
| Fonction | Programme | Paquet |
|---|---|---|
| Musique (titre, pochette, commandes) | `playerctl` (MPRIS) | `playerctl` |
| Ondes réelles du son | `parec` | `pulseaudio-utils` (Arch : `libpulse`) |
| Volume / sourdine | `wpctl` ou `pactl` | PipeWire / PulseAudio |
| Wi-Fi | `nmcli` | NetworkManager |
| Bluetooth | `bluetoothctl` (+ `rfkill`) | `bluez` |
| Lancer une appli, un lien | `gio`, `xdg-open` | `libglib2.0-bin`, `xdg-utils` |

Un programme absent désactive seulement sa fonction (tuile « Indisponible », ondes simulées…).

## Ce qui change par rapport à Windows
- **Applications** : lues dans les fichiers `.desktop` (`/usr/share/applications`, `~/.local/share/applications`, Flatpak, Snap), lancées par `gio launch`. Nom localisé si disponible.
- **Icônes** : cherchées dans les thèmes d'icônes installés (PNG, sinon SVG), mises en cache comme sous Windows.
- **Musique** : Spotify, navigateurs, VLC… via MPRIS. **Pochette** : fichier local, ou image `https` téléchargée (Spotify en fournit une) ; c'est la seule requête réseau ajoutée, limitée à `https` et 4 Mo.
- **Ondes** : `parec` lit ce que vous entendez (moniteur de la sortie par défaut) ; le changement de casque ou d'enceinte est suivi automatiquement. Le micro n'est jamais utilisé.
- **Réglages** (Réseau, Son, Affichage, Bluetooth) : ouvre l'outil de votre bureau (GNOME, KDE, Cinnamon, sinon `nm-connection-editor`, `pavucontrol`, `arandr`, `blueman`).

## Mode Bureau (derrière les autres fenêtres)
- **X11** : devrait fonctionner (« toujours derrière », sans bouton dans la barre des tâches).
- **Wayland** : un programme ne peut pas se placer derrière les autres. Le mode Bureau est alors sans effet : utilisez **Plein écran (devant)**, ou ouvrez une session « GNOME sur Xorg » / « Plasma (X11) » à l'écran de connexion.
- Choix de l'écran : fonctionne sous X11 ; sous Wayland, le positionnement est limité par le compositeur.

## Dépannage
| Problème | Solution |
|---|---|
| Fenêtre blanche ou noire | `./LANCER.sh --safe-gpu` |
| `libwebkit2gtk-4.1` introuvable | Distribution trop ancienne (Ubuntu 20.04, Debian 10…) : mettre à jour la distribution. |
| `Node.js 18 ou plus récent` | Installer Node avec nvm : https://github.com/nvm-sh/nvm puis `nvm install --lts`. |
| Pas de musique | Installer `playerctl`, puis lancer la lecture. Certains navigateurs n'exposent MPRIS qu'une fois un média lancé. |
| Ondes simulées | Installer `parec` (`pulseaudio-utils`) ; PipeWire doit fournir `pipewire-pulse`. |
| Wi-Fi / Bluetooth « Indisponible » | NetworkManager / BlueZ absents ou service arrêté. |
| `Alt`+`Espace` ne fait rien | Certains bureaux (GNOME) réservent ce raccourci : utiliser le bouton ◐. |
| Lecture à voix haute muette | WebKitGTK n'a des voix que si `speech-dispatcher` est installé. |
| Réinitialiser | Fermer l'application et supprimer `~/.local/share/local.familiar.perso`. |

## À tester en premier (et à me signaler)
1. `./INSTALLER.sh` va-t-il jusqu'au bout ? Sinon : l'étape et le message d'erreur.
2. L'application s'ouvre-t-elle ? Le menu Démarrer liste-t-il vos applications, avec leurs icônes ?
3. Un clic lance-t-il bien une application ?
4. Musique : titre, pochette, boutons précédent / lecture / suivant. Ondes réelles ?
5. Centre de contrôle : volume, Wi-Fi, Bluetooth, liens vers les réglages.
6. Mode Bureau (X11) et choix de l'écran.
