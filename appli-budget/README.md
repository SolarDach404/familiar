# Kit « appli budget privée »

| Fichier | Rôle |
|---|---|
| `PROMPT_FINAL.md` | **À donner à Claude Code : il construit tout seul** (catégories, thèmes du dashboard, APK) |
| `PROMPT_COMPLET.md` | **Prompt autonome à copier-coller** (contient tout, format inclus) |
| `PROMPT.md` | Version courte qui renvoie aux fichiers du dossier |
| `SPEC_IMPORT_MMBACKUP.md` | Format de la sauvegarde `.mmbackup` de l'ancienne appli |
| `reference/mmbackup_reader.py` | Lecteur de référence (Python, sans dépendance) avec contrôle des soldes |
| `reference/make_fake_backup.py` | Génère une fausse sauvegarde pour les tests |
| `reference/fixtures/fake_v35.mmbackup` | Fausse sauvegarde (données inventées) |
| `reference/tests/` | Tests du lecteur : `python3 -I -m unittest discover -s reference/tests` |

Vérifier une vraie sauvegarde (rien n'est modifié ni envoyé) :

    python3 -I reference/mmbackup_reader.py MoneyManager_XXXX.mmbackup

⚠️ Ne mets jamais une vraie sauvegarde dans ce dépôt : elle contient ton e-mail et un jeton de synchronisation.
