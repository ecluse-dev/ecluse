import 'dart:async';

import 'drapeaux.dart';
import 'heuristics/etablissement_keywords.dart';
import 'heuristics/tableau_csv.dart';

/// Fins de ligne à neutraliser à l'intérieur d'un nom d'établissement ou
/// d'un nom de commune (P2-173).
///
/// **Pourquoi.** Un traitement de texte ou l'extraction d'un PDF coupent une
/// ligne à l'espace : « Centre⏎Hospitalier de Dole », « CH⏎de Vesoul »,
/// « 70180 DAMPIERRE SUR⏎SALON ». Les détecteurs d'établissement et d'adresse
/// s'arrêtent volontairement au saut de ligne (deux lignes sans rapport ne
/// doivent pas fusionner), donc la suite du nom partait en clair : sur le
/// corpus flou réaliste recoupé, 44 établissements à 90 colonnes et la fin de
/// 13 communes à 60 colonnes (`bench/ETAT.md`, « mise en page »).
///
/// **Comment.** Comme pour un identifiant coupé (`_coupuresDeLigne`), la fin
/// de ligne n'est remplacée par une espace que dans la **vue de détection** :
/// le texte n'est jamais réécrit, et ce sont toujours les détecteurs, avec
/// leurs propres garde-fous, qui décident. Ici on ne dit que « ces deux
/// lignes se lisent d'un trait ».
///
/// **Quand.** Seulement là où le nom continue visiblement :
///
/// 1. la ligne finit par un mot de liaison derrière un mot-clé
///    d'établissement (« CH de⏎Vesoul », « IME La⏎Source ») ou derrière un
///    code postal et le début d'une commune (« 70180 DAMPIERRE SUR⏎SALON ») :
///    une ligne ne s'arrête pas sur « de » ou « SUR » ;
/// 2. la ligne finit par le mot-clé ou par le début du nom, et la suivante
///    commence par un mot de liaison **en minuscules** suivi d'un nom propre
///    (« CH⏎de Vesoul ») : une phrase ne commence pas par une minuscule ;
/// 3. la ligne finit par le mot-clé ou par le début du nom, et la suivante
///    commence par un nom propre qui n'ouvre pas une phrase (« EHPAD⏎Les
///    Tilleuls », « Centre⏎Hospitalier de Dole »). C'est le cas ambigu : un
///    pronom, un déterminant, une civilité, une étiquette (« Contact : ») ou
///    un article suivi d'une minuscule (« Les résidents ») ne sont pas
///    recollés ;
/// 4. la coupure tombe dans un mot-clé de plusieurs mots (« centre⏎
///    hospitalier », « Maison de⏎retraite »).
///
/// **Adresses** (P2-921, règle V1 + C1 de `agent/specs/P2-880.md`) :
///
/// 5. la ligne finit par un numéro et un type de voie, mot de liaison
///    facultatif (« 12 rue⏎des Lilas », « 3 avenue de la⏎Gare ») ;
/// 6. la ligne porte une voie numérotée, finit par le code postal, et la
///    suivante commence par une majuscule (« 12 rue des Lilas 25000⏎
///    Besançon »). Sans voie numérotée sur la ligne, rien n'est recollé : une
///    liste de codes postaux reste une liste.
///
/// Jamais à travers une ligne vide, et au plus deux fins de ligne de suite
/// (un nom sur trois lignes) : au-delà, on ne recolle plus.
///
/// **Reste** (écrit dans `LIMITES.md` § 5.2) : le cas 3 peut recoller un nom
/// propre qui ouvrait en réalité une phrase sans ponctuation avant
/// (« …à l'EHPAD⏎Bellevue est fermée ») : sur-masquage, jamais une fuite. Un
/// nom de commune coupé ailleurs que derrière un mot de liaison (« SAINT
/// GERMAIN⏎LAVAL ») n'est pas recollé : rien ne le distingue de la ligne
/// suivante.
///
/// Rend les intervalles `(début, fin)` à remplacer par une seule espace
/// (blancs horizontaux autour de la fin de ligne compris), dans l'ordre du
/// texte. Coût linéaire : chaque fin de ligne n'examine qu'une fenêtre bornée
/// de part et d'autre.
List<(int, int)> coupuresDeNom(String vue) {
  final resultat = <(int, int)>[];
  var i = vue.indexOf('\n');
  if (i < 0) return resultat;
  // Début du contexte « avant » : la ligne courante, ou une ligne précédente
  // déjà recollée à celle-ci (au plus deux fins de ligne de suite).
  var debutContexte = 0;
  var recolleesDeSuite = 0;
  while (i >= 0) {
    var s = i;
    if (s > 0 && vue.codeUnitAt(s - 1) == 0x0D) s--;
    while (s > 0 && _blanc(vue.codeUnitAt(s - 1))) {
      s--;
    }
    var e = i + 1;
    while (e < vue.length && _blanc(vue.codeUnitAt(e))) {
      e++;
    }
    final suivante = vue.indexOf('\n', e);
    var recolle = false;
    final ligneVide = s <= debutContexte ||
        e >= vue.length ||
        vue.codeUnitAt(e) == 0x0A ||
        vue.codeUnitAt(e) == 0x0D;
    if (!ligneVide && recolleesDeSuite < 2) {
      final debut = s - debutContexte > _fenetre ? s - _fenetre : debutContexte;
      var avant = vue.substring(debut, s);
      if (recolleesDeSuite > 0) avant = avant.replaceAll(_finDeLigne, ' ');
      final finApres = suivante < 0 ? vue.length : suivante;
      final apres =
          vue.substring(e, finApres - e > _fenetre ? e + _fenetre : finApres);
      recolle =
          _seRecollent(avant, apres) && !_ouvreUnTitreDeReunion(avant, vue, e);
    }
    if (recolle) {
      resultat.add((s, e));
      recolleesDeSuite++;
    } else {
      recolleesDeSuite = 0;
      debutContexte = i + 1;
    }
    i = suivante;
  }
  return resultat;
}

