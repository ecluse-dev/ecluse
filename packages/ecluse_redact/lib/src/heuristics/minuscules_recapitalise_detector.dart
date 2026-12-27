import 'package:ecluse_core/ecluse_core.dart';

import '../prolongation_particule.dart';
import 'casse.dart';
import 'etablissement_detector.dart';
import 'etablissement_keywords.dart';
import 'mots_neutres.dart';

/// Rend aux adresses et aux établissements d'un texte **sans aucune
/// majuscule** la casse que leurs détecteurs attendent (P2-120).
///
/// Pourquoi : [AdresseDetector] et [EtablissementDetector] reconnaissent un
/// nom de voie, une commune ou un nom d'établissement à sa majuscule
/// initiale. Sur un texte en minuscules, la mesure P2-117 trouve 100 % de
/// fuite pour les deux. Plutôt que d'écrire une seconde version de chaque
/// motif, ce détecteur passe au détecteur [interne] un **texte d'ombre** où
/// chaque mot reçoit une majuscule initiale (sauf les mots outils et les
/// unités, voir [estMotNeutre]), et les sigles d'établissement
/// connus (« ehpad », « ssiad ») sont remis en capitales. Le texte d'ombre a
/// **la même longueur** que l'original : les positions rendues valent pour
/// l'original, et la valeur est relue dans l'original.
///
/// Actif **seulement** si le texte n'a aucune majuscule, ou aucune minuscule
/// (texte en capitales, P2-122 : il est d'abord mis en minuscules) : sur un
/// texte en casse ordinaire il ne rend rien, et le comportement d'Écluse y
/// est inchangé.
/// Si une mise en capitale changeait la longueur (cas d'écriture rares), le
/// détecteur ne rend rien plutôt que des positions fausses.
///
/// Les noms de personnes ne passent **pas** par ce texte d'ombre : tout
/// capitaliser ferait d'un mot sur deux un nom possible. Ils ont leur
/// détecteur dédié, `NomMinusculesDetector` (P2-119).
final class MinusculesRecapitaliseDetector implements EntityDetector {
  const MinusculesRecapitaliseDetector(this.interne,
      {this.communesSeules = false,
      this.capitales = true,
      this.bornerFin = false});

  /// Arrêter l'étendue d'un établissement avant ce qui n'est pas un nom
  /// (P2-336) : voir [borneEtablissement]. Faux pour les adresses.
  final bool bornerFin;

  /// Traiter aussi un texte sans aucune minuscule. Faux pour les adresses :
  /// `AdresseDetector` lit déjà un texte en capitales (1,9 % de fuite sur
  /// l'adversarial, P2-121) et en écarte lui-même les mots neutres (P2-122).
  final bool capitales;

  /// Détecteur appliqué au texte d'ombre.
  final EntityDetector interne;

  /// Ne recapitaliser que la commune qui suit un code postal. Pour les
  /// adresses : une voie sans code postal n'est reconnue qu'à la majuscule de
  /// son nom, et tout recapitaliser ferait une adresse de « 3 chemin de fer »
  /// ou « 12 place disponible » (règle tenue par
  /// `adresse_sans_code_postal_test.dart`). Une voie sans code postal reste
  /// donc non détectée dans un texte en minuscules.
  final bool communesSeules;

  /// Code postal suivi des mots de la commune, jusqu'à une ponctuation ou une
  /// fin de ligne.
  static final RegExp _cpCommune = RegExp(
      r"(?<!\d)\d{5}[ \t\u00A0\u202F]+([\p{L}'’\- \t\u00A0\u202F]+)",
      unicode: true);

  /// Indice d'adresse suivi de ce qui le suit sur la même ligne (P2-131) :
  /// « située 30 boulevard aristide briand », « demeurant 3 route de
  /// vellexon », « adresse du chantier : 8 chemin des vignes ». Après un tel
  /// indice, le nom de voie est recapitalisé même sans code postal ; sans
  /// lui, « 3 chemin de fer » reste intact (`adresse_sans_code_postal_test`).
  static final RegExp _indiceAdresse = RegExp(
      r'(?<![\p{L}])(?:situ[ée]e?s?|sise?s?|demeurant|domicili[ée]e?s?|'
      r'r[ée]sidant|adresse[^:\n]{0,30}:)[ \t\u00A0\u202F]*(?:\n[ \t]*)?'
      r'(\d{1,4}[^\n,.;]{0,60})',
      unicode: true);

  @override
  EntityType get type => interne.type;

  static final RegExp _motEntier = RegExp(r'\p{L}+', unicode: true);

