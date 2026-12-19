/// Tableau CSV à en-tête (P2-61) : les colonnes « Nom », « Prénom »… de
/// l'en-tête désignent des personnes, quelle que soit la valeur des cellules.
///
/// Fonction pure sur le texte : elle ne réécrit rien, elle renvoie des
/// intervalles du texte d'origine. Un tableau reconnu mais incohérent (ligne qui
/// n'a pas le nombre de colonnes de l'en-tête, guillemet non fermé) est refusé
/// par [TableauAmbiguException] : lire de travers un tableau de noms et rendre
/// « rien à masquer » serait un échec silencieux.
library;

import 'mots_neutres.dart';
import 'name_detector.dart';
import 'noms_communs_sujet.dart';

/// Levée quand un tableau à en-tête de noms est ambigu. Le message donne la
/// ligne et le motif, jamais le contenu d'une cellule.
final class TableauAmbiguException implements Exception {
  const TableauAmbiguException(this.ligne, this.motif);

  /// Numéro de la ligne fautive (à partir de 1).
  final int ligne;

  /// Motif du refus.
  final String motif;

  @override
  String toString() => 'TableauAmbiguException : ligne $ligne : $motif ; '
      'envoi refusé (tableau de noms ambigu).';
}

/// Intervalle `[start, end)` d'une cellule de nom dans le texte d'origine.
typedef CelluleNom = ({int start, int end});

/// Séparateurs essayés ; la chaîne `\u001E\u001F` regroupe les deux séparateurs de
/// cellules d'un tableau HTML (P2-63).
const _separateurs = [';', '\t', '|', ',', '\u001E\u001F'];

const _colonnesDeNoms = {
  'nom', 'prenom', 'prenoms', 'nomdenaissance', 'nomdusage', 'nomdefamille',
  'nompatient', 'nomdupatient', 'nomnaissance', 'nomusage', 'nomepouse',
  'lastname', 'firstname', 'surname', 'familyname', 'givenname', 'nomprenom', //
};

/// Colonnes de date de naissance (P2-78), en forme normalisée : « Date de
/// naissance », « Naissance », « Né(e) le », « DDN », « DN », « DOB »…
const _colonnesDeNaissance = {
  'datedenaissance', 'naissance', 'nele', 'neele', 'ddn', 'dn', 'dob',
  'datenaissance', 'datenaiss', 'datenais', 'dateofbirth', 'birthdate', //
};

const _sansValeur = {
  'null', 'none', 'nan', 'inconnu', 'inconnue', 'vide', 'na', 'nc', 'nr', //
};

const _accents = {
  'à': 'a', 'â': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
  'î': 'i', 'ï': 'i', 'ô': 'o', 'ö': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', //
  'ç': 'c', //
};

String _normalise(String s) {
  final sb = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final m = _accents[c] ?? c;
    if (RegExp(r'^[a-z]$').hasMatch(m)) sb.write(m);
  }
  return sb.toString();
}

/// Découpe une ligne `[debut, fin)` en cellules, en respectant les guillemets
/// doublés. Renvoie `null` si un guillemet reste ouvert.
List<CelluleNom>? _cellules(String text, int debut, int fin, String sep) {
  final cellules = <CelluleNom>[];
  var depart = debut;
  var entre = false;
  for (var i = debut; i < fin; i++) {
    final c = text[i];
    if (c == '"') {
      entre = !entre;
    } else if (!entre && sep.contains(c)) {
      cellules.add((start: depart, end: i));
      depart = i + 1;
    }
  }
  if (entre) return null;
  cellules.add((start: depart, end: fin));
  return cellules;
}

/// Rogne les blancs et les guillemets d'une cellule.
CelluleNom _interieur(String text, CelluleNom c) {
  var s = c.start;
  var e = c.end;
  while (s < e && (text[s] == ' ' || text[s] == '\t')) {
    s++;
  }
  while (e > s && (text[e - 1] == ' ' || text[e - 1] == '\t')) {
    e--;
  }
  if (e - s >= 2 && text[s] == '"' && text[e - 1] == '"') {
    s++;
    e--;
  }
  return (start: s, end: e);
}

