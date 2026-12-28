/// Envoi automatique vers le site « second cerveau » (version « online » seulement).
///
/// Rien ne part tant que l'appli n'est pas reliée avec un code créé sur le site.
/// Ensuite l'état des comptes (voir `site_export.dart`, en HTTPS) part après chaque
/// changement, au démarrage et au retour dans l'appli. En retour, l'appli reçoit seulement les
/// tickets de caisse photographiés sur le site, qu'elle ajoute en dépenses (voir `tickets.dart`).
library;

import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../providers.dart';
import '../currencies/online_rates.dart';
import 'site_export.dart';
import 'tickets.dart';

/// Propres à ce téléphone : jamais dans une sauvegarde, conservés lors d'une restauration
/// (voir `isDeviceSetting` dans backup_service.dart).
const syncCodeKey = 'security.sync.code';
const syncLastKey = 'security.sync.last';

final syncAvailableProvider = Provider<bool>((ref) => onlineFlavor);
final syncClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

/// Code de liaison : `https://adresse-du-site/#clé`.
class SyncLink {
  const SyncLink._(this.uri, this.key);
  final Uri uri;
  final String key;
  Uri get tickets => uri.replace(path: '/api/sync/tickets');

  /// `null` si le code est incomplet ou si l'adresse n'est pas en HTTPS.
  static SyncLink? parse(String? code) {
    final uri = Uri.tryParse(code?.trim() ?? '');
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty || uri.userInfo.isNotEmpty) return null;
    if (!RegExp(r'^[\w-]{43}$').hasMatch(uri.fragment)) return null;
    return SyncLink._(Uri.https(uri.authority, '/api/sync/budget'), uri.fragment);
  }
}

class SyncStatus {
  const SyncStatus({this.linked = false, this.sending = false, this.error});
  final bool linked;
  final bool sending;
  final String? error;
}

class SecondBrainSync extends Notifier<SyncStatus> {
  static const settle = Duration(seconds: 1);
  @visibleForTesting
  static Duration retry = const Duration(minutes: 1);
  @visibleForTesting
  static Duration timeout = const Duration(seconds: 30);

  SyncLink? _link;
  Timer? _timer;
  bool _dirty = false;
  bool _sending = false;

  @override
  SyncStatus build() {
    final code = ref.watch(settingProvider(syncCodeKey).select((s) => s.value));
    final link = _link = ref.watch(syncAvailableProvider) ? SyncLink.parse(code) : null;
    if (link == null) return const SyncStatus();

    final db = ref.watch(databaseProvider);
    final changes = db
        .tableUpdates(TableUpdateQuery.onAllTables([db.accounts, db.categories, db.transactions, db.transfers, db.recurringRules]))
        .listen((_) => _schedule(settle));
    // La devise principale et le jour de début du mois comptent aussi sur le site.
    ref.listen(mainCurrencyProvider, (before, after) => _settingChanged(before, after));
    ref.listen(monthStartDayProvider, (before, after) => _settingChanged(before, after));
    // Appli quittée juste après une dépense : l'envoi n'attend pas.
    final lifecycle = AppLifecycleListener(
      onResume: () => _schedule(Duration.zero),
      onHide: () {
        if (_dirty) _schedule(Duration.zero);
      },
    );
    ref.onDispose(() {
      _timer?.cancel();
      _dirty = false;
      changes.cancel();
      lifecycle.dispose();
    });
    _schedule(Duration.zero);
    return const SyncStatus(linked: true);
  }

  void _settingChanged(AsyncValue<Object>? before, AsyncValue<Object> after) {
    if (before?.value != null && after.value != null && before!.value != after.value) _schedule(settle);
  }

  void _schedule(Duration delay) {
    _dirty = true;
    _timer?.cancel();
    _timer = Timer(delay, _send);
  }