/// P2-1864 : vrai si la ligne qui commence en [debut] titre une réunion et non
/// la suite du nom d'établissement déjà présent dans [avant]. Règle qui
/// DÉMASQUE, donc étroite (sonde de #2574) : « Réunion », « Séance »,
/// « Synthèse » ou « Tenue » suivi de « du » ou « de » **puis** d'un chiffre,
/// d'un jour ou d'un mois en minuscules ; ou seul sur sa ligne avec rien dessous. « Réunion
/// de Zorvor » et « Réunion⏎Zorvor » restent recollés.
bool _ouvreUnTitreDeReunion(String avant, String vue, int debut) =>
    _titreDeReunion.matchAsPrefix(vue, debut) != null &&
    _etablissementNomme.hasMatch(avant) &&
    !_etablissementPuisLiaison.hasMatch(avant);

/// Un mot-clé d'établissement **suivi** d'au moins un mot du nom, en fin de
/// ligne.
final RegExp _etablissementNomme =
    RegExp('$_debutDeMot(?:$_motsCles)(?:[ \\t]+$_segment)+\$');

/// Jours et mois **en minuscules seulement** : « de Juin » ou « DE JUIN »
/// peuvent porter un patronyme, et une ligne tout en capitales est avalée
/// entière par l'établissement (seconde sonde de #2574).
const String _jourOuMois = '(?:lundi|mardi|mercredi|jeudi|vendredi|samedi|'
    'dimanche|janvier|février|mars|avril|mai|juin|juillet|août|septembre|'
    'octobre|novembre|décembre)';

/// Titre en casse de titre seulement, sur une ligne sans mot en capitales :
/// une telle ligne est avalée entière par l'établissement, nom compris.
final RegExp _titreDeReunion = RegExp('(?![^\\r\\n]*[A-ZÀ-ÖØ-Þ]{2})'
    '(?:Réunion|Séance|Synthèse|Tenue)'
    '(?:$_h+(?:du|de)$_h+(?:\\d|$_jourOuMois(?![\\wÀ-ÿ]))'
    '|[ \\t]*(?=(?:\\r?\\n[ \\t]*(?:\\r?\\n|\$))|\$))');