  /// Sigles d'établissement entièrement en capitales dans la liste partagée.
  /// « CEDEX » s'écrit en capitales dans une adresse ; « Cedex 9 » n'est
  /// pas reconnu jusqu'au numéro (mesure P2-122).
  static final Set<String> _sigles = {
    for (final k in etablissementKeywords)
      if (k.length > 1 && k == k.toUpperCase()) k.toLowerCase(),
    'cedex',
  };

  /// Élision en tête de commune (« 25250 l'isle-sur-le-doubs ») : « l » et
  /// « d » y prennent la majuscule, alors qu'ils restent neutres ailleurs.
  static final RegExp _elisionCommune = RegExp(
      r"(?<!\d)(\d{5}[ \t\u00A0\u202F]+)([ld])(?=['’]\p{L})",
      unicode: true);

  static String _recapitalise(String mot) {
    if (_sigles.contains(mot)) return mot.toUpperCase();
    if (estMotNeutre(mot)) return mot;
    final initiale = mot[0].toUpperCase();
    if (initiale.length != 1) return mot;
    return initiale + mot.substring(1);
  }

  /// Texte d'ombre, ou `null` si sa longueur différerait de l'original.
  /// Avec [seulementCommunes], seuls les mots qui suivent un code postal sont
  /// recapitalisés, et rien si le premier est un mot neutre (« 70000 euros »).
  static String? ombre(String text, {bool seulementCommunes = false}) {
    final String t;
    if (!seulementCommunes) {
      t = text.replaceAllMapped(_motEntier, (m) => _recapitalise(m.group(0)!));
    } else {
      t = text.replaceAllMapped(_cpCommune, (m) {
        final commune = m.group(1)!;
        // « l'isle » : l'élision ne décide pas, c'est le mot qui la suit.
        final mots = [
          for (final w in _motEntier.allMatches(commune)) w.group(0)!
        ];
        final premier = mots.length > 1 &&
                (mots[0] == 'l' || mots[0] == 'd') &&
                commune.trimLeft().length > 1 &&
                "'’".contains(commune.trimLeft()[1])
            ? mots[1]
            : (mots.isEmpty ? null : mots[0]);
        if (premier == null || estMotNeutre(premier)) return m.group(0)!;
        final debut =
            m.group(0)!.substring(0, m.group(0)!.length - commune.length);
        return debut +
            commune.replaceAllMapped(
                _motEntier, (w) => _recapitalise(w.group(0)!));
      });
    }
    var v = t;
    if (seulementCommunes) {
      v = v.replaceAllMapped(_indiceAdresse, (m) {
        final voie = m.group(1)!;
        final tete = m.group(0)!.substring(0, m.group(0)!.length - voie.length);
        return tete +
            voie.replaceAllMapped(
                _motEntier, (w) => _recapitalise(w.group(0)!));
      });
    }
    final u =
        v.replaceAllMapped(_elisionCommune, (m) => m.group(0)!.toUpperCase());
    return u.length == text.length ? u : null;
  }

  static final RegExp _blancs = RegExp(r'[ \t]+');

  /// Jours et mois : une date, pas un nom d'établissement (P2-336).
  static const Set<String> _joursEtMois = {
    'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', //
    'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août',
    'septembre', 'octobre', 'novembre', 'décembre',
  };

  /// Connecteurs qui, devant un jour ou un mois, annoncent une date (« le
  /// mardi », « en mars »). « de », « du » et « d' » en sont exclus quand il
  /// ne reste que le type : « EHPAD de Mars » peut être une commune.
  static const Set<String> _connecteursDate = {
    'le', 'la', 'les', 'en', 'au', 'aux', 'sur', //
  };

  static const Set<String> _connecteursNom = {
    'de',
    'du',
    'des',
    "d'",
    'd’',
    "l'",
    'l’',
  };

  /// Un type, un nombre et une unité de temps : « ESAT trois semaines »
  /// (P2-1412). La lecture n'est écartée que si elle ne dépasse pas la durée :
  /// un nom lu à sa suite garde le tout masqué. Lue dans le texte **d'origine** : le texte d'ombre
  /// capitalise la durée et ne la distingue plus d'un nom. Une majuscule
  /// (« ESAT Trois Semaines ») ou un mot de plus gardent le masquage.
  static final RegExp _typePuisDuree = RegExp(
      r'(?:centre hospitalier|[\p{L}’\x27]+)[ \t\u00A0\u202F]+'
      r'(?:\d+|une?|deux|trois|quatre|cinq|six|sept|huit|neuf|dix|onze|douze|'
      r'quinze|vingt|trente)[ \t\u00A0\u202F]+'
      r'(?:heures?|jours?|nuits?|semaines?|mois|ans?|années?)(?![\p{L}-])',
      unicode: true);

