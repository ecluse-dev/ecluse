/// Tableau CSV à en-tête (P2-61) : les colonnes « Nom », « Prénom »… de
/// l'en-tête désignent des personnes, quelle que soit la valeur des cellules.
///
/// Fonction pure sur le texte : elle ne réécrit rien, elle renvoie des
/// intervalles du texte d'origine. Un tableau reconnu mais incohérent (ligne qui
/// n'a pas le nombre de colonnes de l'en-tête, guillemet non fermé) est refusé
/// par [TableauAmbiguException] : lire de travers un tableau de noms et rendre
/// « rien à masquer » serait un échec silencieux.
library;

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

/// Colonnes de téléphone (P2-818), en forme normalisée : « Téléphone », « Tél. »,
/// « Portable », « Mobile », « N° de téléphone »…
const _colonnesDeTelephone = {
  'telephone', 'tel', 'telfixe', 'telportable', 'telephonefixe', 'portable', //
  'telephoneportable', 'mobile', 'numerodetelephone', 'numerotelephone', //
  'ndetelephone', 'nodetelephone', 'teldomicile', 'telephonedomicile', //
  'phone', 'gsm', //
};

/// Colonnes de numéro FINESS (P2-818), en forme normalisée.
const _colonnesDeFiness = {
  'finess', 'numerofiness', 'nofiness', 'nfiness', 'numfiness', 'codefiness', //
  'finessgeographique', 'finessjuridique', 'finessej', 'finessgeo', //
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

/// Colonnes « prénom » : elles désignent une personne mais n'établissent pas de
/// patronyme (P2-845).
const _colonnesDePrenoms = {'prenom', 'prenoms', 'firstname', 'givenname'};

/// Particules écartées d'un nom de famille de plusieurs mots (« Le Gall »,
/// « de la Tour ») : seuls les mots qui les suivent sont retenus (P2-845).
const _particulesDeNom = {
  'de', 'du', 'des', 'la', 'le', 'les', 'van', 'von', 'der', 'den', 'ten', //
  'el', 'al', 'di', 'da', 'dos', 'das', 'd', 'l', //
};

/// Civilités et mentions d'état civil écrites dans une cellule de nom (« Mme
/// Destrac », « Durand née Petit ») : la première les établissait comme
/// patronymes et masquait chaque « née » ou « madame » du document (P2-902).
/// Sans accent. Elles ne sont écartées qu'à côté d'un autre mot : une cellule
/// faite du seul mot « Veuve » reste lue comme un nom.
const _marqueursDeCivilite = {
  'nee', 'epouse', 'veuve', 'madame', 'monsieur', 'mme', 'mlle', 'mr', //
};

/// « X dit Y », « X alias Y » : écartés seulement **après** un nom ; en tête de
/// cellule, le mot peut être le nom lui-même.
const _marqueursDeSurnom = {'dit', 'dite', 'alias'};

/// En-têtes qui disent qu'un tableau décrit des objets (P2-902). Liste courte :
/// « Montant », « Unité » ou « Référence » décrivent aussi des personnes.
const _colonnesDObjets = {
  'quantite', 'qte', 'stock', 'dosage', 'conditionnement', 'prixunitaire', //
};

/// En-têtes qui disent qu'un tableau décrit des personnes : un seul suffit à
/// l'emporter sur [_colonnesDObjets].
const _colonnesDePersonnes = {
  ..._colonnesDePrenoms,
  ..._colonnesDeNaissance,
  ..._colonnesDeTelephone,
  'nomprenom', 'chambre', 'ch', 'age', 'sexe', 'civilite', 'nir', //
  'numerodesecuritesociale', 'patient', 'resident', 'gir', 'medecin', //
};

/// Une civilité dans une cellule de nom désigne une personne.
final _civiliteEnTete = RegExp(
  r'^(?:m\.|(?:mme|mlle|mr|madame|monsieur)(?![a-zà-öø-ÿ]))',
  caseSensitive: false,
);

/// Vrai si le tableau (en-têtes normalisés, valeurs de ses cellules de noms)
/// ne décrit pas des personnes. Dans le doute, faux.
bool _tableDObjets(Set<String> entetes, Iterable<String> noms) =>
    entetes.any(_colonnesDObjets.contains) &&
    !entetes.any(_colonnesDePersonnes.contains) &&
    !noms.any(_civiliteEnTete.hasMatch);

/// Mots de document qui sont aussi des patronymes de l'INSEE (« Bilan »,
/// « Courrier », « Dossier »…) : sous un en-tête « Nom » ils sont masqués dans
/// la cellule, mais n'établissent pas de patronyme, sinon chaque « Le dossier
/// est prêt. » serait masqué (P2-845, 25 % de masquages nouveaux sur 200
/// phrases sans cette liste). Sans accent, minuscules. Liste fermée, écrite
/// d'après la langue, pas tirée d'un corpus de mesure ; le coût est un vrai
/// patronyme identique à l'un d'eux, non rattrapé plus loin (comme sur `main`).
const _motsDeDocument = {
  'bilan', 'courrier', 'compte', 'dossier', 'fiche', 'liste', 'plan', //
  'version', 'note', 'notes', 'rapport', 'projet', 'rendu', 'ordonnance', //
  'certificat', 'copie', 'final', 'planning', 'index', 'profil', 'scan', //
};

/// Un mot qui peut être un nom de famille : des lettres, avec tiret ou
/// apostrophe au milieu, au moins deux lettres.
final _motDeNom =
    RegExp(r"^[A-Za-zÀ-ÖØ-öø-ÿ][A-Za-zÀ-ÖØ-öø-ÿ'’-]*[A-Za-zÀ-ÖØ-öø-ÿ]$");

/// Patronymes (minuscules) que les cellules des colonnes de noms de famille des
/// tableaux à en-tête de [text] établissent (P2-845). Une valeur masquée sous un
/// en-tête « Nom » l'est par la lecture d'en-tête, non comme mention certaine :
/// sans ceci, le même nom écrit seul plus loin restait en clair (188 / 200,
/// P2-830). Le tableau est la preuve : la colonne dit que la cellule est un nom
/// de famille.
///
/// Une colonne « Prénom » n'établit rien. Une colonne « Nom Prénom » établit son
/// premier mot (l'ordre est celui de l'en-tête). Une cellule de plusieurs mots
/// établit chaque mot qui n'est pas une particule : sur-masquer est accepté, une
/// fuite non. Les mots écartés par [ecarte] (mots courants, décidés par
/// l'appelant) n'établissent rien. Une civilité ou une mention d'état civil
/// voisine d'un nom n'établit rien non plus (P2-902). Avec
/// [personnesSeulement], les tableaux d'objets (`Nom;Quantité`) sont sautés :
/// l'appelant s'en sert pour le rattrapage en minuscules. Ne lève pas : le refus d'un tableau ambigu
/// reste à [cellulesDeNoms].
Set<String> patronymesDeTableau(
  String text, {
  bool Function(String mot)? ecarte,
  bool personnesSeulement = false,
}) {
  final sortie = <String>{};
  void ajoute(String valeur, {required bool premierSeulement}) {
    final mots = valeur.split(RegExp(r'[ \t\u00A0\u202F]+'));
    final noms = mots.where(_motDeNom.hasMatch).toList();
    var avant = false; // un nom précède dans la cellule
    final aUnAutreNom =
        noms.any((m) => !_marqueursDeCivilite.contains(_normalise(m)));
    for (final mot in noms) {
      final bas = mot.toLowerCase();
      final cle = _normalise(bas);
      if (_particulesDeNom.contains(cle) || _motsDeDocument.contains(cle)) {
        continue;
      }
      if (aUnAutreNom && _marqueursDeCivilite.contains(cle)) continue;
      if (_marqueursDeSurnom.contains(cle) && avant) continue;
      avant = true;
      if (ecarte != null && ecarte(mot)) continue;
      sortie.add(bas);
      if (premierSeulement) return;
    }
  }

  // Lue sur un sous-ensemble de colonnes, une table peut se découper avec un
  // autre séparateur que la lecture des noms et paraître ambiguë : on n'en
  // tire alors rien, sans ajouter de refus. Un tableau de noms réellement
  // ambigu reste refusé par [cellulesDeNoms] dans le détecteur.
  void lit(bool Function(String) estColonne, {required bool premierSeulement}) {
    final List<CelluleNom> cellules;
    try {
      cellules = _cellulesDeColonnes(
        text,
        estColonne,
        filtrerNoms: true,
        ecarteTable: personnesSeulement ? _tableDObjets : null,
      );
    } on TableauAmbiguException {
      return;
    }
    for (final c in cellules) {
      final valeur = text.substring(c.start, c.end);
      ajoute(valeur, premierSeulement: premierSeulement);
    }
  }

  lit(
    (n) =>
        _colonnesDeNoms.contains(n) &&
        n != 'nomprenom' &&
        !_colonnesDePrenoms.contains(n),
    premierSeulement: false,
  );
  lit((n) => n == 'nomprenom', premierSeulement: true);
  return sortie;
}

/// Cellules des colonnes de date de naissance de tous les tableaux à en-tête de
/// [text] (P2-78) : le contexte de naissance est l'en-tête de la colonne.
List<CelluleNom> cellulesDeNaissance(String text) => _cellulesDeColonnes(
      text,
      _colonnesDeNaissance.contains,
      filtrerNoms: false,
    );

/// Cellules des colonnes de téléphone des tableaux à en-tête de [text]
/// (P2-818) : le contexte est l'en-tête de la colonne.
List<CelluleNom> cellulesDeTelephone(String text) => _cellulesDeColonnes(
      text,
      _colonnesDeTelephone.contains,
      filtrerNoms: false,
    );

/// Cellules des colonnes FINESS des tableaux à en-tête de [text] (P2-818).
List<CelluleNom> cellulesDeFiness(String text) => _cellulesDeColonnes(
      text,
      _colonnesDeFiness.contains,
      filtrerNoms: false,
    );

List<CelluleNom> _cellulesDeColonnes(
  String text,
  bool Function(String) estColonne, {
  required bool filtrerNoms,
  bool Function(Set<String> entetes, Iterable<String> valeurs)? ecarteTable,
}) {
  // Découpe en lignes sans copier le texte.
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
    // ce n'est pas un tableau (phrase qui commence par « Nom, prénom… »).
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
    final debutDeTable = sortie.length;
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
    if (ecarteTable != null) {
      final entetes = {
        for (final c in _cellules(text, lignes[i].start, lignes[i].end, sep)!)
          _enTeteNormalise(text, c),
      };
      final valeurs =
          sortie.skip(debutDeTable).map((c) => text.substring(c.start, c.end));
      if (ecarteTable(entetes, valeurs)) {
        sortie.removeRange(debutDeTable, sortie.length);
      }
    }
    i = j;
  }
  return sortie;
}

/// En-tête d'une colonne, normalisé comme dans [_entete].
String _enTeteNormalise(String text, CelluleNom cellule) {
  final c = _interieur(text, cellule);
  return _normalise(text.substring(c.start, c.end));
}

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