/// Cellules de noms de tous les tableaux à en-tête de [text].
List<CelluleNom> cellulesDeNoms(String text) =>
    _cellulesDeColonnes(text, _colonnesDeNoms.contains, filtrerNoms: true);

/// Cellules des colonnes de date de naissance de tous les tableaux à en-tête de
/// [text] (P2-78) : le contexte de naissance est l'en-tête de la colonne.
List<CelluleNom> cellulesDeNaissance(String text) => _cellulesDeColonnes(
      text,
      _colonnesDeNaissance.contains,
      filtrerNoms: false,
    );

/// Découpe en lignes sans copier le texte.
List<CelluleNom> _lignes(String text) {
  final lignes = <CelluleNom>[];
  var debut = 0;
  while (debut <= text.length) {
    var fin = text.indexOf('\n', debut);
    if (fin == -1) fin = text.length;
    var e = fin;
    if (e > debut && text[e - 1] == '\r') e--;
    lignes.add((start: debut, end: e));
    debut = fin + 1;
  }
  return lignes;
}

List<CelluleNom> _cellulesDeColonnes(
  String text,
  bool Function(String) estColonne, {
  required bool filtrerNoms,
}) {
  final lignes = _lignes(text);
  final sortie = <CelluleNom>[];
  var i = 0;
  while (i < lignes.length) {
    final entete = _entete(text, lignes[i], estColonne);
    if (entete == null || i + 1 >= lignes.length) {
      i++;
      continue;
    }
    final (sep, colonnes, nbColonnes) = entete;
    // Première ligne de données : elle doit avoir la forme de l'en-tête, sinon
    // ce n'est pas un tableau (phrase qui commence par « Nom, prénom… ») ; un
    // nom resté en clair est alors refusé par [refuseTableauIrregulier].
    final premiere =
        _cellules(text, lignes[i + 1].start, lignes[i + 1].end, sep);
    if (premiere == null || premiere.length != nbColonnes) {
      // Tableau HTML (séparateurs U+001E/U+001F posés par la vue de détection) :
      // la structure est certaine, une ligne de largeur différente (cellule
      // fusionnée, colonne manquante) est un refus, non un texte ordinaire.
      final html = sep.contains('\u001F');
      if (html && premiere != null && premiere.length > 1) {
        throw TableauAmbiguException(
          i + 2,
          '${premiere.length} colonnes au lieu de $nbColonnes',
        );
      }
      i++;
      continue;
    }
    var j = i + 1;
    for (; j < lignes.length; j++) {
      final l = lignes[j];
      if (l.start == l.end) break; // ligne vide : fin du tableau
      final cells = _cellules(text, l.start, l.end, sep);
      if (cells == null) {
        throw TableauAmbiguException(j + 1, 'guillemet non fermé');
      }
      if (cells.length != nbColonnes) {
        // Une ligne sans séparateur est du texte qui suit le tableau.
        if (cells.length == 1) break;
        throw TableauAmbiguException(
          j + 1,
          '${cells.length} colonnes au lieu de $nbColonnes',
        );
      }
      for (final k in colonnes) {
        final c = _interieur(text, cells[k]);
        if (c.end <= c.start) continue;
        final valeur = text.substring(c.start, c.end);
        final n = _normalise(valeur);
        if (filtrerNoms) {
          if (n.isEmpty ||
              _sansValeur.contains(n) ||
              _colonnesDeNoms.contains(n)) {
            continue;
          }
        } else if (valeur.trim().isEmpty) {
          continue;
        }
        if (valeur.length > 60) continue;
        sortie.add(c);
      }
    }
    i = j;
  }
  return sortie;
}

