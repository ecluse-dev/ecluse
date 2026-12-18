import 'dart:async';

import 'package:ecluse_core/ecluse_core.dart';

import 'prolongation_particule.dart' show unionAdditive;

/// Socle de l'extension d'un nom retenu par un mot de plus (P2-737, T2 de la
/// spec `agent/specs/P2-735.md`). Ce fichier est interne (non exporté).
///
/// Pourquoi un socle sans règle : trois PR de correction d'une fuite de nom en
/// minuscules (#1153, #1154, #1155) ont été bloquées pour des régressions que la
/// garde ne voyait pas (la spec § 1). Elles allongeaient ou créaient une
/// entité NOM **dans le détecteur**, où `resolveOverlaps` départage à la
/// longueur : un NOM plus long qu'une entité voisine l'emportait et la fin de
/// l'autre sortait en clair. Ici l'extension se calcule **sur le résultat
/// final** d'`Ecluse.redact`, après la résolution, comme la prolongation de
/// P2-489 :
///
/// - **N1** : elle est additive par construction ([extensionNomAdditive]) ;
///   aucun caractère masqué sans elle n'est démasqué ;
/// - **N5** : l'extension est coupée avant le premier empan qui n'est pas un
///   NOM (adresse, établissement, identifiant…), donc aucun départage à la
///   longueur n'a lieu et la liste reste disjointe ;
/// - **N6** : le mot ajouté est entouré de blancs ou de ponctuation, jamais
///   collé à un chiffre, à un « @ » ou à un courriel ;
/// - **N7** : un mot ajouté n'est pas un patronyme établi
///   ([valeurPourEtat]) ;
/// - **N12** : aucune valeur du texte ne sort d'ici : le témoin ne garde que
///   des positions, aucun message ni `toString` ne porte un mot.
///
/// **Aucun contexte n'est actif dans cette version** ([reglesDeProduction] est
/// vide) : le résultat d'`Ecluse.redact` est celui de `main`, octet pour octet.
/// Les contextes K1 à K3 (spec § 4) entrent un par un (P2-738 à P2-740), chacun
/// sous sa clé de zone. N2 (passe séparée, jamais dans la boucle de `detect`)
/// est tenue d'office : la règle lit le résultat final, pas les mots.

/// Contextes admis par le tableau fermé du § 4 de la spec.
enum ContexteNom { k1, k2, k3 }

/// Un ajout demandé par une règle : le passage `[debut, fin)` du texte est
/// ajouté à l'entité NOM d'indice [entite] de la liste finale (clé de lecture :
/// ni un mot ni une valeur, seulement des positions).
class AjoutDeNom {
  const AjoutDeNom(this.entite, this.debut, this.fin);

  final int entite;
  final int debut;
  final int fin;
}

/// Règle d'un contexte : lit le texte et la liste finale, rend les ajouts
/// voulus. Elle ne voit jamais les mots à la place du socle : c'est
/// [etendreNoms] qui applique N5 et N6 à ce qu'elle demande.
typedef RegleExtension = List<AjoutDeNom> Function(
    String texte, List<DetectedEntity> finales);

/// Règles actives en production : **aucune** (T2). Un contexte n'y entre que
/// par une décision du mainteneur (spec N3), avec sa mesure et ses témoins.
const Map<ContexteNom, RegleExtension> reglesDeProduction = {};

/// Clé de zone : le contexte donné est éteint dans cette zone (lecture « sans
/// la règle »). Une zone, et non une variable statique : la détection est
/// asynchrone et deux appels concurrents ne doivent jamais se voir.
final Map<ContexteNom, Object> _clesSans = {
  for (final c in ContexteNom.values) c: Object(),
};

/// Clé de zone du témoin d'application.
final Object _cleTemoin = Object();

/// Témoin : positions (début, fin) des passages que l'extension a ajoutés.
/// Seulement des positions (N12) : aucune valeur du texte.
class TemoinExtensionNom {
  bool appliquee = false;
  final List<(int, int)> ajouts = [];
}

/// Vrai si le contexte [c] est éteint dans la zone courante.
bool extensionNomEteinte(ContexteNom c) => Zone.current[_clesSans[c]!] == true;

/// Exécute [corps] avec le contexte [c] éteint (lecture « sans la règle »).
Future<T> sansExtensionNom<T>(ContexteNom c, Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {_clesSans[c]!: true});