  Future<void> _send() async {
    final link = _link;
    // Un envoi en cours relit `_dirty` à la fin : le changement ne se perd pas.
    if (link == null || _sending) return;
    _sending = true;
    _dirty = false;
    state = const SyncStatus(linked: true, sending: true);
    String? error;
    var again = false;
    try {
      final Uint8List body;
      try {
        body = await buildSiteExport(ref.read(databaseProvider));
      } catch (e) {
        debugPrint('Second cerveau, préparation : $e');
        throw const _PreparationFailed();
      }
      final request = http.Request('POST', link.uri)
        ..followRedirects = false
        ..headers['authorization'] = 'Bearer ${link.key}'
        ..headers['content-type'] = 'application/octet-stream'
        ..bodyBytes = body;
      // Le délai couvre aussi la lecture de la réponse : un envoi bloqué ne doit pas empêcher les suivants.
      final response =
          await ref.read(syncClientProvider).send(request).then(http.Response.fromStream).timeout(timeout);
      if (response.statusCode == 401) {
        error = 'Le site ne reconnaît plus ce code. Crée-en un nouveau dans ses réglages.';
      } else if (response.statusCode != 200) {
        error = _serverMessage(response) ?? 'Le site a répondu une erreur (${response.statusCode}).';
        again = response.statusCode >= 500;
      } else {
        await _receiveTickets(link);
      }
    } on _PreparationFailed {
      error = 'L\'appli n\'a pas pu préparer l\'envoi. Nouvel essai automatique dans une minute.';
      again = true;
    } catch (_) {
      error = 'Pas de connexion. Nouvel essai automatique dans une minute.';
      again = true;
    } finally {
      _sending = false;
    }
    if (!ref.mounted) return;
    if (_link != link) return _schedule(Duration.zero); // relié à un autre code entre-temps
    state = SyncStatus(linked: true, error: error);
    if (error == null) await ref.read(databaseProvider).putSetting(syncLastKey, DateTime.now().toIso8601String());
    if (_dirty) {
      _schedule(settle);
    } else if (again) {
      _schedule(retry);
    }
  }

  /// Sans gravité en cas d'échec : le site garde ses tickets, ils reviendront au prochain envoi.
  Future<void> _receiveTickets(SyncLink link) async {
    try {
      final client = ref.read(syncClientProvider);
      Future<http.Response> call(String method, [Object? body]) {
        final request = http.Request(method, link.tickets)
          ..followRedirects = false
          ..headers['authorization'] = 'Bearer ${link.key}';
        if (body != null) {
          request
            ..headers['content-type'] = 'application/json'
            ..body = jsonEncode(body);
        }
        return client.send(request).then(http.Response.fromStream).timeout(timeout);
      }

      final response = await call('GET');
      if (response.statusCode != 200 || !ref.mounted || _link != link) return;
      final added = await addTickets(ref.read(repoProvider), Ticket.readAll(utf8.decode(response.bodyBytes)));
      if (added.isNotEmpty) await call('POST', {'ids': added});
    } catch (e) {
      debugPrint('Second cerveau, tickets : $e');
    }
  }

  static String? _serverMessage(http.Response response) {
    try {
      return (jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>)['error'] as String?;
    } catch (_) {
      return null;
    }
  }

  void sendNow() => _schedule(Duration.zero);

  /// Relie l'appli. Renvoie `false` si le code n'est pas valable.
  Future<bool> link(String code) async {
    if (SyncLink.parse(code) == null) return false;
    await ref.read(databaseProvider).putSetting(syncCodeKey, code.trim());
    return true;
  }

  Future<void> unlink() async {
    final db = ref.read(databaseProvider);
    await (db.delete(db.settings)..where((s) => s.key.isIn(const [syncCodeKey, syncLastKey]))).go();
  }
}

class _PreparationFailed implements Exception {
  const _PreparationFailed();
}

final secondBrainProvider = NotifierProvider<SecondBrainSync, SyncStatus>(SecondBrainSync.new);