/// Refuse un tableau dont la première ligne de données n'a pas la largeur de
/// l'en-tête, s'il laisse un nom ou une date de naissance en clair (P2-754).
///
/// Un tel tableau n'est pas lu par [cellulesDeNoms] : ses noms partiraient sans
/// un mot (règle 4). Mais un refus bloque tout le document : il n'est justifié
/// que par une valeur qui resterait en clair. D'où un contrôle fait **après** la
/// détection (décision 185) : [masquer] rend [text] avec les caractères déjà
/// masqués remplacés par des espaces ([marqueNom] pour un nom, [marqueNaissance]
/// pour une date de naissance), à longueur égale. Il n'est appelé que si un
/// tableau irrégulier existe.
void refuseTableauIrregulier(String text, String Function() masquer) {
  final lignes = _lignes(text);
  String? reste;
  var i = 0;
  while (i + 1 < lignes.length) {
    final entete = _entete(text, lignes[i], _estColonneDePersonne);
    if (entete == null) {
      i++;
      continue;
    }
    final (sep, _, nbColonnes) = entete;
    List<CelluleNom>? ligne(int j) =>
        _cellules(text, lignes[j].start, lignes[j].end, sep);
    final premiere = ligne(i + 1);
    if (premiere != null && premiere.length == nbColonnes) {
      // Tableau régulier : lu et contrôlé par [_cellulesDeColonnes].
      i++;
      while (i < lignes.length && ligne(i)?.length == nbColonnes) {
        i++;
      }
      continue;
    }
    if ((premiere == null || premiere.length > 1) &&
        _enteteCertain(text, lignes[i], sep) &&
        _valeurEnClair(
            text, reste ??= _sansJetons(masquer()), lignes, i, sep)) {
      throw TableauAmbiguException(
        i + 2,
        premiere == null
            ? 'guillemet non fermé'
            : '${premiere.length} colonnes au lieu de $nbColonnes',
      );
    }
    i++;
  }
}

/// Caractères (usage privé) qui remplacent, dans la copie rendue par `masquer`,
/// un nom et une date de naissance masqués.
const marqueNom = 0xE000;
const marqueNaissance = 0xE001;
final _marqueNom = String.fromCharCode(marqueNom);
final _marqueNaissance = String.fromCharCode(marqueNaissance);

/// Jeton déjà présent dans le texte soumis : il ne laisse rien en clair.
final _jeton = RegExp(r'\[([A-Z_]+)_\d+(?:\.\d+)?\]', caseSensitive: false);

String _sansJetons(String reste) => reste.replaceAllMapped(
    _jeton,
    (m) =>
        (m[1]!.toUpperCase() == 'NOM' ? _marqueNom : ' ') * (m.end - m.start));

bool _estColonneDePersonne(String n) =>
    _colonnesDeNoms.contains(n) || _colonnesDeNaissance.contains(n);

/// Vrai si [sep] est, sur cette ligne, celui d'une phrase : virgule ou
/// point-virgule suivi d'une espace.
bool _separateurDeProse(String text, CelluleNom ligne, String sep) =>
    (sep == ',' || sep == ';') &&
    text.substring(ligne.start, ligne.end).contains('$sep ');

/// Vrai si [ligne], déjà reconnue comme en-tête, ne peut guère être une phrase :
/// la largeur de la ligne suivante ne le confirme pas, il faut un autre indice.
///
/// Une cellule qui porte une date (« né le 12/03/1938 ») n'est pas un libellé :
/// [_normalise] en retire les chiffres. Avec un séparateur de phrase, une
/// énumération coupée (« Merci de rappeler ses nom, prénom,⏎ ») n'est pas un
/// en-tête, et la virgule (« …, né le⏎ ») demande deux libellés de personne.
/// En HTML (séparateurs posés par la vue de détection), la structure suffit.
bool _enteteCertain(String text, CelluleNom ligne, String sep) {
  if (sep.contains('\u001F')) return true;
  final prose = _separateurDeProse(text, ligne, sep);
  if (prose && text.substring(ligne.start, ligne.end).trim().endsWith(sep)) {
    return false;
  }
  var libelles = 0;
  for (final cellule in _cellules(text, ligne.start, ligne.end, sep)!) {
    final c = _interieur(text, cellule);
    final brut = text.substring(c.start, c.end);
    if (prose && _debutDEnumeration.hasMatch(brut)) return false;
    if (brut.contains(_deuxChiffres)) continue;
    if (_estColonneDePersonne(_normalise(brut))) libelles++;
  }
  return libelles >= (prose && sep == ',' ? 2 : 1);
}

/// Deux chiffres de suite : une date ou une valeur, pas « Nom 1 ».
final _deuxChiffres = RegExp(r'\d{2}');