/// Longueur maximale examinée de part et d'autre d'une fin de ligne : un nom
/// d'établissement ou une adresse tiennent largement dedans, et le coût reste
/// linéaire sur une ligne très longue.
const int _fenetre = 160;

bool _blanc(int c) => c == 0x20 || c == 0x09;

/// Début de mot : la lettre qui précède n'est ni un caractère de mot ni une
/// lettre accentuée. `\\b` ne connaît pas les lettres accentuées : « CH » était
/// trouvé au milieu de « BUËCH » (P2-207).
const String _debutDeMot = '(?<![\\wÀ-ÿ])';

final RegExp _finDeLigne = RegExp(r'[ \t]*\r?\n[ \t]*');

/// P2-921, reprise (décision 258) : recoller une adresse change ce que lisent
/// les autres règles (une ligne « en minuscules » ne l'est plus, un nom masqué
/// ressortait en clair). Les règles d'adresse sont donc additives sur le
/// RÉSULTAT FINAL : si elles ont changé la vue, la façade relit le texte sans
/// elles et unit les deux lectures.
class TemoinAdressesRecollees {
  bool appliquee = false;
}

final Object _cleTemoinAdresses = Object();
final Object _cleSansAdresses = Object();

/// Exécute [corps] avec un témoin des recollements d'adresse.
Future<T> avecTemoinAdresses<T>(
        TemoinAdressesRecollees t, Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {_cleTemoinAdresses: t});

/// Exécute [corps] sans les règles d'adresse (lecture d'avant P2-921).
Future<T> sansRecollementDAdresses<T>(Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {_cleSansAdresses: true});

bool _seRecollent(String avant, String apres) {
  if (drapeau(_cleSansAdresses) == true) {
    return _seRecollentSansAdresses(avant, apres);
  }
  final recolle = _seRecollentAvecAdresses(avant, apres);
  // La comparaison s'arrête au premier écart : jusque-là, les deux lectures
  // parcourent les lignes à l'identique.
  signale<TemoinAdressesRecollees>(_cleTemoinAdresses, (t) {
    if (!t.appliquee && recolle != _seRecollentSansAdresses(avant, apres)) {
      t.appliquee = true;
    }
  });
  return recolle;
}

bool _seRecollentSansAdresses(String avant, String apres) =>
    (_finCommune.hasMatch(avant) && _debutMotCommune.hasMatch(apres)) ||
    _recollentNom(avant, apres);

bool _seRecollentAvecAdresses(String avant, String apres) {
  if (_adresseAutreSurLaSuite(avant, apres)) return _recollentNom(avant, apres);
  // Cas 5 : voie numérotée coupée après le type de voie ou la liaison.
  final voie = _finVoieNumerotee.firstMatch(avant);
  if (voie != null &&
      !_etiquette.hasMatch(apres) &&
      !(_finVoieNomCommun.hasMatch(voie.group(0)!) &&
          !_suiteDeVoie.hasMatch(apres))) {
    return true;
  }
  // Cas 6 : code postal coupé de sa commune, voie numérotée sur la ligne.
  if (_voiePuisCodePostal.hasMatch(avant) &&
      _debutMotCommune.hasMatch(apres) &&
      !_etiquette.hasMatch(apres)) {
    return true;
  }
  return _seRecollentSansAdresses(avant, apres);
}

/// La suite porte sa propre voie numérotée, ou la ligne coupée commence par un
/// établissement : recoller ferait lire une seule adresse là où il y en a deux,
/// et la seconde repartirait en clair. Les règles d'adresse s'abstiennent.
bool _adresseAutreSurLaSuite(String avant, String apres) =>
    _uneVoieNumerotee.hasMatch(apres) || _motCleDansLaLigne.hasMatch(avant);

