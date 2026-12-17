import 'dart:convert';

import 'asset_bytes.dart';

/// Rareté par âge (pyramide des âges, France entière).
///
/// Charge `age_pyramide.json` au premier usage.
class AgeRarity {
  AgeRarity(this._assets);

  final AssetBytes _assets;

  Map<int, int>? _byAge;
  int? _total;

  static const _assetKey = 'age_pyramide.json';

  /// Charge l'asset si nécessaire. Idempotent. Un asset illisible est refusé
  /// par une [FormatException] au motif fixe qui nomme la clé d'asset, sans
  /// le contenu (P2-682) : celle de `jsonDecode` ou `int.parse` recopie sa
  /// source, et l'[AssetBytes] injecté peut rendre autre chose que l'asset
  /// livré (mauvais fichier).
  Future<void> load() async {
    if (_byAge != null) return;

    final bytes = await _assets(_assetKey);
    final Map<String, dynamic> raw;
    try {
      raw = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    } on FormatException {
      throw const FormatException('$_assetKey : JSON illisible');
    }
    final byAge = raw.map((age, n) {
      final a = int.tryParse(age);
      if (a == null) {
        throw const FormatException('$_assetKey : âge illisible');
      }
      return MapEntry(a, n as int);
    });
    _byAge = byAge;
    _total = byAge.values.fold<int>(0, (sum, n) => sum + n);
  }

  void _checkLoaded() {
    if (_byAge == null) {
      throw StateError(
        'AgeRarity: appeler load() ou EcluseReference.preload() avant '
        'usage.',
      );
    }
  }

  int? countAtAge(int age) {
    _checkLoaded();
    return _byAge![age];
  }

  int get totalPopulation {
    _checkLoaded();
    return _total!;
  }

  double shareAtAge(int age) {
    final count = countAtAge(age);
    return count == null ? 0.0 : count / totalPopulation;
  }
}
