import 'dart:convert';

import 'asset_bytes.dart';
import 'gunzip.dart';
import 'normalize.dart';

/// Une commune française (COG INSEE).
class Commune {
  const Commune(
      this.code, this.libelle, this.norm, this.dep, this.reg, this.pmun);

  /// Code INSEE 5 caractères (ex. `"57672"`).
  final String code;

  /// Nom accentué (ex. `"Thionville"`).
  final String libelle;

  /// Nom normalisé pour lookup (ex. `"THIONVILLE"`).
  final String norm;

  /// Code département (ex. `"57"`, `"2A"`, `"971"`).
  final String dep;

  /// Code région (ex. `"44"`).
  final String reg;

  /// Population municipale. `null` pour ~20 communes (Paris/Lyon/Marseille —
  /// population sous leurs arrondissements — et communes de Mayotte au
  /// recensement retardé).
  final int? pmun;
}

/// Regroupement des 18 codes REG en 5 grandes zones géographiques.
///
/// Non fourni par les données sources : table définie dans ce package
/// (cf. spec Jalon 2 §4.1). Découpage par quadrant de la France
/// métropolitaine + Outre-mer.
const Map<String, String> _grandeZone = {
  // Nord : Île-de-France, Hauts-de-France, Normandie
  '11': 'Nord', '32': 'Nord', '28': 'Nord',
  // Est : Grand Est, Bourgogne-Franche-Comté, Auvergne-Rhône-Alpes
  '44': 'Est', '27': 'Est', '84': 'Est',
  // Sud : Provence-Alpes-Côte d'Azur, Occitanie, Corse
  '93': 'Sud', '76': 'Sud', '94': 'Sud',
  // Ouest : Bretagne, Pays de la Loire, Nouvelle-Aquitaine, Centre-Val de Loire
  '53': 'Ouest', '52': 'Ouest', '75': 'Ouest', '24': 'Ouest',
  // Outre-mer : Guadeloupe, Martinique, Guyane, La Réunion, Mayotte
  '01': 'Outre-mer', '02': 'Outre-mer', '03': 'Outre-mer',
  '04': 'Outre-mer', '06': 'Outre-mer',
};

/// Géographie communale : commune → département → région, et population.
///
/// Charge `geo_communes.csv.gz` + `geo_hierarchie.json` au premier usage.
class GeoHierarchy {
  GeoHierarchy(this._assets);

  final AssetBytes _assets;

  Map<String, Commune>? _byCode;
  Map<String, List<String>>? _byNorm;
  Map<String, String>? _depReg;
  Map<String, String>? _regLabel;
  Map<String, int>? _depPopulation;

  /// Départements dont au moins une commune n'a pas de population dans les
  /// données (Paris, Lyon et Marseille agrégées, Mayotte) : leur total serait
  /// faux, il est donc refusé plutôt que renvoyé.
  Set<String>? _depIncomplete;

  static const _csvKey = 'geo_communes.csv.gz';
  static const _hierKey = 'geo_hierarchie.json';