bool _recollentNom(String avant, String apres) {
  for (final sep in const [';', '\t', '|']) {
    if (ouvreUneLigneDeSaisie(apres, 0, sep) ||
        sontDeuxRangs(avant, apres, sep)) {
      return false;
    }
  }
  // Cas 4 : coupure dans un mot-clé de plusieurs mots.
  for (final (debut, suite) in _motsClesCoupes) {
    if (debut.hasMatch(avant) && suite.hasMatch(apres)) return true;
  }
  // Cas 1 : mot de liaison en fin de ligne, derrière un mot-clé.
  if (_etablissementPuisLiaison.hasMatch(avant)) {
    return _debutMot.hasMatch(apres);
  }
  if (!_etablissementEnFinDeLigne.hasMatch(avant)) return false;
  // Cas 2 : la ligne suivante commence par une liaison en minuscules.
  if (_liaisonPuisMot.hasMatch(apres)) return true;
  // Cas 3 : nom propre en tête de ligne, s'il n'ouvre pas une phrase.
  final mot = _premierMot.firstMatch(apres);
  if (mot == null) return false;
  if (_etiquette.hasMatch(apres)) return false;
  final premier = mot.group(0)!;
  if (_articles.contains(premier)) return _articlePuisNomPropre.hasMatch(apres);
  // En capitales (« MERCI DE VOTRE RETOUR »), la liste des débuts de phrase,
  // écrite en casse de titre, se lit aussi en casse de titre (P2-207) : sans
  // quoi toute la ligne suivante passait pour la suite du nom. Les mots de
  // liaison (« DE », « DES », « SUR ») restent la suite d'un nom, comme avant.
  final titre = _casseDeTitre(premier);
  if (titre != premier && _liaisonsEnCapitales.contains(premier)) return true;
  return !(_ouvreUnePhrase.contains(premier) ||
      _ouvreUnePhrase.contains(titre));
}

/// « MERCI » → « Merci » ; un mot qui n'est pas tout en capitales (ou d'une
/// seule lettre) est rendu tel quel.
String _casseDeTitre(String mot) => mot.length > 1 && mot == mot.toUpperCase()
    ? mot[0] + mot.substring(1).toLowerCase()
    : mot;

/// Débuts de ligne en capitales qui prolongent un nom d'établissement, même si
/// leur forme en casse de titre figure dans [_ouvreUnePhrase].
const Set<String> _liaisonsEnCapitales = {
  'DE',
  'DU',
  'DES',
  'AU',
  'AUX',
  'EN',
  'SUR',
  'SOUS',
};

// --- Établissement ---------------------------------------------------------
// Mêmes briques que `EtablissementDetector` (mot-clé, connecteur, mot en
// casse de titre), pour ne recoller que ce que le détecteur saura lire.

const String _connecteur = '(?:de|du|des|le|la|les|sur|en|aux|au)';
const String _mot = "[A-ZÀ-ÖØ-ÞŒ][\\wÀ-ÿ'’\\-]*";
const String _segment = "(?:(?:$_connecteur[ \\t]+|[dl]['’]))?$_mot";

String _alternative(Iterable<String> motsCles) =>
    (motsCles.toList()..sort((a, b) => b.length.compareTo(a.length)))
        .map((k) => k.split(' ').map(RegExp.escape).join('[ \\t]+'))
        .join('|');

final String _motsCles = _alternative(
    [...etablissementKeywords, ...etablissementKeywordsMinuscules]);

/// « … CH », « … Centre Hospitalier », « … Résidence Les » en fin de ligne.
final RegExp _etablissementEnFinDeLigne =
    RegExp('$_debutDeMot(?:$_motsCles)(?:[ \\t]+$_segment)*\$');

/// « … CH de », « … IME La », « … MAS des » en fin de ligne : la ligne finit
/// par un mot de liaison, en minuscules ou en article capitalisé.
final RegExp _etablissementPuisLiaison = RegExp(
    '$_debutDeMot(?:$_motsCles)(?:[ \\t]+$_segment)*[ \\t]+(?:$_connecteur|Le|La|Les)\$');