/// Exécute [corps] avec un témoin des passages ajoutés.
Future<T> avecTemoinExtensionNom<T>(
        TemoinExtensionNom t, Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {_cleTemoin: t});

/// Empan que l'entité avait avant l'extension (N7), noté sur l'entité étendue.
final Expando<(int, int)> _empanAvant =
    Expando<(int, int)>('empanAvantExtensionNom');

/// Valeur que la lecture de `main` donnait à [e] : l'empan d'avant le passage
/// que l'extension a ajouté. C'est elle qui établit un patronyme dans le dossier
/// (`patronymeEtabli`), jamais la valeur étendue : un mot ajouté n'est pas un
/// patronyme établi, et le patronyme que `main` établissait ne se perd pas (N7,
/// cause C4 de la spec).
String valeurPourEtat(DetectedEntity e) {
  final avant = _empanAvant[e];
  if (avant == null) return e.value;
  return e.value.substring(avant.$1 - e.start, avant.$2 - e.start);
}

/// Prédicat de N4 pour un mot à trait d'union : chacune de ses parties doit
/// passer la liste de N4 « prise seule ». Les listes de N4 entrent avec leurs
/// contextes ; faute de liste, le défaut est de **refuser** (la règle ne joue
/// pas, `main` reste).
bool _aucunePartieAdmise(String partie) => false;

final RegExp _lettre = RegExp(r'\p{L}', unicode: true);
final RegExp _chiffre = RegExp(r'\d');
const String _blancs = ' \u00a0\u202f';

bool _blanc(String c) => _blancs.contains(c);

/// Applique N5 puis N6 à l'ajout demandé : rend le passage `(debut, fin)`
/// finalement admis, ou `null` (la règle ne joue pas ; `main` reste).
///
/// - N5 : coupé avant le premier empan de [protegees] (tout empan qui n'est pas
///   un NOM) qui commence dans le passage ; refusé si le passage commence dans
///   un empan protégé. Le trait d'union qui précède la coupure est rogné
///   (« malorvin-esat » devient « malorvin »).
/// - N6 : le mot est entouré de blancs ou de ponctuation de chaque côté ; sans
///   chiffre dedans ni collé à un chiffre ; pas de « @ » ni de point suivi
///   d'une lettre (courriel) ; pas de bloc de chiffres derrière lui après des
///   blancs ; un mot à trait d'union n'est admis que si chaque partie passe
///   [partieAdmise].
(int, int)? borneAjout(
  String texte,
  int debut,
  int fin,
  List<DetectedEntity> protegees, {
  bool Function(String partie) partieAdmise = _aucunePartieAdmise,
}) {
  if (debut < 0 || fin > texte.length || fin <= debut) return null;
  var coupe = false;
  for (final p in protegees) {
    if (p.end <= debut || p.start >= fin) continue;
    // Le passage commence dans un empan protégé : refusé.
    if (p.start <= debut) return null;
    fin = p.start;
    coupe = true;
  }
  if (coupe) {
    while (fin > debut && texte[fin - 1] == '-') {
      fin--;
    }
  }
  if (fin <= debut) return null;
  final mot = texte.substring(debut, fin);
  if (_chiffre.hasMatch(mot) || !_lettre.hasMatch(mot)) return null;
  // Bord gauche : un blanc ou une ponctuation, jamais une lettre, un chiffre ou
  // un trait d'union (« ab-123-cd » : le mot précédent est collé).
  if (debut > 0) {
    final avant = texte[debut - 1];
    if (_lettre.hasMatch(avant) || _chiffre.hasMatch(avant) || avant == '@') {
      return null;
    }
  }
  if (!coupe && fin < texte.length) {
    final apres = texte[fin];
    if (_lettre.hasMatch(apres) ||
        _chiffre.hasMatch(apres) ||
        apres == '@' ||
        apres == '-' ||
        apres == "'" ||
        apres == '’') {
      return null;
    }
    // Un point suivi d'une lettre : fragment de courriel ou de domaine.
    if (apres == '.' &&
        fin + 1 < texte.length &&
        _lettre.hasMatch(texte[fin + 1])) {
      return null;
    }
    // Un bloc de chiffres derrière le mot, après des blancs (« fr 48 1234 »).
    var k = fin;
    while (k < texte.length && _blanc(texte[k])) {
      k++;
    }
    if (k > fin &&
        k + 1 < texte.length &&
        _chiffre.hasMatch(texte[k]) &&
        _chiffre.hasMatch(texte[k + 1])) {
      return null;
    }
  }
  if (mot.contains('-') &&
      !mot.split('-').every((p) => p.isNotEmpty && partieAdmise(p))) {
    return null;
  }
  return (debut, fin);
}

