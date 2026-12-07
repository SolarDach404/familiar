#!/usr/bin/env python3
"""Lecteur de référence des sauvegardes .mmbackup (ancienne appli « Gestion budget - dépenses »).

But : servir de SPÉCIFICATION EXÉCUTABLE pour l'importeur Dart/Flutter.
- Ouvre le fichier en lecture seule (aucune écriture sur la sauvegarde d'origine).
- Ignore volontairement les tables privées (sync_*, user, user_profile, in_remote_settings).
- Recalcule le solde de chaque compte et le compare à `account_balance`.

Usage :
    python3 -I mmbackup_reader.py FICHIER.mmbackup            # résumé + contrôle des soldes
    python3 -I mmbackup_reader.py FICHIER.mmbackup --json out.json   # export normalisé (données perso !)
Code de sortie 0 = soldes OK, 2 = écart de solde, 1 = fichier invalide.
"""
from __future__ import annotations

import io
import json
import sqlite3
import sys
import tempfile
import zipfile
from pathlib import Path

ZIP_MAGIC = b"PK\x03\x04"
DB_NAME = "MyFinance.db"
META_NAME = "backup_meta"
KNOWN_DB_VERSION = 35  # PRAGMA user_version observé
PRIVATE_TABLES = {"sync_action", "sync_data", "sync_file", "sync_persistent",  # jamais importées
                  "user", "user_profile", "in_remote_settings"}

# Noms par défaut proposés quand `category.title` est vide (catégorie d'origine de l'appli).
# Provisoire : l'utilisateur doit pouvoir les corriger dans l'aperçu d'import.
DEFAULT_CATEGORY_NAMES = {
    ("Expense", "heart"): "Santé",
    ("Expense", "purse"): "Achats",
    ("Expense", "home"): "Logement",
    ("Expense", "cafe"): "Café & restaurant",
    ("Expense", "education"): "Éducation",
    ("Expense", "present"): "Cadeaux",
    ("Expense", "products"): "Courses",
    ("Expense", "family"): "Famille",
    ("Expense", "sport"): "Sport",
    ("Expense", "transport"): "Transport",
    ("Expense", "other"): "Autre",
    ("Income", "prepaid"): "Salaire",
    ("Income", "present"): "Cadeaux reçus",
    ("Income", "bank"): "Intérêts",
    ("Income", "other"): "Autre",
}


class BackupError(Exception):
    pass


def extract_db(backup_path: Path, workdir: Path) -> tuple[Path, dict]:
    """Saute l'en-tête avant 'PK\\x03\\x04', ouvre le ZIP, extrait MyFinance.db."""
    raw = backup_path.read_bytes()
    start = raw.find(ZIP_MAGIC)
    if start < 0:
        raise BackupError("Signature ZIP introuvable : ce n'est pas un .mmbackup connu.")
    # Observé : 8 octets 0x08 avant le ZIP. On tolère une autre longueur d'en-tête.
    try:
        zf = zipfile.ZipFile(io.BytesIO(raw[start:]))
    except zipfile.BadZipFile as e:
        raise BackupError(f"Archive ZIP illisible : {e}") from e
    names = set(zf.namelist())
    if DB_NAME not in names:
        raise BackupError(f"{DB_NAME} absent de l'archive (contenu : {sorted(names)}).")
    meta = {}
    if META_NAME in names:
        try:
            meta = json.loads(zf.read(META_NAME))
        except ValueError:
            meta = {}
    db_path = workdir / DB_NAME
    db_path.write_bytes(zf.read(DB_NAME))
    return db_path, meta


def _rows(con, sql, *args):
    con.row_factory = sqlite3.Row
    return [dict(r) for r in con.execute(sql, args)]


def read_backup(backup_path: Path) -> dict:
    with tempfile.TemporaryDirectory() as tmp:
        db_path, meta = extract_db(backup_path, Path(tmp))
        con = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
        try:
            return _read_db(con, meta)
        finally:
            con.close()


