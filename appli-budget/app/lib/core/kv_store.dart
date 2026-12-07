import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Réglages clé → valeur texte, lus de façon synchrone (cache mémoire)
/// et écrits dans la base chiffrée (table `settings`).
abstract class KeyValueStore {
  String? get(String key);
  Future<void> set(String key, String? value);

  bool getBool(String key, {bool fallback = false}) {
    final v = get(key);
    return v == null ? fallback : v == '1';
  }

  int getInt(String key, {int fallback = 0}) => int.tryParse(get(key) ?? '') ?? fallback;

  Future<void> setBool(String key, bool value) => set(key, value ? '1' : '0');
  Future<void> setInt(String key, int value) => set(key, '$value');
}

/// Implémentation en mémoire (tests, démo web).
class MemoryKeyValueStore extends KeyValueStore {
  MemoryKeyValueStore([Map<String, String>? initial]) : _m = {...?initial};
  final Map<String, String> _m;

  @override
  String? get(String key) => _m[key];

  @override
  Future<void> set(String key, String? value) async {
    value == null ? _m.remove(key) : _m[key] = value;
  }
}

/// Fourni par `main.dart` (surchargé avec la vraie implémentation).
final keyValueStoreProvider = Provider<KeyValueStore>((ref) => MemoryKeyValueStore());
