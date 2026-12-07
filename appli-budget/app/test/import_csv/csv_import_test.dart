import 'package:budget/data/database.dart';
import 'package:budget/features/import_csv/csv_import.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';

import '../data/test_db.dart';

void main() {
  group('parseCsvText', () {
    test('point-virgule (montants à virgule décimale)', () {
      final s = parseCsvText('Date;Montant;Libellé\n01/02/2025;-12,50;Pain\n02/02/2025;1 200,00;Salaire\n');
      expect(s.separator, ';');
      expect(s.rows, [
        ['Date', 'Montant', 'Libellé'],
        ['01/02/2025', '-12,50', 'Pain'],
        ['02/02/2025', '1 200,00', 'Salaire'],
      ]);
    });

    test('virgule avec champs entre guillemets et retour à la ligne', () {
      final s = parseCsvText('date,amount,note\r\n2025-01-01,"1,234.50","a, b"\r\n2025-01-02,-3.20,"ligne1\nligne2"\r\n');
      expect(s.separator, ',');
      expect(s.rows[1], ['2025-01-01', '1,234.50', 'a, b']);
      expect(s.rows[2][2], 'ligne1\nligne2');
    });

    test('tabulation, BOM, lignes vides', () {
      final s = parseCsvText('﻿Date\tMontant\tNote\n\n2025-01-01\t3,5\tx;y\n2025-01-02\t4\tz\n');
      expect(s.separator, '\t');
      expect(s.rows, hasLength(3));
      expect(s.rows[1], ['2025-01-01', '3,5', 'x;y']);
    });

    test('ligne sep= et séparateur forcé', () {
      expect(parseCsvText('sep=,\na,b\n1,2\n').rows, [['a', 'b'], ['1', '2']]);
      expect(parseCsvText('a;b,c\n1;2,3\n', separator: ',').rows, [['a;b', 'c'], ['1;2', '3']]);
    });
  });

  group('guessMapping', () {
    test('en-têtes français', () {
      expect(guessMapping(['Date', 'Type', 'Montant', 'Devise', 'Compte', 'Catégorie', 'Note']), {
        0: CsvField.date, 1: CsvField.type, 2: CsvField.amount, 3: CsvField.ignore,
        4: CsvField.account, 5: CsvField.category, 6: CsvField.note,
      });
    });

    test('en-têtes bancaires et anglais', () {
      expect(guessMapping(['Date opération', 'Date de valeur', 'Libellé', 'Montant (EUR)']), {
        0: CsvField.date, 1: CsvField.ignore, 2: CsvField.note, 3: CsvField.amount,
      });
      expect(guessMapping(['Transaction Date', 'Description', 'Category', 'Amount', 'Account', 'Foo']), {
        0: CsvField.date, 1: CsvField.note, 2: CsvField.category, 3: CsvField.amount,
        4: CsvField.account, 5: CsvField.ignore,
      });
    });
  });

  group('detectDateFormat', () {
    test('ISO', () {
      final g = detectDateFormat(['2025-01-02', '2025-12-31', '2025-3-4 10:30']);
      expect(g.format, CsvDateFormat.ymd);
      expect(g.allParsed, true);
    });
    test('dd/MM préféré si ambigu', () {
      expect(detectDateFormat(['01/02/2025', '03/04/2025']).format, CsvDateFormat.dmySlash);
    });
    test('MM/dd quand un jour > 12 est en 2e position', () {
      expect(detectDateFormat(['01/02/2025', '12/31/2025']).format, CsvDateFormat.mdySlash);
    });
    test('dd/MM quand un jour > 12 est en 1re position', () {
      expect(detectDateFormat(['31/12/2025', '01/02/2025']).format, CsvDateFormat.dmySlash);
    });
    test('points et tirets', () {
      expect(detectDateFormat(['31.12.2025', '1.2.2025']).format, CsvDateFormat.dmyDot);
      expect(detectDateFormat(['31-12-2025', '01-02-2025']).format, CsvDateFormat.dmyDash);
    });
    test('aucun format complet : le meilleur, avec le compte', () {
      final g = detectDateFormat(['2025-01-01', 'n’importe quoi', '']);
      expect(g.format, CsvDateFormat.ymd);
      expect(g.matched, 1);
      expect(g.total, 2);
      expect(g.allParsed, false);
    });
    test('parse : dates invalides refusées, année sur 2 chiffres', () {
      expect(CsvDateFormat.dmySlash.parse('31/02/2025'), isNull);
      expect(CsvDateFormat.dmySlash.parse('29/02/2024'), '2024-02-29');
      expect(CsvDateFormat.dmySlash.parse('5/1/25'), '2025-01-05');
      expect(CsvDateFormat.mdySlash.parse('12/31/2025'), '2025-12-31');
      expect(CsvDateFormat.ymd.parse('2025-13-01'), isNull);
    });
  });

  group('montants', () {
    test('detectDecimal', () {
      expect(detectDecimal(['1 234,56', '-12,5']), DecimalSep.comma);
      expect(detectDecimal(['1,234.56', '-12.50']), DecimalSep.dot);
      expect(detectDecimal(['1.234,56', '3']), DecimalSep.comma);
      expect(detectDecimal(['1,234,567', '12']), DecimalSep.dot);
      expect(detectDecimal(['1,234', '2,500']), DecimalSep.comma); // ambigu → virgule
      expect(detectDecimal(['1.234', '0.5']), DecimalSep.dot);
      expect(detectDecimal(['12 €', '€ 4,20']), DecimalSep.comma);
    });

    test('parseAmountCents', () {
      expect(parseAmountCents('1 234,56', DecimalSep.comma), 123456);
      expect(parseAmountCents('1 234,56 €', DecimalSep.comma), 123456);
      expect(parseAmountCents('1.234,56', DecimalSep.comma), 123456);
      expect(parseAmountCents('-1,234.56', DecimalSep.dot), -123456);
      expect(parseAmountCents('−12,5', DecimalSep.comma), -1250);
      expect(parseAmountCents('+3', DecimalSep.comma), 300);
      expect(parseAmountCents('(4.20)', DecimalSep.dot), -420);
      expect(parseAmountCents('4,20-', DecimalSep.comma), -420);
      expect(parseAmountCents(',5', DecimalSep.comma), 50);
      expect(parseAmountCents('12,500', DecimalSep.comma), 1250);
      expect(() => parseAmountCents('12,345', DecimalSep.comma), throwsFormatException);
      expect(() => parseAmountCents('abc', DecimalSep.comma), throwsFormatException);
      expect(() => parseAmountCents('1,2,3', DecimalSep.comma), throwsFormatException);
    });

    test('parseTxType', () {
      expect(parseTxType('Dépense'), TxType.expense);
      expect(parseTxType('DEBIT'), TxType.expense);
      expect(parseTxType('Revenu'), TxType.income);
      expect(parseTxType('Crédit'), TxType.income);
      expect(parseTxType('autre'), isNull);
    });
  });

  group('buildPreview', () {
    const text = 'Date;Montant;Type;Catégorie;Compte;Note\n'
        '03/01/2025;-12,90;;Alimentation › Restaurant;;Dîner\n'
        '01/01/2025;2 500,00;;Salaire;Banque B;\n'
        '31/02/2025;10,00;;;;date invalide\n'
        '04/01/2025;abc;;;;montant invalide\n'
        '05/01/2025;7,00;Dépense;;;type explicite\n'
        '06/01/2025;7,00;bizarre;;;type inconnu\n'
        '07/01/2025;0;;;;nul\n'
        '08/01/2025\n';

    test('conversion et erreurs par ligne', () {
      final sheet = parseCsvText(text);
      final p = buildPreview(sheet, guessMapping(sheet.header), CsvDateFormat.dmySlash, DecimalSep.comma,
          defaultAccount: 'Courant');
      expect(p.rows, hasLength(8));
      final r0 = p.rows[0];
      expect([r0.line, r0.day, r0.cents, r0.type, r0.category, r0.account, r0.note],
          [2, '2025-01-03', 1290, TxType.expense, 'Alimentation › Restaurant', 'Courant', 'Dîner']);
      final r1 = p.rows[1];
      expect([r1.day, r1.cents, r1.type, r1.category, r1.account], ['2025-01-01', 250000, TxType.income, 'Salaire', 'Banque B']);
      expect(p.rows[2].errors.single, contains('Date illisible'));
      expect(p.rows[3].errors.single, contains('Montant illisible'));
      expect(p.rows[4].ok, true);
      expect(p.rows[4].type, TxType.expense);
      expect(p.rows[4].cents, 700);
      expect(p.rows[5].errors.single, contains('Type inconnu'));
      expect(p.rows[6].errors.single, 'Montant nul');
      expect(p.rows[7].errors.single, 'Montant manquant');
      expect(p.valid, hasLength(3));
      expect(p.invalid, hasLength(5));
    });

    test('format et séparateur décimal choisis par l’utilisateur', () {
      final sheet = parseCsvText('Date;Montant\n01/02/2025;1.234\n');
      final a = buildPreview(sheet, guessMapping(sheet.header), CsvDateFormat.mdySlash, DecimalSep.comma);
      expect([a.rows.single.day, a.rows.single.cents], ['2025-01-02', 123400]);
      final b = buildPreview(sheet, guessMapping(sheet.header), CsvDateFormat.dmySlash, DecimalSep.dot);
      expect(b.rows.single.errors.single, contains('2 décimales'));
    });

    test('colonnes obligatoires manquantes', () {
      final sheet = parseCsvText('Foo;Bar\n1;2\n');
      final p = buildPreview(sheet, guessMapping(sheet.header), CsvDateFormat.ymd, DecimalSep.comma);
      expect(p.rows.single.errors, ['Aucune colonne « Date » choisie', 'Aucune colonne « Montant » choisie']);
    });
  });

  group('importCsvRows', () {
    late AppDatabase db;
    late int courant;
    late int food;
    setUp(() async {
      db = memoryDb();
      courant = await db.into(db.accounts).insert(AccountsCompanion.insert(name: 'Courant'));
      food = await db.into(db.categories).insert(CategoriesCompanion.insert(name: 'Alimentation', type: TxType.expense));
      await db.into(db.categories).insert(CategoriesCompanion.insert(name: 'Salaire', type: TxType.income));
    });
    tearDown(() => db.close());

    test('crée catégories et comptes manquants, insère les opérations payées', () async {
      const text = 'Date;Montant;Catégorie;Compte;Note\n'
          '2025-01-03;-12,90;Alimentation › Restaurant;;Dîner\n'
          '2025-01-04;-5,00;alimentation;courant;Pain\n'
          '2025-01-01;2500;Salaire;Banque B;\n'
          '2025-01-05;-3;Loisirs;Banque B;\n'
          '2025-01-06;+40;Alimentation;;remboursement\n'
          '2025-01-07;-1;;;sans catégorie\n'
          'pas une date;-1;;;\n';
      final sheet = parseCsvText(text);
      final preview = buildPreview(sheet, guessMapping(sheet.header), CsvDateFormat.ymd, DecimalSep.comma);
      final report = await importCsvRows(db, preview, defaultAccountId: courant);

      expect(report.imported, 6);
      expect(report.skipped, 1);
      expect(report.createdAccounts, ['Banque B']);
      expect(report.createdCategories, ['Alimentation › Restaurant', 'Loisirs', 'Alimentation']);

      final accounts = await db.select(db.accounts).get();
      expect(accounts.map((a) => (a.name, a.currency)), [('Courant', 'EUR'), ('Banque B', 'EUR')]);
      final banque = accounts.last.id;

      final cats = await db.select(db.categories).get();
      final resto = cats.singleWhere((c) => c.name == 'Restaurant');
      expect(resto.parentId, food);
      expect(resto.type, TxType.expense);
      // « Alimentation » en revenu est une autre catégorie que la dépense.
      expect(cats.where((c) => c.name == 'Alimentation').map((c) => c.type).toSet(), {TxType.expense, TxType.income});

      final txs = await (db.select(db.transactions)..orderBy([(t) => OrderingTerm.asc(t.day)])).get();
      expect(txs, hasLength(6));
      expect(txs.every((t) => t.status == TxStatus.paid), true);
      expect([for (final t in txs) (t.day, t.type, t.amount, t.accountId, t.note)], [
        ('2025-01-01', TxType.income, 250000, banque, ''),
        ('2025-01-03', TxType.expense, 1290, courant, 'Dîner'),
        ('2025-01-04', TxType.expense, 500, courant, 'Pain'),
        ('2025-01-05', TxType.expense, 300, banque, ''),
        ('2025-01-06', TxType.income, 4000, courant, 'remboursement'),
        ('2025-01-07', TxType.expense, 100, courant, 'sans catégorie'),
      ]);
      expect(txs[1].categoryId, resto.id);
      expect(txs[2].categoryId, food);
      expect(txs[5].categoryId, isNull);
    });

    test('tout ou rien : une erreur annule l’import', () async {
      final sheet = parseCsvText('Date;Montant;Compte\n2025-01-01;-1;Nouveau\n');
      final preview = buildPreview(sheet, guessMapping(sheet.header), CsvDateFormat.ymd, DecimalSep.comma);
      await expectLater(importCsvRows(db, preview, defaultAccountId: 999), completes);
      final p2 = buildPreview(parseCsvText('Date;Montant\n2025-01-01;-1\n'),
          {0: CsvField.date, 1: CsvField.amount}, CsvDateFormat.ymd, DecimalSep.comma);
      final before = (await db.select(db.transactions).get()).length;
      // Compte par défaut inexistant → contrainte de clé étrangère → rien n'est inséré.
      await expectLater(importCsvRows(db, p2, defaultAccountId: 999), throwsA(anything));
      expect((await db.select(db.transactions).get()).length, before);
    });
  });
}
