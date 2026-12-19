import 'dart:async';

import 'package:ecluse_core/ecluse_core.dart';

import 'heuristics/etablissement_keywords.dart';
import 'heuristics/french_first_names.dart';
import 'heuristics/mots_neutres.dart';
import 'heuristics/verbes_conjugues.dart';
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
const Map<ContexteNom, RegleExtension> reglesDeProduction = {
  ContexteNom.k1: regleK1,
};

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
  bool Function(String partie)? partieAdmise,
}) {
  if (regles.isEmpty) return finales;
  // En production, N4 s'applique à chaque partie d'un mot à trait d'union ;
  // une règle d'essai sans liste garde le refus par défaut du socle.
  final admise = partieAdmise ??
      (identical(regles, reglesDeProduction)
          ? _partieAdmiseK1
          : _aucunePartieAdmise);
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
      final borne =
          borneAjout(texte, a.debut, a.fin, protegees, partieAdmise: admise);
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
  bool Function(String partie)? partieAdmise,
}) {
  final tete =
      etendreNoms(texte, finales, regles: regles, partieAdmise: partieAdmise);
  if (identical(tete, finales)) return finales;
  return unionAdditive(finales, tete);
}

// ---------------------------------------------------------------------------
// Contexte K1 (P2-738, T3 de la spec P2-735) : le troisième mot d'un nom.
// ---------------------------------------------------------------------------

/// Copie de `NomMinusculesDetector._motsOutils` (privé ; ce fichier est le seul
/// prévu par la fiche). Mots outils : jamais un patronyme.
const Set<String> _outilsK1 = {
  'le',
  'la',
  'les',
  'l',
  'un',
  'une',
  'des',
  'de',
  'du',
  'd',
  'au',
  'aux',
  'et',
  'ou',
  'ni',
  'mais',
  'donc',
  'car',
  'or',
  'que',
  'qui',
  'quoi',
  'dont',
  'où',
  'si',
  'ne',
  'pas',
  'plus',
  'très',
  'bien',
  'aussi',
  'à',
  'a',
  'en',
  'dans',
  'sur',
  'sous',
  'par',
  'pour',
  'avec',
  'sans',
  'chez',
  'vers',
  'entre',
  'depuis',
  'pendant',
  'avant',
  'après',
  'contre',
  'est',
  'sont',
  'était',
  'sera',
  'été',
  'être',
  'avoir',
  'ont',
  'avait',
  'va',
  'vont',
  'vient',
  'viendra',
  'fait',
  'dit',
  'peut',
  'doit',
  'veut',
  'il',
  'elle',
  'ils',
  'elles',
  'on',
  'nous',
  'vous',
  'je',
  'tu',
  'se',
  'sa',
  'son',
  'ses',
  'leur',
  'leurs',
  'ce',
  'cet',
  'cette',
  'ces',
  'notre',
  'votre',
  'mon',
  'ma',
  'mes',
  'lui',
  'y',
  'tout',
  'tous',
  'toute',
  'toutes',
  'même',
  'autre',
  'directeur',
  'directrice',
  'demain',
  'hier',
  'aujourd',
  'matin',
  'soir',
  'midi',
};