  /// Charge les assets si nécessaire. Idempotent. Une ligne ou un JSON
  /// illisible est refusé par une [FormatException] au motif fixe (clé
  /// d'asset et, pour le CSV, numéro de ligne), jamais le contenu (P2-682) :
  /// celle de `jsonDecode` ou `int.parse` recopie sa source, et l'[AssetBytes]
  /// injecté peut rendre autre chose que l'asset livré (mauvais fichier).
  Future<void> load() async {
    if (_byCode != null) return;

    final csvBytes = await _assets(_csvKey);
    final lines = gunzipLines(csvBytes);
    final byCode = <String, Commune>{};
    final byNorm = <String, List<String>>{};
    final depPopulation = <String, int>{};
    final depIncomplete = <String>{};
    var numero = 1;
    for (final line in lines.skip(1)) {
      numero++;
      if (line.isEmpty) continue;
      final fields = line.split(';');
      if (fields.length < 6) {
        throw FormatException('$_csvKey : ligne $numero illisible');
      }
      final code = fields[0];
      final dep = fields[1];
      final reg = fields[2];
      final pmunRaw = fields[3];
      final libelle = fields[5];
      // Normalisation recalculée avec celle des requêtes (`normName`) plutôt
      // que lue dans la colonne NORM du CSV : le script Python de génération
      // supprime œ, æ, ß… là où `normName` les développe (« Nœux » →
      // « NOEUX »), ce qui rendait ~110 communes introuvables par leur nom.
      final norm = normName(libelle);
      final pmun = pmunRaw.isEmpty ? null : int.tryParse(pmunRaw);
      if (pmunRaw.isNotEmpty && pmun == null) {
        throw FormatException('$_csvKey : ligne $numero illisible');
      }
      final commune = Commune(
        code,
        libelle,
        norm,
        dep,
        reg,
        pmun,
      );
      if (commune.pmun == null) depIncomplete.add(dep);
      byCode[code] = commune;
      byNorm.putIfAbsent(norm, () => []).add(code);
      depPopulation.update(
        dep,
        (total) => total + (commune.pmun ?? 0),
        ifAbsent: () => commune.pmun ?? 0,
      );
    }
    _byCode = byCode;
    _byNorm = byNorm;
    _depPopulation = depPopulation;
    _depIncomplete = depIncomplete;

    final hierBytes = await _assets(_hierKey);
    final Map<String, dynamic> hier;
    try {
      hier = jsonDecode(utf8.decode(hierBytes)) as Map<String, dynamic>;
    } on FormatException {
      throw const FormatException('$_hierKey : JSON illisible');
    }
    _depReg = (hier['dep_reg'] as Map<String, dynamic>)
        .map((dep, reg) => MapEntry(dep, reg as String));
    _regLabel = (hier['reg_label'] as Map<String, dynamic>)
        .map((reg, label) => MapEntry(reg, label as String));
  }

  /// Lève une erreur si [load] n'a pas encore été appelé — distingue
  /// « pas chargé » de « pas trouvé » plutôt que de renvoyer `null` pour
  /// les deux cas.
  void _checkLoaded() {
    if (_byCode == null) {
      throw StateError(
        'GeoHierarchy: appeler load() ou EcluseReference.preload() avant '
        'usage.',
      );
    }
  }

  Commune? communeByCode(String code) {
    _checkLoaded();
    return _byCode![code];
  }

  /// Recherche par nom brut (non normalisé). Candidats homonymes possibles.
  ///
  /// La **graphie exacte**, accents compris, l'emporte (P2-930) : « Lure »
  /// n'est pas « Luré », et calculer l'une sur l'autre affiche le risque d'une
  /// autre population. Sans graphie exacte, tous les candidats sans accents
  /// sont rendus, et l'appelant retient le cas prudent.
  ///
  /// Un nom écrit tout en capitales et sans accent n'est pas tenu pour exact :
  /// les accents des capitales sont souvent omis (« LURE » peut être « Luré »).
  List<Commune> communesByName(String rawName) {
    _checkLoaded();
    final norm = normName(rawName);
    final codes = _byNorm![norm] ?? const [];
    final candidats = codes.map((code) => _byCode![code]!).toList();
    final graphie = _graphie(rawName);
    if (rawName == rawName.toUpperCase() && graphie == norm) return candidats;
    final exacts = [
      for (final c in candidats)
        if (_graphie(c.libelle) == graphie) c,
    ];
    return exacts.isEmpty ? candidats : exacts;
  }

  /// Comme [normName], mais les accents et les ligatures sont gardés.
  static String _graphie(String s) => s
      .toUpperCase()
      .split(_separateurs)
      .where((mot) => mot.isNotEmpty)
      .join(' ');

  static final RegExp _separateurs = RegExp(r"[\s'’./-]+");

