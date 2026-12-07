/// Export des opérations en CSV (tableur français) et en XLSX (Excel).
///
/// Colonnes : Date ; Type ; Montant ; Devise ; Compte ; Catégorie ; Note.
/// Les montants des dépenses sont négatifs. Aucun `double` : les montants sont
/// écrits à partir des centimes sous forme de texte décimal.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../../data/database.dart';
import '../../data/repository.dart';

const List<String> exportHeader = ['Date', 'Type', 'Montant', 'Devise', 'Compte', 'Catégorie', 'Note'];

/// Séparateur affiché entre une catégorie parente et sa sous-catégorie.
const String categoryPathSeparator = ' › ';

/// Centimes → texte décimal à 2 chiffres (`-1290` → `-12.90`, ou `-12,90` avec [decimal] = `,`).
String centsToDecimal(int cents, {String decimal = '.'}) {
  final sign = cents < 0 ? '-' : '';
  final abs = cents.abs();
  return '$sign${abs ~/ 100}$decimal${(abs % 100).toString().padLeft(2, '0')}';
}

/// Montant signé : négatif pour une dépense.
int signedCents(Txn tx) => tx.type == TxType.expense ? -tx.amount : tx.amount;

String typeLabel(TxType t) => t == TxType.expense ? 'Dépense' : 'Revenu';

/// Chemins `Parent › Enfant` de toutes les catégories (pour [exportCsv] / [exportXlsx]).
Map<int, String> buildCategoryPaths(List<Category> categories) {
  final byId = {for (final c in categories) c.id: c};
  return {
    for (final c in categories)
      c.id: c.parentId != null && byId[c.parentId] != null
          ? '${byId[c.parentId]!.name}$categoryPathSeparator${c.name}'
          : c.name,
  };
}

String _categoryName(TxView v, Map<int, String>? paths) {
  final c = v.category;
  if (c == null) return '';
  return paths?[c.id] ?? c.name;
}

List<String> _cells(TxView v, Map<int, String>? paths, String decimal) => [
      v.tx.day,
      typeLabel(v.tx.type),
      centsToDecimal(signedCents(v.tx), decimal: decimal),
      v.account.currency,
      v.account.name,
      _categoryName(v, paths),
      v.tx.note,
    ];

String _csvField(String s, String sep) {
  if (s.contains(sep) || s.contains('"') || s.contains('\n') || s.contains('\r')) {
    return '"${s.replaceAll('"', '""')}"';
  }
  return s;
}

/// Export CSV (RFC 4180 : guillemets si besoin, fins de ligne CRLF).
///
/// Virgule décimale française si [sep] n'est pas `,` (sinon point décimal).
/// [withBom] : ajoute l'indicateur UTF-8 pour qu'Excel affiche bien les accents.
String exportCsv(
  List<TxView> rows, {
  String sep = ';',
  Map<int, String>? categoryPath,
  bool withBom = false,
}) {
  final decimal = sep == ',' ? '.' : ',';
  final b = StringBuffer();
  if (withBom) b.write('﻿');
  b.write(exportHeader.map((h) => _csvField(h, sep)).join(sep));
  b.write('\r\n');
  for (final v in rows) {
    b.write(_cells(v, categoryPath, decimal).map((c) => _csvField(c, sep)).join(sep));
    b.write('\r\n');
  }
  return b.toString();
}

// ---------------------------------------------------------------- XLSX

String _xmlEscape(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    // Caractères interdits en XML 1.0 (contrôles sauf tab / LF / CR).
    if (r < 0x20 && r != 0x09 && r != 0x0A && r != 0x0D) continue;
    if (r == 0xFFFE || r == 0xFFFF) continue;
    switch (r) {
      case 0x26:
        b.write('&amp;');
      case 0x3C:
        b.write('&lt;');
      case 0x3E:
        b.write('&gt;');
      case 0x22:
        b.write('&quot;');
      default:
        b.writeCharCode(r);
    }
  }
  return b.toString();
}

String _colName(int index) {
  var n = index + 1;
  var s = '';
  while (n > 0) {
    final m = (n - 1) % 26;
    s = String.fromCharCode(65 + m) + s;
    n = (n - 1) ~/ 26;
  }
  return s;
}

const _xmlHead = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';
const _nsMain = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
const _nsRel = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const _nsPkgRel = 'http://schemas.openxmlformats.org/package/2006/relationships';

const _contentTypes = '$_xmlHead'
    '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
    '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
    '<Default Extension="xml" ContentType="application/xml"/>'
    '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
    '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
    '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
    '</Types>';