/// Copie de `NomMinusculesDetector._motsDeDossier` (privé). Mots d'usage d'un
/// dossier, jours, mois, sigles, étiquettes de formulaire, qualificatifs de lieu.
const Set<String> _dossierK1 = {
  'soins',
  'sortie',
  'admission',
  'suivi',
  'transfert',
  'liaison',
  'medecine',
  'chirurgie',
  'psychiatrie',
  'geriatrie',
  'famille',
  'synthese',
  'consultation',
  'hospitalisation',
  'urgences',
  'candidature',
  'stage',
  'subvention',
  'annuelle',
  'financement',
  'region',
  'prise',
  'charge',
  'retraite',
  'complementaire',
  'complet',
  'complete',
  'retenue',
  'anonyme',
  'patient',
  'service',
  'juridique',
  'social',
  'sociale',
  'departemental',
  'departementale',
  'conseil',
  'cadre',
  'superieur',
  'superieure',
  'referent',
  'referente',
  'coordinatrice',
  'coordinateur',
  'psychologue',
  'infirmiere',
  'infirmier',
  'tutelles',
  'mensuel',
  'mensuelle',
  'primaire',
  'adulte',
  'local',
  'locale',
  'prochain',
  'prochaine',
  'dernier',
  'derniere',
  'lundi',
  'mardi',
  'mercredi',
  'jeudi',
  'vendredi',
  'samedi',
  'dimanche',
  'janvier',
  'fevrier',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'aout',
  'septembre',
  'octobre',
  'novembre',
  'decembre',
  'matin',
  'soir',
  'apres',
  'midi',
  'mdph',
  'caf',
  'rsa',
  'cpam',
  'cmp',
  'cmpp',
  'spip',
  'ars',
  'ccas',
  'esat',
  'ime',
  'sessad',
  'udaf',
  'pmi',
  'aah',
  'apa',
  'cdapph',
  'tel',
  'telephone',
  'portable',
  'fixe',
  'code',
  'postal',
  'date',
  'naissance',
  'adresse',
  'mail',
  'email',
  'courriel',
  'nir',
  'nom',
  'prenom',
  'numero',
  'ville',
  'rue',
  'iban',
  'rpps',
  'finess',
  'nord',
  'sud',
  'est',
  'ouest',
  'centre',
  'agglomeration',
  'mairie',
  'canton',
  'thermes',
};

/// Étiquettes de formulaire, fonctions et proches qui ne s'ajoutent jamais à un
/// nom (N4 ; liste de la sonde de #1153, formes sans accent). Elle ne retire
/// rien au masquage de `main` : elle borne seulement ce que K1 ajoute.
const Set<String> _structureK1 = {
  'mobile', 'fax', 'gsm', 'rib', 'secu', 'insee', 'ipp', 'ddn', 'domicile', //
  'contact', 'profession', 'matricule', 'allocataire', 'chambre', //
  'commune', 'cp', 'mel', 'bic', 'siret', 'siren', 'tuteur', 'tutrice', //
  'curateur', 'curatrice', 'mere', 'pere', 'fils', 'fille', 'frere', //
  'soeur', 'epoux', 'epouse', 'conjoint', 'conjointe', 'compagnon', //
  'compagne', 'medecin', 'aide', 'soignant', 'soignante', 'educateur', //
  'educatrice', 'assistant', 'assistante', 'directeur', 'directrice', //
  'responsable', 'voisin', 'voisine', 'ami', 'amie', 'enfant', 'parent', //
  'parents', 'ville', 'hopital', 'clinique', 'residence', 'maison', //
  // Types de voie (adresse sans numéro : « avenue des fleurs »).
  'avenue', 'boulevard', 'chemin', 'impasse', 'allee', 'place', 'route', //
  'quai', 'square', 'passage', 'cours', 'lotissement', 'chaussee', //
  'faubourg', 'esplanade', 'villa', 'hameau', 'cite', 'av', 'bd', 'rte', //
  'fbg', 'imp', 'sq', 'bis', 'ter', 'fr', 'cedex', //
  // Mots des contextes K2 et K3 (« ep. », « née ») : jamais un troisième mot.
  'ep', 'nee', 'veuve', 'vve', 'divorce', 'divorcee', //
  // Sigles de structures et mots d'usage d'un dossier.
  'ifsi', 'ehpad', 'chu', 'chr', 'ch', 'mas', 'fam', 'samsah', 'savs', //
  'itep', 'ems', 'ssiad', 'spasad', 'urssaf', 'cpts', 'dac', 'cesu', //
  'rapport', 'compte', 'rendu', 'bilan', 'note', 'courrier', 'courriel', //
  'dossier', 'fiche', 'projet', 'plan', 'evaluation', 'entretien', //
};

/// Premiers mots (sans accent) des mots-clés d'établissement : un mot qui
/// ouvre un établissement n'est pas un nom (« foyer », « institut »).
final Set<String> _motsClesEtablissementK1 = {
  for (final k in [
    ...etablissementKeywords,
    ...etablissementKeywordsMinuscules,
    ...etablissementTypesDuSoin,
    ...etablissementTypesNommes,
    ...etablissementTypesNommesTitre,
  ])
    _plieK1(k.toLowerCase().split(RegExp(r"[\s'’]+")).first),
};

