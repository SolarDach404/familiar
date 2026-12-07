import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../../core/money.dart';
import '../../core/period.dart';
import '../../data/db.dart';
import '../../data/repo.dart';

/// CSV (séparateur `;`, virgule décimale) lisible par Excel et LibreOffice.
String transactionsToCsv(List<TxView> items) {
  String q(String v) => '"${v.replaceAll('"', '""')}"';
  final b = StringBuffer('Date;Type;Montant;Devise;Compte;Catégorie;Sous-catégorie;Statut;Note\r\n');
  for (final v in items) {
    final cat = v.parent ?? v.category;
    final sub = v.parent == null ? null : v.category;
    b.write([
      isoDate(v.tx.date),
      v.tx.type == TxType.expense ? 'Dépense' : 'Revenu',
      formatMoney(v.signed, v.account.currency, showCurrency: false).replaceAll(' ', '').replaceAll('−', '-'),
      v.account.currency,
      q(v.account.name),
      q(cat?.name ?? ''),
      q(sub?.name ?? ''),
      v.tx.status == TxStatus.paid ? 'Payée' : 'Prévue',
      q(v.tx.note),
    ].join(';'));
    b.write('\r\n');
  }
  return b.toString();
}

/// Demande où enregistrer le CSV. Renvoie un message pour l'utilisateur.
Future<String> exportTransactionsCsv(List<TxView> items) async {
  // BOM UTF-8 pour qu'Excel lise bien les accents.
  final bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(transactionsToCsv(items))]);
  try {
    final uri = await FilePicker.saveFile(
      fileName: 'operations_${isoDate(DateTime.now())}.csv',
      bytes: bytes,
      mimeType: 'text/csv',
    );
    return uri == null ? 'Export annulé' : '${items.length} opérations exportées';
  } catch (e) {
    return "Export impossible : $e";
  }
}