/// Résultat de l'extension : [finales] où chaque NOM ciblé par une règle active
/// couvre en plus le passage admis. Rend [finales] elle-même quand rien n'est
/// ajouté (le calcul sans règle est la lecture de `main`, octet pour octet).
///
/// Le passage ajouté est fusionné **dans l'entité NOM existante** : une seule
/// valeur, un seul jeton, relue dans [texte] (jamais réécrite, règle 3). Si le
/// passage touche une autre entité, la règle ne joue pas. Rien n'est ajouté à
/// une entité qui n'est pas un NOM.
///
/// [regles] : règles à jouer ; la production n'en a aucune. Une règle éteinte
/// par [sansExtensionNom] ne joue pas.
List<DetectedEntity> etendreNoms(
  String texte,
  List<DetectedEntity> finales, {
  Map<ContexteNom, RegleExtension> regles = reglesDeProduction,
  bool Function(String partie) partieAdmise = _aucunePartieAdmise,
}) {
  if (regles.isEmpty) return finales;
  final temoin = Zone.current[_cleTemoin];
  var courantes = finales;
  for (final MapEntry(key: contexte, value: regle) in regles.entries) {
    if (extensionNomEteinte(contexte)) continue;
    final protegees = [
      for (final e in courantes)
        if (e.type != EntityType.nom) e
    ];
    // Les ajouts se lisent sur la liste de départ de ce contexte et s'appliquent
    // du dernier au premier : les indices restent valides.
    final ajouts = regle(texte, courantes).toList()
      ..sort((a, b) => b.entite - a.entite);
    for (final a in ajouts) {
      if (a.entite < 0 || a.entite >= courantes.length) continue;
      final cible = courantes[a.entite];
      if (cible.type != EntityType.nom) continue;
      final borne = borneAjout(texte, a.debut, a.fin, protegees,
          partieAdmise: partieAdmise);
      if (borne == null) continue;
      final (debut, fin) = borne;
      final nouvelle = _fusionne(texte, courantes, cible, debut, fin);
      if (nouvelle == null) continue;
      courantes = nouvelle;
      if (temoin is TemoinExtensionNom) {
        temoin.appliquee = true;
        temoin.ajouts.add((debut, fin));
      }
    }
  }
  return courantes;
}

/// Fusionne le passage `[debut, fin)` dans [cible]. `null` (la règle ne joue
/// pas, `main` reste) si l'empan résultant toucherait une autre entité : une
/// entité qui n'est pas un NOM (N5 l'a déjà coupé : garde de dernier recours),
/// ou un autre NOM, dont le patronyme établi par `main` ne se lirait plus dans
/// la valeur étendue (N7). Union avec un NOM voisin : décision des tâches de
/// contexte, avec leur témoin.
List<DetectedEntity>? _fusionne(String texte, List<DetectedEntity> liste,
    DetectedEntity cible, int debut, int fin) {
  final d = cible.start < debut ? cible.start : debut;
  final f = cible.end > fin ? cible.end : fin;
  for (final e in liste) {
    if (identical(e, cible) || e.end <= d || e.start >= f) continue;
    return null;
  }
  final nouvelle = DetectedEntity(
    type: EntityType.nom,
    start: d,
    end: f,
    value: texte.substring(d, f),
    confidence: cible.confidence,
    tier: cible.tier,
    provenance: cible.provenance,
  );
  _empanAvant[nouvelle] = (cible.start, cible.end);
  return [
    for (final e in liste)
      if (!identical(e, cible)) e,
    nouvelle,
  ]..sort((a, b) => a.start - b.start);
}

/// Extension additive (N1) : la tête est le résultat de [etendreNoms], `main`
/// est [finales] ; [unionAdditive] garde la tête sauf là où elle démasquerait
/// un caractère que `main` masquait (amas entier alors repris de `main`).
List<DetectedEntity> extensionNomAdditive(
  String texte,
  List<DetectedEntity> finales, {
  Map<ContexteNom, RegleExtension> regles = reglesDeProduction,
  bool Function(String partie) partieAdmise = _aucunePartieAdmise,
}) {
  final tete =
      etendreNoms(texte, finales, regles: regles, partieAdmise: partieAdmise);
  if (identical(tete, finales)) return finales;
  return unionAdditive(finales, tete);
}