/// Cellule de phrase, jamais de libellé : « Il manque : nom », « À joindre »,
/// « Le bracelet porte nom », « Merci de rappeler ses nom », « motif. Elle ».
final _debutDEnumeration = RegExp(
  r'^(?:le|la|les|un|une|des|à|il|elle|merci)\s'
  r'|\s(?:ses|son|sa|leurs?|vos|votre)\s'
  r'|:\s*\S|\p{L}{4}\.(?:\s|$)',
  caseSensitive: false,
  unicode: true,
);

/// Vrai si le tableau irrégulier d'en-tête `lignes[i]` laisse une valeur de
/// personne en clair dans [reste].
///
/// La ligne n'ayant pas la largeur de l'en-tête, on ignore quelle cellule manque
/// ou est en trop : la valeur d'une colonne est cherchée à toutes les places
/// possibles. Les lignes suivantes, jusqu'à la fin du tableau, ne sont pas lues
/// non plus : elles comptent aussi.
bool _valeurEnClair(
  String text,
  String reste,
  List<CelluleNom> lignes,
  int i,
  String sep,
) {
  final prose = _separateurDeProse(text, lignes[i], sep);
  final tete = _cellules(text, lignes[i].start, lignes[i].end, sep)!;
  bool libelle(CelluleNom c) => _estLibelle(text.substring(c.start, c.end));
  bool enClair(String colonne, CelluleNom c) {
    final valeur = reste.substring(c.start, c.end);
    return _colonnesDeNoms.contains(colonne)
        ? _nomPossible(valeur, prose)
        : _datePossible.hasMatch(valeur);
  }

  final colonnes = <(int, String)>[];
  for (var k = 0; k < tete.length; k++) {
    final n = _normalise(text.substring(tete[k].start, tete[k].end));
    if (_estColonneDePersonne(n)) colonnes.add((k, n));
  }
  // Cellule dont le contenu, hors titre, est entièrement masqué.
  bool masquee(CelluleNom c) {
    final brut = text.substring(c.start, c.end);
    final mots = _mots(brut);
    return _lettreOuChiffre.hasMatch(brut) &&
        (mots.isEmpty || _jeton.hasMatch(brut) || !mots.every(_motOrdinaire)) &&
        !_lettreOuChiffre
            .hasMatch(reste.substring(c.start, c.end).replaceAll(_titre, ''));
  }

  // Fiche à étiquettes (« Nom⇥Quenelle⏎Adresse⇥12 rue Basse⇥Vesoul ») et non
  // tableau : chaque valeur est à droite de son étiquette. Une étiquette
  // inconnue (« Situation familiale ») se reconnaît à sa forme, quand la
  // première ligne porte déjà une valeur masquée.
  final premiere =
      _cellules(text, lignes[i + 1].start, lignes[i + 1].end, sep) ?? const [];
  final aDroite = [
    for (final (k, _) in colonnes)
      if (k + 1 < tete.length) tete[k + 1],
  ];
  if (premiere.isNotEmpty &&
      aDroite.isNotEmpty &&
      aDroite.every((c) => !libelle(c) || masquee(c)) &&
      (libelle(premiere.first) ||
          _etiquetteEnPhrase.hasMatch(
                  text.substring(premiere.first.start, premiere.first.end)) &&
              aDroite.any(masquee))) {
    for (final ligne in [tete, premiere]) {
      for (var k = 0; k + 1 < ligne.length; k++) {
        final n = _normalise(text.substring(ligne[k].start, ligne[k].end));
        if (_estColonneDePersonne(n) &&
            !libelle(ligne[k + 1]) &&
            enClair(n, ligne[k + 1])) {
          return true;
        }
      }
    }
    return false;
  }
  for (var j = i + 1; j < lignes.length; j++) {
    final l = lignes[j];
    if (l.start == l.end) break;
    // Un autre en-tête : il est jugé à son tour.
    if (j > i + 1 && _entete(text, l, _estColonneDePersonne) != null) break;
    final lues = _cellules(text, l.start, l.end, sep);
    if (lues != null && lues.length == 1) break;
    // Guillemet non fermé : aucune découpe n'est sûre, la ligne est lue entière.
    final cellules = lues ?? [l];
    // Que des étiquettes (formulaire vide) : aucune valeur.
    if (cellules.every(libelle)) continue;
    // Formule qui suit l'énumération : « Merci, Accueil ».
    if (prose &&
        _formule.hasMatch(text.substring(l.start, cellules.first.end))) {
      break;
    }
    final ecart = lues == null ? 0 : cellules.length - tete.length;
    // Un nom d'un mot vaut pour une colonne, un nom complet aussi pour « Prénom ».
    final prises = <CelluleNom>{};
    var complet = false;
    for (final (k, n) in colonnes) {
      final de = lues == null ? 0 : (ecart < 0 ? k + ecart : k);
      final a = lues == null ? 0 : (ecart < 0 ? k : k + ecart);
      if (complet && _colonnesDePrenom.contains(n)) continue;
      for (var c = de < 0 ? 0 : de; c <= a && c < cellules.length; c++) {
        final cellule = cellules[c];
        // La valeur de la colonne est trouvée, et masquée : le reste de la ligne
        // (« Vesoul », « asthénie ») n'est pas le sien. Une cellule en clair
        // placée avant est jugée d'abord.
        final marque =
            _colonnesDeNoms.contains(n) ? _marqueNom : _marqueNaissance;
        if (lues != null &&
            reste.substring(cellule.start, cellule.end).contains(marque) &&
            (marque == _marqueNaissance || masquee(cellule)) &&
            prises.add(cellule)) {
          complet = complet ||
              marque == _marqueNom &&
                  (_jeton.hasMatch(
                          text.substring(cellule.start, cellule.end)) ||
                      _mots(text.substring(cellule.start, cellule.end))
                              .where((m) => !_civilites.contains(_normalise(m)))
                              .length >
                          1);
          break;
        }
        if (_groupeNominal
            .hasMatch(text.substring(cellule.start, cellule.end).trim())) {
          continue;
        }
        if (enClair(n, cellule)) return true;
      }
    }
  }
  return false;
}