const Set<String> _civilitesK1 = {
  'm', 'mme', 'mlle', 'monsieur', 'madame', 'mademoiselle', 'dr', //
  'docteur', 'pr', 'professeur', 'me', 'mgr', 'prof', //
};

/// Marqueurs des contextes K2 et K3 : un nom qui se termine par l'un d'eux
/// n'est pas un nom de deux mots pour K1.
const Set<String> _marqueursAutresContextesK1 = {
  'ep', 'epouse', 'nee', 'veuve', 'vve', //
};

const Set<String> _particulesK1 = {'de', 'du', 'des'};

const Map<String, String> _accentsK1 = {
  'à': 'a', 'â': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
  'î': 'i', 'ï': 'i', 'ô': 'o', 'ö': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', //
  'ÿ': 'y', 'ç': 'c', 'œ': 'oe', 'æ': 'ae', 'ñ': 'n', //
};

String _plieK1(String mot) =>
    mot.split('').map((c) => _accentsK1[c] ?? c).join();

final RegExp _suffixeQualificatifK1 =
    RegExp(r'(?:ée|ées|é|és|ante?s?|ive|ives|ifs?|inte|intes|ale|ales|aux)$');

const Set<String> _adjectifsK1 = {
  'pâle', 'vif', 'vive', 'clair', 'claire', 'foncé', 'sombre', 'net', //
  'nette', 'sèche', 'sec', 'blanc', 'noir', 'rouge', 'vert', 'bleu', //
  'jaune', 'gris', 'grise', 'beige', 'fine', 'fin', 'pur', 'pure', //
};

const String _bK1 = r'[ \u00a0\u202f]';

/// Un mot : lettres, avec trait d'union ou apostrophe interne.
final RegExp _motK1 = RegExp(r"\p{L}(?:[\p{L}'’-]*\p{L})?", unicode: true);

/// Le texte qui précède le nom se termine par l'un des trois contextes de la
/// spec (§ 4, tableau fermé), mots contigus, un seul blanc avant le nom.
final RegExp _contexteK1 = RegExp(
    "(?:^|[^\\p{L}\\p{N}'’-])(?:dossier${_bK1}de|à${_bK1}la${_bK1}demande${_bK1}de"
    '|entretien${_bK1}avec)$_bK1\$',
    unicode: true);

/// Dernier mot d'un contexte, repris par `main` en tête du nom (capitales).
final RegExp _teteDeContexteK1 = RegExp('^(?:de|avec)$_bK1');

/// Un nom de deux mots exactement, séparés par un seul blanc.
final RegExp _deuxMotsK1 =
    RegExp('^(${_motK1.pattern})$_bK1(${_motK1.pattern})\$', unicode: true);

/// N4 : le mot [mot] peut-il être ajouté à un nom ? Aucune liste ne retire un
/// masquage de `main` (N11) ; elles bornent seulement l'ajout.
bool _motAdmisK1(String mot) {
  final bas = mot.toLowerCase();
  final plie = _plieK1(bas);
  if (plie.length < 2) return false;
  if (_outilsK1.contains(plie) ||
      _dossierK1.contains(plie) ||
      _structureK1.contains(plie) ||
      _civilitesK1.contains(plie) ||
      _motsClesEtablissementK1.contains(plie) ||
      estMotNeutre(bas) ||
      estMotNeutre(plie) ||
      estVerbeConjugue(bas) ||
      estVerbeConjugue(plie) ||
      _adjectifsK1.contains(bas) ||
      _suffixeQualificatifK1.hasMatch(bas)) {
    return false;
  }
  return true;
}

/// N4 pour un mot composé : chaque partie, prise seule (trait d'union), passe ;
/// derrière une apostrophe, la partie qui précède n'est pas un mot outil
/// (« l'hôpital », « d'accueil »).
bool _partieAdmiseK1(String partie) => _motAdmisK1(partie);