  /// Étendue de [valeur] (un établissement lu dans le texte d'ombre) une fois
  /// rognés, à la fin, les mots qui ne peuvent pas faire partie d'un nom :
  /// « depuis », un jour ou un mois (avec son article ou sa préposition). Rend
  /// la longueur gardée, ou 0 s'il ne reste que le type (« EHPAD le mardi »).
  ///
  /// Prudence (principe 0) : un jour ou un mois placé *tout de suite* après le
  /// type (« EHPAD Mars ») reste dans le nom, et « de », « du » ne suffisent
  /// pas à écarter une commune (« EHPAD de Mars »). Dans le doute, le
  /// masquage est gardé. Ne lit que la forme, n'imprime aucune valeur.
  static int borneEtablissement(String valeur) {
    var motCle = 0;
    final bas = valeur.toLowerCase();
    for (final k in [
      ...etablissementKeywords,
      ...etablissementKeywordsMinuscules
    ]) {
      final kb = k.toLowerCase();
      if (bas.startsWith(kb) && kb.length > motCle) motCle = kb.length;
    }
    if (motCle == 0) return valeur.length;
    // Mots après le type : (début, fin) dans [valeur].
    final mots = <(int, int)>[];
    var i = motCle;
    for (final m in _blancs.allMatches(valeur.substring(motCle))) {
      final d = motCle + m.start;
      final f = motCle + m.end;
      if (d > i) mots.add((i, d));
      i = f;
    }
    if (i < valeur.length) mots.add((i, valeur.length));
    // Retirer le type seul et ses blancs de tête.
    if (mots.isNotEmpty && mots.first.$1 == motCle) mots.removeAt(0);
    var garde = mots.length;
    String mot(int k) => valeur.substring(mots[k].$1, mots[k].$2).toLowerCase();
    while (garde > 0) {
      final dernier = mot(garde - 1);
      if (dernier == 'depuis') {
        garde--;
        continue;
      }
      if (!_joursEtMois.contains(dernier)) break;
      if (garde == 1) break; // « EHPAD Mars » : reste le nom.
      final avant = mot(garde - 2);
      if (_connecteursDate.contains(avant)) {
        garde -= 2;
      } else if (_connecteursNom.contains(avant)) {
        // « EHPAD Bellevue de Mars » : on garde (commune possible).
        break;
      } else {
        garde--;
      }
    }
    if (garde == mots.length) return valeur.length;
    return garde == 0 ? 0 : mots[garde - 1].$2;
  }

  @override
  List<DetectedEntity> detect(String text) {
    // Sans majuscule ou en casse de phrase (P2-138, `casse.dart`) : mode
    // minuscules ; sans minuscule : mode capitales ; casse ordinaire : rien.
    final casse = casseDuTexte(text);
    if (casse == CasseTexte.ordinaire) return const [];
    if (casse == CasseTexte.capitales && !capitales) return const [];
    final base = enMinuscules(text);
    if (base == null) return const [];
    // [communesSeules] ne vaut que pour un texte en minuscules : en
    // capitales, `AdresseDetector` reconnaissait déjà les voies sans code
    // postal (« 3 ROUTE DE VELLEXON ») avant P2-122, on ne les perd pas.
    final t = ombre(base,
        seulementCommunes: communesSeules && casse == CasseTexte.minuscules);
    if (t == null) return const [];
    final rendu = <DetectedEntity>[];
    for (final e in interne.detect(t)) {
      var fin = e.end;
      // P2-544 : un établissement lu par la lecture de `main` que le motif
      // coupe trop tôt (« entre loue » + « et doubs », espace insécable) est
      // prolongé comme en casse normale (P2-536). Règle qui AJOUTE du
      // masquage ; elle lit l'ombre, de même longueur que le texte.
      if (interne is EtablissementDetector &&
          !(interne as EtablissementDetector).lectureAjoutee &&
          !prolongation544Eteinte()) {
        fin = EtablissementDetector.finProlongee(t, e.start, e.end,
            prudent: true);
        if (fin > e.end) signaleProlongation544();
      }
      if (bornerFin) {
        final garde = borneEtablissement(text.substring(e.start, fin));
        if (garde == 0) continue;
        fin = e.start + garde;
      }
      if (interne is EtablissementDetector) {
        final duree = _typePuisDuree.matchAsPrefix(text, e.start);
        if (duree != null && fin <= duree.end) continue;
      }
      rendu.add(DetectedEntity(
        type: e.type,
        start: e.start,
        end: fin,
        value: text.substring(e.start, fin),
        confidence: e.confidence,
        tier: e.tier,
        provenance: e.provenance,
      ));
    }
    return rendu;
  }
}