/// Étiquette de plusieurs mots : « Situation familiale », « Date d'entrée »,
/// « N° de sécurité sociale ». Un nom a une capitale à son dernier mot.
final _etiquetteEnPhrase = RegExp(
    r"^\s*\p{Lu}[^\s]*\s(?:.*[\s'’])?\p{Ll}[\p{L}-]*\s*$",
    unicode: true);

/// Groupe nominal, jamais un nom : « Le médecin », « Cadre de santé »,
/// « Préparé par ». Après une particule, un nom a une capitale.
final _groupeNominal = RegExp(
    r'^(?:(?:Le|La|Les)\s\p{Ll}+'
    r"|\p{Lu}\p{Ll}+\s(?:(?:de|du|des|à|par)(?:\s\p{Ll}+)*|d['’]\p{Ll}+))$",
    unicode: true);

/// Début d'une ligne de politesse.
final _formule =
    RegExp(r'^\s*(?:merci|cordialement|bonjour)\b', caseSensitive: false);

const _colonnesDePrenom = {'prenom', 'prenoms', 'firstname', 'givenname'};

const _civilites = {
  'mme', 'mlle', 'melle', 'mr', 'madame', 'mademoiselle', 'monsieur', //
  ..._titres,
};

/// Étiquettes de fiche, en plus de [nomsCommunsSujet] ; même critère : aucune
/// n'est un patronyme INSEE.
const _etiquettes = {
  'albumine', 'apresmidi', 'codepostal', 'duree', 'emargement', 'etage',
  'fonction', 'horaire', 'horaires', 'imc', 'ipp', 'lit', 'mobile',
  'nationalite', 'nir', 'organisme', 'poids', 'portable', 'specialite', //
};

/// Étiquettes de fiche qui sont aussi des patronymes INSEE : elles n'écartent
/// jamais une cellule seule, seulement une ligne faite d'étiquettes.
const _etiquettesPatronymes = {
  'age', 'cachet', 'chambre', 'docteur', 'heure', 'lien', 'lieu', 'mail', //
  'matin', 'medecin', 'poste', 'qualite', 'sexe', 'soir', 'taille', 'tel', //
  'ville', //
};

