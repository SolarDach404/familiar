import 'dart:async';

import 'package:budget/core/kv_store.dart';
import 'package:budget/data/providers.dart';
import 'package:budget/data/repository.dart';
import 'package:budget/features/backup/budget_backup.dart';
import 'package:budget/features/sync/second_brain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../data/test_db.dart';

final key = 'a' * 43;
final code = 'https://cerveau.test/#$key';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('code de liaison : HTTPS et clé complète obligatoires', () {
    final link = SyncLink.parse(' $code\n')!;
    expect(link.uri.toString(), 'https://cerveau.test/api/sync/budget');
    expect(link.key, key);
    for (final bad in [null, '', 'bonjour', 'http://cerveau.test/#$key', 'https://cerveau.test/#court', 'https://moi@cerveau.test/#$key']) {
      expect(SyncLink.parse(bad), isNull, reason: '$bad');
    }
  });

  late List<http.Request> sent;
  late int answer;
  late List<http.Request> ticketCalls;
  late String tickets; // vide : un site qui ne connaît pas les tickets
  late Completer<void>? gate;

  Future<(ProviderContainer, Repository)> open({bool available = true, Map<String, String> settings = const {}}) async {
    sent = [];
    answer = 200;
    ticketCalls = [];
    tickets = '';
    gate = null;
    final db = memoryDb();
    addTearDown(db.close);
    final repo = Repository(db);
    final c = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      keyValueStoreProvider.overrideWithValue(DbKeyValueStore(repo, settings)),
      syncAvailableProvider.overrideWithValue(available),
      syncClientProvider.overrideWithValue(MockClient((r) async {
        if (r.url.path == '/api/sync/tickets') {
          ticketCalls.add(r);
          return http.Response(tickets, tickets.isEmpty ? 404 : 200);
        }
        sent.add(r);
        await gate?.future;
        return http.Response('{}', answer);
      })),
    ]);
    addTearDown(c.dispose);
    c.listen(secondBrainProvider, (_, _) {});
    return (c, repo);
  }

  Future<void> wait([int ms = 1400]) => Future<void>.delayed(Duration(milliseconds: ms));

  test('rien ne part sans liaison, ni dans la version hors ligne', () async {
    await open();
    await wait(200);
    expect(sent, isEmpty);
    final (c, _) = await open(available: false, settings: {syncCodeKey: code});
    await wait(200);
    expect(sent, isEmpty);
    expect(c.read(secondBrainProvider).linked, isFalse);
  });

  test('envoie à la liaison puis après un changement, regroupé en un seul envoi', () async {
    final (c, repo) = await open();
    expect(await c.read(secondBrainProvider.notifier).link('faux'), isFalse);
    expect(await c.read(secondBrainProvider.notifier).link(code), isTrue);
    await wait(300);
    expect(sent, hasLength(1));
    expect(sent.single.headers['authorization'], 'Bearer $key');

    await repo.db.customInsert("INSERT INTO accounts (name, icon, color, currency) VALUES ('Courant', 'x', 1, 'EUR')", updates: {repo.db.accounts});
    await repo.db.customInsert("INSERT INTO accounts (name, icon, color, currency) VALUES ('Livret', 'x', 1, 'EUR')", updates: {repo.db.accounts});
    await wait();
    expect(sent, hasLength(2));
    final backup = await readBackup(sent.last.bodyBytes);
    expect(backup.tables['accounts']!.map((a) => a['name']), ['Courant', 'Livret']);
    // La clé reste sur le téléphone.
    expect('${backup.tables['settings']}', isNot(contains(key)));
    expect(c.read(appSettingsProvider)[syncLastKey], isNotNull);
  });

  test('un changement pendant un envoi repart ensuite', () async {
    final (_, repo) = await open(settings: {syncCodeKey: code});
    final g = gate = Completer<void>();
    await wait(200);
    expect(sent, hasLength(1));
    await repo.db.customInsert("INSERT INTO accounts (name, icon, color, currency) VALUES ('Courant', 'x', 1, 'EUR')", updates: {repo.db.accounts});
    await wait();
    expect(sent, hasLength(1));
    g.complete();
    await wait();
    expect(sent, hasLength(2));
  });

  test('réponse bloquée : le délai libère les envois suivants', () async {
    final normal = SecondBrainSync.timeout;
    SecondBrainSync.timeout = const Duration(milliseconds: 100);
    addTearDown(() => SecondBrainSync.timeout = normal);
    final (c, _) = await open(settings: {syncCodeKey: code});
    gate = Completer<void>();
    await wait(400);
    expect(c.read(secondBrainProvider).sending, isFalse);
    expect(c.read(secondBrainProvider).error, contains('connexion'));
    gate = null;
    c.read(secondBrainProvider.notifier).sendNow();
    await wait(300);
    expect(sent, hasLength(2));
    expect(c.read(secondBrainProvider).error, isNull);
  });

  test('sauvegarde impossible : annoncée comme telle, puis nouvel essai tout seul', () async {
    final normal = SecondBrainSync.retry;
    SecondBrainSync.retry = const Duration(milliseconds: 600);
    addTearDown(() => SecondBrainSync.retry = normal);
    final (c, repo) = await open(settings: {syncCodeKey: code});
    await repo.db.customStatement('ALTER TABLE rates RENAME TO rates_absente');
    await wait(300);
    expect(sent, isEmpty);
    expect(c.read(secondBrainProvider).error, contains('préparer'));
    await repo.db.customStatement('ALTER TABLE rates_absente RENAME TO rates');
    await wait(900);
    expect(sent, hasLength(1));
    expect(c.read(secondBrainProvider).error, isNull);
  });

  test('clé refusée : message clair ; délier arrête tout', () async {
    final (c, repo) = await open(settings: {syncCodeKey: code});
    answer = 401;
    await wait(300);
    expect(c.read(secondBrainProvider).error, contains('nouveau'));
    await c.read(secondBrainProvider.notifier).unlink();
    await repo.db.customInsert("INSERT INTO accounts (name, icon, color, currency) VALUES ('Courant', 'x', 1, 'EUR')", updates: {repo.db.accounts});
    await wait();
    expect(sent, hasLength(1));
    expect(c.read(secondBrainProvider).linked, isFalse);
  });

  test('ticket du site : dépense créée, site prévenu, nouvel état envoyé', () async {
    final (c, repo) = await open();
    await repo.db.customInsert("INSERT INTO accounts (name, icon, color, currency) VALUES ('Courant', 'x', 1, 'EUR')", updates: {repo.db.accounts});
    tickets = '{"tickets":[{"id":"t1","day":"2026-12-28","amount":2550,"currency":"EUR","label":"Boulangerie","categoryId":null}]}';
    await c.read(secondBrainProvider.notifier).link(code);
    await wait(500);
    expect(ticketCalls.map((r) => r.method), ['GET', 'POST']);
    expect(ticketCalls.every((r) => r.headers['authorization'] == 'Bearer $key'), isTrue);
    expect(ticketCalls.last.body, '{"ids":["t1"]}');
    await wait();
    expect((await repo.db.select(repo.db.transactions).get()).single.amount, 2550);
    final backup = await readBackup(sent.last.bodyBytes);
    expect(backup.tables['transactions'], hasLength(1));
    expect(c.read(secondBrainProvider).error, isNull);
  });

  test('site sans tickets : l\'envoi reste réussi', () async {
    final (c, _) = await open(settings: {syncCodeKey: code});
    await wait(300);
    expect(ticketCalls, hasLength(1));
    expect(c.read(secondBrainProvider).error, isNull);
  });
}
