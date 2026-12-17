import 'asset_bytes.dart';
import 'gunzip.dart';
import 'normalize.dart';
import 'prenoms_effectifs_integres.dart';

/// Effectifs cumulés des prénoms de l'INSEE (naissances depuis 1900, deux
/// sexes), P2-149.
///
/// Pourquoi à côté de [FirstNameGazetteer] : la liste du gazetteer n'a pas
/// d'effectifs et garde tout prénom attribué au moins trois fois, donc des mots
/// courants (« Bilan », « Maison »). Un effectif permet un seuil : un mot
/// attribué une poignée de fois en un siècle n'est pas pris pour un prénom.
///
/// Charge `first_names_effectifs.tsv.gz` (produit par
/// `tools/build_prenoms_effectifs.py`) au premier usage ; hors de
/// `EcluseReference.preload`, comme les maladies rares : seul l'appelant qui
/// active l'option en paie le chargement.
class FirstNameFrequencies {
  FirstNameFrequencies(AssetBytes this._assets) : _integre = false;

  /// Effectifs **compilés dans le code** (P2-615, décision 133) : les prénoms
  /// d'effectif cumulé au moins égal à [seuilIntegre], sans asset ni accès
  /// disque ni appel à [load]. C'est ce qu'utilise `Ecluse.redact` par défaut.
  ///
  /// Le fichier source est généré par `tools/generer_prenoms_integres.dart` à
  /// partir de l'asset ; un test échoue si les deux divergent. La table est
  /// lue **au premier appel** de [effectif] (pas à l'import) et partagée par
  /// toutes les instances. Un prénom d'effectif inférieur à [seuilIntegre]
  /// n'y figure pas : [effectif] répond 0 pour lui, quel que soit son vrai
  /// effectif. Un seuil inférieur à [seuilIntegre] n'a donc pas de sens avec
  /// cette table (`PrenomsInsee.integre` le refuse).
  FirstNameFrequencies.integre()
      : _assets = null,
        _integre = true;

  /// Effectif au-dessous duquel un prénom n'est pas dans la table intégrée.
  static const int seuilIntegre = prenomsEffectifsIntegresSeuil;

  static const assetKey = 'first_names_effectifs.tsv.gz';

  final AssetBytes? _assets;
  final bool _integre;

  Map<String, int>? _effectifs;

  static Map<String, int>? _tableIntegree;

  /// Lit la table compilée (une fois par processus). Une ligne illisible est
  /// refusée ([FormatException], sans la recopier : le texte vient du code
  /// généré, jamais d'un utilisateur).
  static Map<String, int> _lisIntegree() {
    final deja = _tableIntegree;
    if (deja != null) return deja;
    final table = <String, int>{};
    var debut = 0;
    final brut = prenomsEffectifsIntegres;
    while (debut < brut.length) {
      var fin = brut.indexOf('\n', debut);
      if (fin < 0) fin = brut.length;
      final tab = brut.indexOf('\t', debut);
      final n = tab > debut && tab < fin
          ? int.tryParse(brut.substring(tab + 1, fin))
          : null;
      if (n == null) {
        throw const FormatException(
            'prenoms_effectifs_integres.dart : ligne illisible');
      }
      table[brut.substring(debut, tab)] = n;
      debut = fin + 1;
    }
    return _tableIntegree = table;
  }

  /// Charge l'asset si nécessaire. Idempotent. Une ligne mal formée est
  /// refusée ([FormatException]) plutôt qu'ignorée. Le motif donne la clé
  /// d'asset et le numéro de ligne, jamais la ligne (P2-682) : l'[AssetBytes]
  /// injecté peut rendre autre chose que l'asset livré (mauvais fichier), et
  /// la ligne recopiée sortirait avec l'exception.
  Future<void> load() async {
    if (_integre || _effectifs != null) return;
    final bytes = await _assets!(assetKey);
    final table = <String, int>{};
    var numero = 0;
    for (final ligne in gunzipLines(bytes)) {
      numero++;
      if (ligne.isEmpty || ligne.startsWith('#')) continue;
      final champs = ligne.split('\t');
      final n = champs.length == 2 ? int.tryParse(champs[1]) : null;
      if (n == null) {
        throw FormatException('$assetKey : ligne $numero illisible');
      }
      table[champs[0]] = n;
    }
    _effectifs = table;
  }

  bool get isLoaded => _integre || _effectifs != null;

  /// Effectif cumulé du prénom [token] (normalisé par [normName]), 0 s'il est
  /// absent du fichier.
  int effectif(String token) {
    final table = _integre ? _lisIntegree() : _effectifs;
    if (table == null) {
      throw StateError('FirstNameFrequencies : appeler load() avant usage.');
    }
    return table[normName(token)] ?? 0;
  }
}