final RegExp _debutMot = RegExp('^$_mot');
final RegExp _liaisonPuisMot = RegExp("^(?:$_connecteur[ \\t]+|[dl]['’])$_mot");
final RegExp _premierMot = RegExp('^[A-ZÀ-ÖØ-ÞŒ][\\wÀ-ÿ\\-]*');
final RegExp _articlePuisNomPropre = RegExp('^(?:Le|La|Les)[ \\t]+$_mot');

/// « Contact : », « Tél. : » : une étiquette de champ en tête de ligne n'est
/// pas la suite d'un nom.
final RegExp _etiquette = RegExp("^[A-ZÀ-ÖØ-ÞŒ][\\wÀ-ÿ'’. \\-]{0,30}:");

const Set<String> _articles = {'Le', 'La', 'Les'};

/// Mots qui, en tête de ligne après un mot-clé, ouvrent une phrase ou
/// annoncent une personne : jamais la suite du nom de l'établissement. Liste
/// fermée, sensible à la casse (un établissement « Résidence Notre-Dame » se
/// recolle : « Notre-Dame » n'est pas « Notre »).
const Set<String> _ouvreUnePhrase = {
  // Pronoms et déterminants.
  'Il', 'Elle', 'Ils', 'Elles', 'On', 'Nous', 'Vous', 'Je', 'Tu', 'Ce', 'Cet',
  'Cette', 'Ces', 'Un', 'Une', 'Des', 'Du', 'De', 'Au', 'Aux', 'Son', 'Sa',
  'Ses', 'Mon', 'Ma', 'Mes', 'Notre', 'Votre', 'Nos', 'Vos', 'Leur', 'Leurs',
  'Aucun', 'Aucune', 'Chaque', 'Tout', 'Tous', 'Toute', 'Toutes', 'Plusieurs',
  // Conjonctions, prépositions, adverbes de début de phrase.
  'Et', 'Ou', 'Mais', 'Donc', 'Or', 'Ni', 'Car', 'Si', 'En', 'Pour', 'Par',
  'Avec', 'Sans', 'Dans', 'Sur', 'Sous', 'Chez', 'Vers', 'Depuis', 'Pendant',
  'Après', 'Avant', 'Selon', 'Suite', 'Lors', 'Quand', 'Comme', 'Que', 'Qui',
  'Pas', 'Ne', 'Puis', 'Ensuite', 'Enfin', 'Ainsi', 'Aussi', 'Alors', 'Merci',
  'Bonjour', 'Bonsoir', 'Cordialement', 'Salutations',
  // Civilités et titres : un nom de personne, détecté à part.
  'Madame', 'Monsieur', 'Mademoiselle', 'Mme', 'Mlle', 'Mmes', 'MM', 'Mr',
  'M', 'Dr', 'Dre', 'Docteur', 'Docteure', 'Pr', 'Professeur', 'Professeure',
  'Me', 'Maître',
};

/// Mots-clés de plusieurs mots, à chaque espace : (fin de ligne, début de la
/// ligne suivante). La suite doit être suivie d'un nom, comme l'exige le
/// détecteur. « Centre⏎Hospitalier » relève du cas 3 (« Centre » est un
/// mot-clé à lui seul) ; « centre⏎hospitalier » et « Maison de⏎retraite »
/// n'y entrent pas, d'où cette table.
final List<(RegExp, RegExp)> _motsClesCoupes = [
  for (final motCle in {
    ...etablissementKeywords,
    ...etablissementKeywordsMinuscules
  })
    for (var k = motCle.indexOf(' '); k >= 0; k = motCle.indexOf(' ', k + 1))
      (
        RegExp(
            '$_debutDeMot${RegExp.escape(motCle.substring(0, k)).replaceAll(' ', '[ \\t]+')}\$'),
        RegExp(
            '^${RegExp.escape(motCle.substring(k + 1)).replaceAll(' ', '[ \\t]+')}'
            '[ \\t]+$_segment'),
      ),
];

