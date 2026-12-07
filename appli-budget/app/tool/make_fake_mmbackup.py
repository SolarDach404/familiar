#!/usr/bin/env python3
"""Fabrique un faux .mmbackup (données inventées) au format v35, pour les tests.

Couvre les cas limites observés dans le vrai format :
- catégorie par défaut (title vide), catégorie perso, budget (limitAmount) ;
- opération supprimée (isRemoved=1) ; lien de catégorie annulé (sync_link.isRemoved=1) ;
- opération sans catégorie ; virement même devise (toAmount NULL) ; virement multi-devise ;
- compte en USD ; rappel quotidien.
Usage : python3 -I make_fake_backup.py sortie.mmbackup
"""
import json
import sqlite3
import sys
import tempfile
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
T = "2025-01-01T10:00:00.000Z"


def build(out: Path) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        db = Path(tmp) / "MyFinance.db"
        c = sqlite3.connect(db)
        c.executescript((HERE / "schema_v35.sql").read_text())
        c.execute("PRAGMA user_version=35")
        acc = [("main", "Compte courant", "cards", 4288394894, "EUR", 0, 1),
               ("acc-livret", "Épargne", "bank", 4294325557, "EUR", 1, 2),
               ("acc-usd", "Voyage", "cash", 4281235663, "USD", 1, 3)]
        for uid, title, icon, color, cur, ign, pos in acc:
            c.execute("INSERT INTO account(uid,created,modified,title,icon,color,currencyCode,comment,"
                      "ignoreInBalance,isActive,isRemoved,position) VALUES(?,?,?,?,?,?,?,'',?,1,0,?)",
                      (uid, T, T, title, icon, color, cur, ign, pos))
        cats = [("cat-courses", "", "Expense", "products", 0, 1),
                ("cat-repas", "Repas", "Expense", "pot", 15000, 2),
                ("cat-salaire", "", "Income", "prepaid", 0, 1)]
        for uid, title, typ, icon, lim, pos in cats:
            c.execute("INSERT INTO category(uid,created,modified,title,type,icon,color,useCount,lastUse,"
                      "isRemoved,limitAmount,position) VALUES(?,?,?,?,?,?,4284985157,0,?,0,?,?)",
                      (uid, T, T, title, typ, icon, T, lim, pos))

        def tx(uid, typ, cents, cur, date, comment, account, category, removed=0):
            c.execute("INSERT INTO `transaction`(uid,created,modified,type,amountInDefaultCurrency,"
                      "amountInRealCurrency,realCurrencyCode,amountInAccountCurrency,accountCurrencyCode,"
                      "date,comment,v,isRemoved) VALUES(?,?,?,?,?,NULL,NULL,?,?,?,?,2,?)",
                      (uid, T, T, typ, cents, cents, cur, date, comment, removed))
            c.execute("INSERT INTO sync_link VALUES('Transaction',?,'Account',?,?,0)", (uid, account, T))
            if category:
                c.execute("INSERT INTO sync_link VALUES('Transaction',?,'Category',?,?,0)", (uid, category, T))

        tx("t1", "Income", 120000, "EUR", "2025-01-01", "Salaire janvier", "main", "cat-salaire")
        tx("t2", "Expense", 4550, "EUR", "2025-01-03", "Supermarché\n+ boulangerie", "main", "cat-courses")
        tx("t3", "Expense", 1290, "EUR", "2025-01-04", "Midi", "main", "cat-repas")
        tx("t4", "Expense", 999, "EUR", "2025-01-05", "Supprimée", "main", "cat-repas", removed=1)
        tx("t5", "Expense", 500, "EUR", "2025-01-06", "Sans catégorie", "main", None)
        tx("t6", "Expense", 2000, "USD", "2025-01-07", "Taxi NYC", "acc-usd", "cat-repas")
        # lien de catégorie annulé puis remplacé
        c.execute("INSERT INTO sync_link VALUES('Transaction','t6','Category','cat-courses',?,1)", (T,))

        def trf(uid, frm, fcur, to, tcur, famt, tamt, date):
            c.execute("INSERT INTO transfer VALUES(?,?,?,?,?,?,?,?,'',0)",
                      (uid, T, T, famt, fcur, tamt, tcur, date))
            c.execute("INSERT INTO sync_link VALUES('Transfer',?,'FromAccount',?,?,0)", (uid, frm, T))
            c.execute("INSERT INTO sync_link VALUES('Transfer',?,'ToAccount',?,?,0)", (uid, to, T))

        trf("tr1", "main", "EUR", "acc-livret", None, 30000, None, "2025-01-10")
        trf("tr2", "main", "EUR", "acc-usd", "USD", 10000, 10800, "2025-01-11")
        bal = {"main": 120000 - 4550 - 1290 - 500 - 30000 - 10000,
               "acc-livret": 30000, "acc-usd": 10800 - 2000}
        for uid, v in bal.items():
            c.execute("INSERT INTO account_balance VALUES(?,?)", (uid, v))
        c.execute("INSERT INTO reminding(uid,created,modified,title,text,period,transactionType,startDate,"
                  "time,standardUid,enabled,isRemoved,amount,remindingType,endDate,addAutomatically,"
                  "customPeriodData) VALUES('r1',?,?,'Loyer','Payer le loyer','Month','Expense',"
                  "'2025-01-05','9:0',NULL,1,0,65000,'regularPayment',NULL,1,NULL)", (T, T))  # period/remindingType INVENTÉS : non observés dans une vraie sauvegarde
        c.execute("INSERT INTO syncable_settings VALUES('defaultCurrencyCode',?,?,'EUR','string',0)", (T, T))
        c.execute("INSERT INTO rates VALUES('EUR','USD',?,1.08)", (T,))
        c.commit()
        c.close()
        zpath = Path(tmp) / "inner.zip"
        with zipfile.ZipFile(zpath, "w", zipfile.ZIP_DEFLATED) as z:
            z.write(db, "MyFinance.db")
            z.writestr("backup_meta", json.dumps({"version": 1, "hash": "fake"}))
        out.write_bytes(b"\x08" * 8 + zpath.read_bytes())


if __name__ == "__main__":
    build(Path(sys.argv[1] if len(sys.argv) > 1 else "fake.mmbackup"))
