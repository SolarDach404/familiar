import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:budget/data/database.dart';
import 'package:budget/data/repository.dart';
import 'package:budget/features/backup/export.dart';
import 'package:budget/features/import_csv/csv_import.dart';
import 'package:flutter_test/flutter_test.dart';

Txn txn(int id, TxType type, int amount, String day, {String note = '', int? categoryId}) => Txn(
      id: id,
      type: type,
      accountId: 1,
      categoryId: categoryId,
      amount: amount,
      day: day,
      note: note,
      status: TxStatus.paid,
      created: DateTime(2025),
      modified: DateTime(2025),
    );

void main() {
  const account = Account(
      id: 1, name: 'Compte courant', icon: 'wallet', color: 0, currency: 'EUR', includeInTotal: true,
      archived: false, favorite: false, position: 0, note: '');
  const food = Category(
      id: 1, name: 'Alimentation', type: TxType.expense, icon: 'x', color: 0, archived: false, position: 0, useCount: 0);
  const resto = Category(
      id: 2, name: 'Restaurant', type: TxType.expense, icon: 'x', color: 0, parentId: 1, archived: false,
      position: 0, useCount: 0);
  const salary = Category(
      id: 3, name: 'Salaire', type: TxType.income, icon: 'x', color: 0, archived: false, position: 0, useCount: 0);

  final rows = [
    TxView(txn(1, TxType.expense, 1290, '2025-01-03', note: 'Dîner; "Zoë"\nligne 2', categoryId: 2), account, resto),
    TxView(txn(2, TxType.income, 250000, '2025-01-01', categoryId: 3), account, salary),
    TxView(txn(3, TxType.expense, 5, '2025-01-04'), account, null),
    TxView(txn(4, TxType.expense, 123456789, '2025-01-05', categoryId: 1), account, food),
  ];
  final paths = buildCategoryPaths([food, resto, salary]);

  test('centsToDecimal sans double', () {
    expect(centsToDecimal(-1290), '-12.90');
    expect(centsToDecimal(5), '0.05');
    expect(centsToDecimal(-5, decimal: ','), '-0,05');
    expect(centsToDecimal(0), '0.00');
    expect(centsToDecimal(123456789), '1234567.89');
  });

  test('buildCategoryPaths', () {
    expect(paths, {1: 'Alimentation', 2: 'Alimentation › Restaurant', 3: 'Salaire'});
  });

  test('CSV : en-tête, virgule décimale, signe, guillemets RFC 4180', () {
    final csv = exportCsv(rows, categoryPath: paths);
    final lines = csv.split('\r\n');
    expect(lines.first, 'Date;Type;Montant;Devise;Compte;Catégorie;Note');
    expect(csv, contains('2025-01-03;Dépense;-12,90;EUR;Compte courant;Alimentation › Restaurant;'
        '"Dîner; ""Zoë""\nligne 2"\r\n'));
    expect(csv, contains('2025-01-01;Revenu;2500,00;EUR;Compte courant;Salaire;\r\n'));
    expect(csv, contains('2025-01-04;Dépense;-0,05;EUR;Compte courant;;\r\n'));
    expect(csv, contains('2025-01-05;Dépense;-1234567,89;'));
    expect(csv.endsWith('\r\n'), true);
  });

  test('CSV : sans chemins → nom simple ; séparateur virgule → point décimal ; BOM', () {
    final csv = exportCsv(rows.take(1).toList(), sep: ',', withBom: true);
    expect(csv.startsWith('﻿Date,Type,Montant'), true);
    expect(csv, contains('2025-01-03,Dépense,-12.90,EUR,Compte courant,Restaurant,"Dîner; ""Zoë""\nligne 2"'));
  });

  test('CSV exporté relu par l’import', () {
    final sheet = parseCsvText(exportCsv(rows, categoryPath: paths, withBom: true));
    expect(sheet.separator, ';');
    expect(sheet.rows, hasLength(5));
    expect(sheet.rows[1][6], 'Dîner; "Zoë"\nligne 2');
    final mapping = guessMapping(sheet.header);
    final preview = buildPreview(sheet, mapping, CsvDateFormat.ymd, DecimalSep.comma);
    expect(preview.invalid, isEmpty);
    expect(preview.rows.first.cents, 1290);
    expect(preview.rows.first.type, TxType.expense);
    expect(preview.rows.first.category, 'Alimentation › Restaurant');
  });

  test('XLSX : structure du ZIP et cellules', () {
    final bytes = exportXlsx(rows, categoryPath: paths);
    final a = ZipDecoder().decodeBytes(bytes);
    expect(a.files.map((f) => f.name).toSet(), {
      '[Content_Types].xml',
      '_rels/.rels',
      'xl/workbook.xml',
      'xl/_rels/workbook.xml.rels',
      'xl/styles.xml',
      'xl/worksheets/sheet1.xml',
    });
    String file(String n) => utf8.decode(a.findFile(n)!.content);
    expect(file('[Content_Types].xml'), contains('/xl/worksheets/sheet1.xml'));
    expect(file('_rels/.rels'), contains('Target="xl/workbook.xml"'));
    expect(file('xl/workbook.xml'), contains('<sheet name="Opérations" sheetId="1" r:id="rId1"/>'));
    expect(file('xl/_rels/workbook.xml.rels'), contains('Target="worksheets/sheet1.xml"'));

    final sheet = file('xl/worksheets/sheet1.xml');
    expect(sheet, startsWith('<?xml'));
    expect(sheet, contains('<c r="A1" t="inlineStr" s="2"><is><t xml:space="preserve">Date</t></is></c>'));
    expect(sheet, contains('<c r="F1" t="inlineStr" s="2"><is><t xml:space="preserve">Catégorie</t></is></c>'));
    expect(sheet, contains('<c r="A2" t="inlineStr"><is><t xml:space="preserve">2025-01-03</t></is></c>'));
    expect(sheet, contains('<c r="C2" s="1"><v>-12.90</v></c>'));
    expect(sheet, contains('<c r="C3" s="1"><v>2500.00</v></c>'));
    expect(sheet, contains('<c r="C4" s="1"><v>-0.05</v></c>'));
    expect(sheet, contains('<c r="C5" s="1"><v>-1234567.89</v></c>'));
    expect(sheet, contains('Alimentation › Restaurant'));
    expect(sheet, contains('Dîner; &quot;Zoë&quot;\nligne 2'));
    expect(RegExp('<row ').allMatches(sheet).length, 5);
    // Balises équilibrées (contrôle grossier de la validité XML).
    expect(RegExp('<row ').allMatches(sheet).length, RegExp('</row>').allMatches(sheet).length);
    expect(RegExp('<c ').allMatches(sheet).length, RegExp('</c>').allMatches(sheet).length);
  });

  test('XLSX : caractères spéciaux échappés, contrôles supprimés', () {
    final r = TxView(txn(9, TxType.expense, 100, '2025-01-01', note: 'a<b>&c\u0001d'), account, null);
    final a = ZipDecoder().decodeBytes(exportXlsx([r]));
    final sheet = utf8.decode(a.findFile('xl/worksheets/sheet1.xml')!.content);
    expect(sheet, contains('a&lt;b&gt;&amp;cd'));
  });
}