  int? population(String communeCode) {
    _checkLoaded();
    return _byCode![communeCode]?.pmun;
  }

  /// Population totale d'un département (somme des `pmun` de ses communes,
  /// `null` traité comme 0 — cf. [Commune.pmun]).
  ///
  /// Ajouté au Jalon 3 : nécessaire à l'estimateur de ré-identification
  /// (`ecluse_reid`) après généralisation lieu commune → département.
  ///
  /// Lève [ArgumentError] pour un département inconnu ou dont la population
  /// est incomplète dans les données (voir `_depIncomplete`) : renvoyer 0
  /// ou un total partiel donnait un faux « risque élevé » (F = 0).
  ///
  /// Les messages ne citent pas [dep] : le code est souvent déduit d'une
  /// commune du texte de l'utilisateur (P2-170, voie F5 de
  /// `agent/specs/P2-169.md`).
  int populationOfDep(String dep) {
    _checkLoaded();
    final total = _depPopulation![dep];
    if (total == null) {
      throw ArgumentError('département inconnu.');
    }
    if (_depIncomplete!.contains(dep)) {
      throw ArgumentError(
        'population du département incomplète dans les données '
        '(commune sans population) : estimation refusée.',
      );
    }
    return total;
  }

  /// Population totale d'une région : somme de [populationOfDep] de ses
  /// départements (P2-447, T4 de `agent/specs/P2-443.md`).
  ///
  /// **Refuse** (`ArgumentError`, motif fixe sans code ni nom) une région
  /// inconnue et toute région dont un département a une population incomplète
  /// dans les données : Mayotte (06), l'Île-de-France (11), Auvergne-Rhône-Alpes
  /// (84) et PACA (93), à cause de Paris, Lyon, Marseille et Mayotte. Un total
  /// partiel donnerait un F trop petit, donc un faux « risque élevé » (même
  /// raison que [populationOfDep]). Les 14 autres régions sont calculées.
  int populationOfRegion(String reg) {
    _checkLoaded();
    final deps = [
      for (final e in _depReg!.entries)
        if (e.value == reg) e.key,
    ];
    if (deps.isEmpty) {
      throw ArgumentError('région inconnue.');
    }
    var total = 0;
    for (final dep in deps) {
      final pop = _depPopulation![dep];
      if (pop == null || _depIncomplete!.contains(dep)) {
        throw ArgumentError(
          'population de la région incomplète dans les données '
          '(département sans population complète) : estimation refusée.',
        );
      }
      total += pop;
    }
    return total;
  }

  String? regionOfDep(String dep) {
    _checkLoaded();
    return _depReg![dep];
  }

  String? regionLabel(String reg) {
    _checkLoaded();
    return _regLabel![reg];
  }

  /// Échelle de généralisation, le carburant de la boucle ré-id (Jalon 3).
  ///
  /// 0 = commune, 1 = département, 2 = région, 3 = grande zone, 4 = France.
  /// Les niveaux 0-2 rendent ce que les données offrent (pas de libellé de
  /// département dans les assets, donc niveau 1 = code brut) ; le niveau 3
  /// utilise la table [_grandeZone] définie dans ce package.
  ///
  /// Un code de commune inconnu est **refusé** par un [ArgumentError] au
  /// motif fixe, sans le code (P2-683, règle 4) : le `!` levait une erreur
  /// sans motif, et le code reçu est souvent déduit du texte de l'utilisateur.
  String generalize(String communeCode, int level) {
    _checkLoaded();
    final commune = _byCode![communeCode];
    if (commune == null) {
      throw ArgumentError('commune inconnue : généralisation refusée.');
    }
    switch (level) {
      case 0:
        return commune.libelle;
      case 1:
        return commune.dep;
      case 2:
        return _regLabel![commune.reg] ?? commune.reg;
      case 3:
        return _grandeZone[commune.reg] ?? commune.reg;
      default:
        return 'France';
    }
  }
}