// --- Commune ---------------------------------------------------------------

const String _h = '[ \\t\\u00A0\\u202F]';
const String _motCommune = "[A-ZÀ-ÖØ-Þ][\\wÀ-ÖØ-Þà-öø-ÿ'’-]*";

/// Mots qui lient les parties d'un nom de commune, dans les trois casses où
/// on les écrit (« sur », « Sur », « SUR »). Une ligne qui finit par l'un
/// d'eux derrière un code postal n'est pas finie.
final String _liaisonsCommune = [
  for (final l in const [
    'sur',
    'sous',
    'les',
    'le',
    'la',
    'de',
    'du',
    'des',
    'en',
    'aux',
    'au',
    'lès',
    'lez',
    'saint',
    'sainte',
    'st',
    'ste',
  ]) ...[l, l.toUpperCase(), l[0].toUpperCase() + l.substring(1)],
].join('|');

/// « 70180 DAMPIERRE SUR », « 25000 SAINT », « 70160 Port sur » en fin de
/// ligne : code postal, au plus deux mots de commune, un mot de liaison.
final RegExp _finCommune = RegExp('(?<!\\d)\\d{5}$_h+'
    '(?:$_motCommune[ \\u00A0\\u202F-]){0,2}(?:$_liaisonsCommune)\$');

final RegExp _debutMotCommune = RegExp('^$_motCommune');

// --- Adresse ---------------------------------------------------------------

/// Types de voie de la règle V1 + C1 (liste de la spec P2-880), première
/// lettre ou mot entier en capitales admis.
final String _typesDeVoieCoupes = [
  for (final v in const [
    'rue', 'avenue', 'boulevard', 'impasse', 'chemin', 'allée', 'place', //
    'route', 'cours', 'quai', 'square', 'lotissement', 'faubourg', //
    'passage', 'sentier', 'av.', 'bd',
  ]) ...[v, v.toUpperCase(), v[0].toUpperCase() + v.substring(1)],
].map(RegExp.escape).join('|');

/// « 12 », « 12 bis, » puis le type de voie. Le numéro n'est pas la fin d'un
/// nombre plus long (un code postal, une référence).
final String _voieNumerotee = '(?<![\\w/.,-])\\d{1,4}'
    '(?:$_h?(?:bis|ter|quater|BIS|TER|QUATER))?,?$_h+'
    '(?:$_typesDeVoieCoupes)(?![\\wÀ-ÿ])';

final RegExp _finVoieNumerotee = RegExp('$_voieNumerotee'
    '(?:$_h+(?:(?:de|DE)$_h+(?:la|LA)|(?:de|DE)$_h+[lL][\'’]|des|du|de|d[\'’]|'
    'la|les|le|aux|au|DES|DU|DE|D[\'’]|LA|LES|LE|AUX|AU))?\$');

/// « 3 cours », « 2 passage », « 4 place », « 1 route » : un nombre suivi d'un
/// nom commun, pas forcément une voie. Sans mot de liaison en fin de ligne, la
/// suite doit alors se lire comme un nom de voie ([_suiteDeVoie]).
final RegExp _finVoieNomCommun =
    RegExp('(?:cours|passage|place|route)\$', caseSensitive: false);

/// Début de ligne qui prolonge visiblement une voie : une liaison, ou un code
/// postal sur la ligne.
final RegExp _suiteDeVoie = RegExp(
    '^(?:(?:de|du|des|la|les|le|aux|au)$_h|d[\'’])|(?<!\\d)\\d{5}(?!\\d)',
    caseSensitive: false);

final RegExp _uneVoieNumerotee = RegExp(_voieNumerotee);

final RegExp _motCleDansLaLigne =
    RegExp('$_debutDeMot(?:$_motsCles)(?![\\wÀ-ÿ])');

final RegExp _voiePuisCodePostal = RegExp('$_voieNumerotee.*(?<!\\d)\\d{5}\$');