bool _motComposeAdmisK1(String mot) {
  final parties = mot.split(RegExp(r"[-'’]"));
  if (parties.length == 1) return _motAdmisK1(mot);
  if (mot.contains("'") || mot.contains('’')) {
    final tete = _plieK1(parties.first.toLowerCase());
    if (_outilsK1.contains(tete)) return false;
  }
  return parties.every((p) => p.isNotEmpty && _motAdmisK1(p));
}

/// Règle K1 : derrière « dossier de », « à la demande de » ou « entretien
/// avec », un NOM déjà retenu de **deux mots** reçoit un troisième mot (ou une
/// particule et un mot : « nom prénom des nom »). Lit le résultat final, n'avance
/// aucun curseur (N2). Les bornes N4 à N6 sont appliquées ensuite par
/// [etendreNoms].
///
/// Casse : celle de `main` (texte sans majuscule ou sans minuscule). Le mot
/// ajouté a la casse du nom : un nom en capitales n'étend qu'un texte sans
/// minuscule, une valeur en minuscules qu'un mot en minuscules.
///
/// Hypothèse prudente (à vérifier par le mainteneur) : la particule + le mot qui
/// la suit comptent comme **un seul** élément de nom (la spec dit « au plus un
/// mot ajouté » et « nom + de / du / des + nom » ; les deux ne se lisent pas
/// ensemble sans cette hypothèse).
List<AjoutDeNom> regleK1(String texte, List<DetectedEntity> finales) {
  final sortie = <AjoutDeNom>[];
  final sansMinuscule = texte == texte.toUpperCase();
  for (var i = 0; i < finales.length; i++) {
    final e = finales[i];
    if (e.type != EntityType.nom) continue;
    final avant =
        texte.substring(e.start > 40 ? e.start - 40 : 0, e.start).toLowerCase();
    // En capitales, `main` retient le dernier mot du contexte avec le nom
    // (« DE JULIEN CALDEIER ») : il est alors retiré de la valeur lue ici.
    var nom = e.value;
    if (!_contexteK1.hasMatch(avant)) {
      final tete = _teteDeContexteK1.firstMatch(e.value.toLowerCase());
      if (tete == null || !_contexteK1.hasMatch('$avant${tete[0]}')) {
        continue;
      }
      nom = e.value.substring(tete.end);
    }
    final deux = _deuxMotsK1.firstMatch(nom);
    if (deux == null) continue;
    // « nom épouse » est le terrain de K2, pas de K1 (N10 : un contexte, une PR).
    if (_marqueursAutresContextesK1.contains(_plieK1(deux[2]!.toLowerCase()))) {
      continue;
    }
    final enMinuscules = nom == nom.toLowerCase();
    final enCapitales = nom == nom.toUpperCase() && sansMinuscule;
    if (!enMinuscules && !enCapitales) continue;
    bool memeCasse(String m) =>
        enMinuscules ? m == m.toLowerCase() : m == m.toUpperCase();

    final debut = e.end + 1;
    if (e.end >= texte.length || !_blanc(texte[e.end])) continue;
    final m1 = _motK1.matchAsPrefix(texte, debut);
    if (m1 == null || !memeCasse(m1[0]!)) continue;
    final bas1 = _plieK1(m1[0]!.toLowerCase());
    if (_particulesK1.contains(bas1)) {
      // Particule + mot : « des varsaot ». Le mot qui suit est lui aussi admis.
      if (m1.end >= texte.length || !_blanc(texte[m1.end])) continue;
      final m2 = _motK1.matchAsPrefix(texte, m1.end + 1);
      if (m2 == null || !memeCasse(m2[0]!) || !_motComposeAdmisK1(m2[0]!)) {
        continue;
      }
      sortie.add(AjoutDeNom(i, debut, m2.end));
      continue;
    }
    if (!_motComposeAdmisK1(m1[0]!)) continue;
    // N4 : un prénom connu suivi d'un mot ouvre une autre personne.
    if (frenchFirstNames.contains(bas1) &&
        m1.end < texte.length &&
        _blanc(texte[m1.end]) &&
        _motK1.matchAsPrefix(texte, m1.end + 1) != null) {
      continue;
    }
    sortie.add(AjoutDeNom(i, debut, m1.end));
  }
  return sortie;
}