/// Vrai si [cellule] est une étiquette, vide, ou sans lettre.
bool _estLibelle(String cellule) {
  final brut = cellule.trim();
  // « Né(e) le : ........ »
  if (RegExp(r':[\s.…_]*$').hasMatch(brut)) return true;
  // [_normalise] ne garde que l'alphabet latin : « Зорглуб » n'est pas vide.
  if (!_lettre.hasMatch(brut)) return true;
  final n = _normalise(brut);
  return _estColonneDePersonne(n) ||
      nomsCommunsSujet.contains(n) ||
      _etiquettes.contains(n) ||
      _etiquettesPatronymes.contains(n);
}

/// Titres laissés en clair devant un nom masqué (« Dr [NOM_1] »).
const _titres = {'dr', 'docteur', 'pr', 'prof', 'professeur', 'me', 'mgr'};

final _titre = RegExp(r'^\s*(?:dr|docteur|pr|prof|professeur|me|mgr)\b',
    caseSensitive: false);
final _lettre = RegExp(r'\p{L}', unicode: true);
final _lettreOuChiffre = RegExp(r'[\p{L}\p{N}]', unicode: true);
final _mot = RegExp(r"\p{L}[\p{L}\p{M}'’-]+", unicode: true);

Iterable<String> _mots(String s) => _mot.allMatches(s).map((m) => m[0]!);

/// Mot qui n'est jamais un nom : étiquette, sigle, mot outil, spécialité (aucun
/// patronyme INSEE de plus de cinq lettres ne finit en « -logie »).
bool _motOrdinaire(String mot) {
  final n = _normalise(mot);
  return _sansValeur.contains(n) ||
      _colonnesDeNoms.contains(n) ||
      _titres.contains(n) ||
      nomsCommunsSujet.contains(n) ||
      _etiquettes.contains(n) ||
      n.length > 5 && n.endsWith('logie') ||
      estMotNeutre(mot.toLowerCase()) ||
      (mot == mot.toUpperCase() && NameDetector.estSigleExclu(mot));
}

/// Vrai si ce qui reste en clair dans une cellule peut être un nom. Un mot
/// inconnu en est un : rien ne distingue « Quenelle » d'un mot rare, et le doute
/// refuse (règle 4). Avec un séparateur de phrase, la cellule doit en plus
/// s'écrire comme un nom : capitale à chaque mot, particules exceptées.
bool _nomPossible(String reste, bool prose) {
  // « Sexe : F » : seule la valeur compte.
  final valeur = reste.substring(reste.lastIndexOf(':') + 1);
  if (prose && valeur.contains(RegExp(r'[()?=]'))) return false;
  var trouve = false;
  for (final m in _mot.allMatches(valeur)) {
    final mot = m[0]!;
    final n = _normalise(mot);
    if (prose && mot[0] == mot[0].toLowerCase()) {
      if (!_particules.contains(n)) return false;
      continue;
    }
    if (!_motOrdinaire(mot)) trouve = true;
  }
  return trouve;
}

const _particules = {
  'de', 'du', 'des', 'd', 'la', 'le', 'van', 'von', 'der', 'den', 'ben', //
  'el', 'al', 'da', 'dos', 'di', //
};

/// Date écrite en chiffres ou année : « 12/03/1938 », « 1938 ».
final _datePossible = RegExp(r'\d{1,2}[/.\- ]\d{1,2}[/.\- ]\d{2}|\d{4}');

/// Reconnaît un en-tête : au moins 2 champs courts dont un nom de colonne de
/// personne. Renvoie le séparateur, les index des colonnes de noms et le
/// nombre de colonnes.
(String, List<int>, int)? _entete(
  String text,
  CelluleNom ligne,
  bool Function(String) estColonne,
) {
  if (ligne.end - ligne.start > 400) return null;
  for (final sep in _separateurs) {
    final brute = text.substring(ligne.start, ligne.end);
    if (!sep.split('').any(brute.contains)) continue;
    final cells = _cellules(text, ligne.start, ligne.end, sep);
    if (cells == null || cells.length < 2) continue;
    final colonnes = <int>[];
    var courts = true;
    for (var k = 0; k < cells.length; k++) {
      final c = _interieur(text, cells[k]);
      if (c.end - c.start > 40) courts = false;
      if (estColonne(_normalise(text.substring(c.start, c.end)))) {
        colonnes.add(k);
      }
    }
    if (courts && colonnes.isNotEmpty) return (sep, colonnes, cells.length);
  }
  return null;
}