const _rootRels = '$_xmlHead'
    '<Relationships xmlns="$_nsPkgRel">'
    '<Relationship Id="rId1" Type="$_nsRel/officeDocument" Target="xl/workbook.xml"/>'
    '</Relationships>';

const _workbook = '$_xmlHead'
    '<workbook xmlns="$_nsMain" xmlns:r="$_nsRel">'
    '<sheets><sheet name="Opérations" sheetId="1" r:id="rId1"/></sheets>'
    '</workbook>';

const _workbookRels = '$_xmlHead'
    '<Relationships xmlns="$_nsPkgRel">'
    '<Relationship Id="rId1" Type="$_nsRel/worksheet" Target="worksheets/sheet1.xml"/>'
    '<Relationship Id="rId2" Type="$_nsRel/styles" Target="styles.xml"/>'
    '</Relationships>';

/// Styles : 0 = normal, 1 = montant `#,##0.00`, 2 = en-tête en gras.
const _styles = '$_xmlHead'
    '<styleSheet xmlns="$_nsMain">'
    '<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font>'
    '<font><b/><sz val="11"/><name val="Calibri"/></font></fonts>'
    '<fills count="2"><fill><patternFill patternType="none"/></fill>'
    '<fill><patternFill patternType="gray125"/></fill></fills>'
    '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
    '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
    '<cellXfs count="3">'
    '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
    '<xf numFmtId="4" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
    '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
    '</cellXfs>'
    '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
    '</styleSheet>';

String _textCell(String ref, String text, {int style = 0}) {
  final s = style == 0 ? '' : ' s="$style"';
  return '<c r="$ref" t="inlineStr"$s><is><t xml:space="preserve">${_xmlEscape(text)}</t></is></c>';
}

String _numberCell(String ref, String number, {int style = 1}) => '<c r="$ref" s="$style"><v>$number</v></c>';

/// Colonne du montant (index 2) : cellule numérique.
const int _amountCol = 2;

/// Export XLSX minimal (une feuille « Opérations ») : montants en cellules
/// numériques, dates en texte `YYYY-MM-DD`.
Uint8List exportXlsx(List<TxView> rows, {Map<int, String>? categoryPath}) {
  final sheet = StringBuffer()
    ..write(_xmlHead)
    ..write('<worksheet xmlns="$_nsMain" xmlns:r="$_nsRel">')
    ..write('<sheetViews><sheetView workbookViewId="0">'
        '<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>'
        '</sheetView></sheetViews>')
    ..write('<cols><col min="1" max="1" width="12" customWidth="1"/>'
        '<col min="2" max="2" width="10" customWidth="1"/>'
        '<col min="3" max="3" width="12" customWidth="1"/>'
        '<col min="4" max="4" width="8" customWidth="1"/>'
        '<col min="5" max="6" width="22" customWidth="1"/>'
        '<col min="7" max="7" width="40" customWidth="1"/></cols>')
    ..write('<sheetData>');

  sheet.write('<row r="1">');
  for (var c = 0; c < exportHeader.length; c++) {
    sheet.write(_textCell('${_colName(c)}1', exportHeader[c], style: 2));
  }
  sheet.write('</row>');

  for (var i = 0; i < rows.length; i++) {
    final r = i + 2;
    final cells = _cells(rows[i], categoryPath, '.');
    sheet.write('<row r="$r">');
    for (var c = 0; c < cells.length; c++) {
      final ref = '${_colName(c)}$r';
      sheet.write(c == _amountCol ? _numberCell(ref, cells[c]) : _textCell(ref, cells[c]));
    }
    sheet.write('</row>');
  }
  sheet.write('</sheetData></worksheet>');

  final archive = Archive()
    ..addFile(ArchiveFile.bytes('[Content_Types].xml', utf8.encode(_contentTypes)))
    ..addFile(ArchiveFile.bytes('_rels/.rels', utf8.encode(_rootRels)))
    ..addFile(ArchiveFile.bytes('xl/workbook.xml', utf8.encode(_workbook)))
    ..addFile(ArchiveFile.bytes('xl/_rels/workbook.xml.rels', utf8.encode(_workbookRels)))
    ..addFile(ArchiveFile.bytes('xl/styles.xml', utf8.encode(_styles)))
    ..addFile(ArchiveFile.bytes('xl/worksheets/sheet1.xml', utf8.encode(sheet.toString())));
  return ZipEncoder().encodeBytes(archive);
}