def _read_db(con, meta) -> dict:
    user_version = con.execute("PRAGMA user_version").fetchone()[0]
    warnings = []
    if user_version != KNOWN_DB_VERSION:
        warnings.append(f"Version de base {user_version} ≠ {KNOWN_DB_VERSION} : vérifier le mapping.")

    # Liens actifs (isRemoved=0) : Transaction->Account/Category, Transfer->FromAccount/ToAccount
    links: dict[tuple[str, str], str] = {}
    for l in _rows(con, "SELECT entityType, entityUid, otherType, otherUid, modified FROM sync_link "
                        "WHERE COALESCE(isRemoved,0)=0 ORDER BY modified"):
        links[(l["entityUid"], l["otherType"])] = l["otherUid"]  # le plus récent gagne

    settings = {r["uid"]: r["value"] for r in _rows(
        con, "SELECT uid, value FROM syncable_settings WHERE COALESCE(isRemoved,0)=0")}
    default_currency = settings.get("defaultCurrencyCode", "EUR")

    accounts = _rows(con, "SELECT uid, title, icon, color, currencyCode, comment, ignoreInBalance, "
                          "isActive, isArchived, isFavorite, position, created, modified "
                          "FROM account WHERE COALESCE(isRemoved,0)=0 ORDER BY position")
    stored_balance = {r["uid"]: r["value"] for r in _rows(con, "SELECT uid, value FROM account_balance")}

    categories = _rows(con, "SELECT uid, title, type, icon, color, limitAmount, position, isArchived, "
                            "useCount, created, modified FROM category WHERE COALESCE(isRemoved,0)=0 "
                            "ORDER BY type, position")
    for c in categories:
        c["isDefault"] = not (c["title"] or "").strip()
        c["displayTitle"] = c["title"] if not c["isDefault"] else \
            DEFAULT_CATEGORY_NAMES.get((c["type"], c["icon"]), c["icon"])

    transactions = _rows(con, "SELECT uid, type, amountInAccountCurrency, accountCurrencyCode, "
                              "amountInRealCurrency, realCurrencyCode, amountInDefaultCurrency, date, "
                              "comment, created, modified FROM `transaction` "
                              "WHERE COALESCE(isRemoved,0)=0 ORDER BY date, created")
    for t in transactions:
        t["accountUid"] = links.get((t["uid"], "Account"))
        t["categoryUid"] = links.get((t["uid"], "Category"))  # peut être None = « Sans catégorie »
        if t["type"] not in ("Expense", "Income"):
            warnings.append(f"Type d'opération inconnu {t['type']!r} ({t['uid']}).")
        if t["accountUid"] is None:
            warnings.append(f"Opération sans compte : {t['uid']}.")

    transfers = _rows(con, "SELECT uid, fromAmount, fromCurrencyCode, toAmount, toCurrencyCode, date, "
                           "comment, created, modified FROM transfer WHERE COALESCE(isRemoved,0)=0 "
                           "ORDER BY date, created")
    for tr in transfers:
        tr["fromAccountUid"] = links.get((tr["uid"], "FromAccount"))
        tr["toAccountUid"] = links.get((tr["uid"], "ToAccount"))
        if tr["toAmount"] is None:  # même devise : le montant reçu = montant envoyé
            tr["toAmount"] = tr["fromAmount"]
            tr["toCurrencyCode"] = tr["toCurrencyCode"] or tr["fromCurrencyCode"]

    reminders = _rows(con, "SELECT uid, title, text, period, customPeriodData, transactionType, startDate, "
                           "endDate, time, amount, enabled, addAutomatically, remindingType, standardUid "
                           "FROM reminding WHERE COALESCE(isRemoved,0)=0")
    rates = _rows(con, "SELECT fromCurrencyCode, toCurrencyCode, value, modified FROM rates")

    # Contrôle des soldes (centimes, devise du compte)
    computed = {a["uid"]: 0 for a in accounts}
    for t in transactions:
        if t["accountUid"] in computed:
            sign = 1 if t["type"] == "Income" else -1
            computed[t["accountUid"]] += sign * (t["amountInAccountCurrency"] or 0)
    for tr in transfers:
        if tr["fromAccountUid"] in computed:
            computed[tr["fromAccountUid"]] -= tr["fromAmount"] or 0
        if tr["toAccountUid"] in computed:
            computed[tr["toAccountUid"]] += tr["toAmount"] or 0
    balance_check = []
    for a in accounts:
        stored = stored_balance.get(a["uid"])
        balance_check.append({"accountUid": a["uid"], "title": a["title"], "computed": computed[a["uid"]],
                              "stored": stored, "ok": stored is None or stored == computed[a["uid"]]})

    return {
        "source": {"dbUserVersion": user_version, "meta": meta},
        "defaultCurrency": default_currency,
        "accounts": accounts,
        "categories": categories,
        "transactions": transactions,
        "transfers": transfers,
        "reminders": reminders,
        "rates": rates,
        "balanceCheck": balance_check,
        "warnings": warnings,
    }


def _euros(cents):
    return f"{cents / 100:,.2f}".replace(",", " ").replace(".", ",")


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 1
    try:
        data = read_backup(Path(argv[1]))
    except BackupError as e:
        print(f"ERREUR : {e}", file=sys.stderr)
        return 1
    print(f"Base v{data['source']['dbUserVersion']} · devise {data['defaultCurrency']}")
    print(f"{len(data['accounts'])} comptes · {len(data['categories'])} catégories · "
          f"{len(data['transactions'])} opérations · {len(data['transfers'])} virements · "
          f"{len(data['reminders'])} rappels")
    no_cat = sum(1 for t in data["transactions"] if t["categoryUid"] is None)
    if no_cat:
        print(f"{no_cat} opérations sans catégorie (→ « Sans catégorie »)")
    for b in data["balanceCheck"]:
        mark = "OK " if b["ok"] else "ÉCART"
        print(f"  [{mark}] {b['title']}: calculé {_euros(b['computed'])} / stocké "
              f"{_euros(b['stored']) if b['stored'] is not None else '—'}")
    for w in data["warnings"]:
        print("  ! " + w)
    if "--json" in argv:
        out = Path(argv[argv.index("--json") + 1])
        out.write_text(json.dumps(data, ensure_ascii=False, indent=2))
        print(f"JSON écrit : {out} (contient tes données personnelles, ne pas partager)")
    return 0 if all(b["ok"] for b in data["balanceCheck"]) else 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
