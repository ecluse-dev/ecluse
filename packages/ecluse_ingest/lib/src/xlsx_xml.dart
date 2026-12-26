/// Lecture des parties XML d'un `.xlsx` (P2-810, spec P2-809, § 4 et § 5).
///
/// Comme pour `.docx`, un lecteur étroit plutôt qu'une dépendance XML : les
/// seules balises connues sont lues, et tout élément inconnu est **signalé ou
/// refusé**, jamais ignoré en silence (règle 4).
library;

import 'dart:collection';

import 'format_nombre.dart';
import 'ingest_result.dart';
import 'motif_refus.dart';
import 'xml_guards.dart';
import 'zip_guard.dart';

/// Avertissements propres aux tableurs. Codes fixes, jamais une valeur.
const String avertContenuMasque = 'contenu_masque_non_lu';
const String avertFormules = 'formules_non_extraites';
const String avertFormats = 'formats_non_appliques';
const String avertArrondis = 'nombres_arrondis';
const String avertPartiesIgnorees = 'ignored_parts';

/// Les noms des feuilles ne sont pas envoyés (P2-829, décision 228) ; suivi du
/// nombre de feuilles renommées, jamais d'un nom.
const String avertNomsDeFeuilles = 'noms_de_feuilles_non_transmis';

/// Un nombre de 8 ou 9 chiffres est peut-être un FINESS ou un téléphone dont le
/// tableur a perdu le zéro de tête (choix D3 ; détection : P2-818).
const String avertZeroPerdu = 'zeros_de_tete_peut_etre_perdus';

/// Dernière ligne et dernière colonne d'une feuille.
const int _ligneMax = 1048576;
const int _colonneMax = 16384;

/// Levée quand le classeur doit être refusé avec un motif plus précis que
/// « XML malformé ». Le refus ne cite aucun contenu.
final class RefusTableur implements Exception {
  const RefusTableur(this.refus);

  final IngestRefused refus;

  @override
  String toString() => 'classeur refusé';
}

Never _illisible() => throw const FormatException('classeur illisible');

/// Un élément XML. Arbre plutôt que balayage : les cellules fusionnées et les
/// colonnes masquées se lisent après ou avant les cellules qu'elles touchent.
final class ElementXml {
  ElementXml(this.nom, this._attributs);

  final String nom;
  final String _attributs;
  List<ElementXml> enfants = const [];
  List<String> _textes = const [];

  /// Texte direct, entités décodées.
  String get texte => _textes.length == 1 ? _textes.single : _textes.join();

  bool get aDuTexte => _textes.any((t) => t.trim().isNotEmpty);

  late final Map<String, String> attributs = _lisAttributs(_attributs);

  /// L'enfant unique [nom], `null` s'il est absent. Un doublon est ambigu.
  ElementXml? enfant(String nom) {
    ElementXml? trouve;
    for (final e in enfants) {
      if (e.nom != nom) continue;
      if (trouve != null) _illisible();
      trouve = e;
    }
    return trouve;
  }

  bool vrai(String attribut) =>
      const {'1', 'true', 'on'}.contains(attributs[attribut]);
}

/// Analyse [xml] en une passe. Lève une [FormatException] sans contenu si une
/// balise est coupée ou mal emboîtée, si une entité est inconnue, ou si
/// l'élément racine n'est pas [racine] dans l'espace de noms [espace].
///
/// [prefixe] nul : [espace] est l'espace de noms par défaut (`.xlsx`). Sinon la
/// racine doit déclarer `xmlns:prefixe` (`.pptx`). Ni ce préfixe ni ceux
/// d'[autresPrefixes] ne peuvent être redéfinis vers un autre espace de noms :
/// le sens des balises changerait et leur texte serait lu de travers.
ElementXml lisXml(String xml,
    {required String racine,
    required String espace,
    String? prefixe,
    Map<String, String> autresPrefixes = const {}}) {
  final attendus = {
    if (prefixe != null) 'xmlns:$prefixe': espace,
    for (final MapEntry(:key, :value) in autresPrefixes.entries)
      'xmlns:$key': value,
  };
  final declaration = prefixe == null ? 'xmlns' : 'xmlns:$prefixe';
  final document = ElementXml('', '');
  final pile = <ElementXml>[document];
  var i = 0;
  while (true) {
    final lt = xml.indexOf('<', i);
    final texte = xml.substring(i, lt < 0 ? xml.length : lt);
    if (texte.isNotEmpty) {
      final e = pile.last;
      if (e._textes.isEmpty) e._textes = [];
      e._textes.add(_decode(texte));
    }
    if (lt < 0) break;
    if (xml.startsWith('<!--', lt)) {
      i = _apres(xml.indexOf('-->', lt + 4), 3);
    } else if (xml.startsWith('<?', lt)) {
      i = _apres(xml.indexOf('?>', lt + 2), 2);
    } else if (xml.startsWith('<!', lt)) {
      i = _apres(finDeclaration(xml, lt + 2), 1);
    } else {
      final fin = finBalise(xml, lt + 1);
      i = _apres(fin, 1);
      if (xml.startsWith('</', lt)) {
        final nom = xml.substring(lt + 2, fin).trimRight();
        if (pile.length == 1 || pile.removeLast().nom != nom) _illisible();
        continue;
      }
      final vide = xml.codeUnitAt(fin - 1) == 0x2F;
      final corps = xml.substring(lt + 1, vide ? fin - 1 : fin);
      final blanc = corps.indexOf(_blanc);
      final nom = blanc < 0 ? corps : corps.substring(0, blanc);
      if (nom.isEmpty) _illisible();
      final e = ElementXml(nom, blanc < 0 ? '' : corps.substring(blanc));
      final parent = pile.last;
      // Un espace de noms par défaut redéfini change le sens des balises.
      if (e._attributs.contains('xmlns') || pile.length == 1) {
        final declare = e.attributs[declaration];
        if (declare != espace && (declare != null || pile.length == 1)) {
          _illisible();
        }
        for (final MapEntry(:key, :value) in attendus.entries) {
          if ((e.attributs[key] ?? value) != value) _illisible();
        }
      }
      if (parent.enfants.isEmpty) parent.enfants = [];
      parent.enfants.add(e);
      if (!vide) pile.add(e);
    }
  }
  if (pile.length != 1 || document.aDuTexte) _illisible();
  final unique = document.enfants;
  if (unique.length != 1 || unique.single.nom != racine) _illisible();
  return unique.single;
}

int _apres(int fin, int longueur) => fin < 0 ? _illisible() : fin + longueur;

final RegExp _blanc = RegExp(r'[ \t\r\n]');

bool _estBlanc(int c) => c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D;

Map<String, String> _lisAttributs(String brut) {
  final sortie = <String, String>{};
  var i = 0;
  while (true) {
    while (i < brut.length && _estBlanc(brut.codeUnitAt(i))) {
      i++;
    }
    if (i >= brut.length) return sortie;
    final egal = brut.indexOf('=', i);
    if (egal < 0) _illisible();
    final nom = brut.substring(i, egal).trimRight();
    i = egal + 1;
    while (i < brut.length && _estBlanc(brut.codeUnitAt(i))) {
      i++;
    }
    if (nom.isEmpty || i >= brut.length) _illisible();
    final guillemet = brut[i];
    if (guillemet != '"' && guillemet != "'") _illisible();
    final fin = brut.indexOf(guillemet, i + 1);
    if (fin < 0 || sortie.containsKey(nom)) _illisible();
    sortie[nom] = _decode(brut.substring(i + 1, fin));
    i = fin + 1;
  }
}

final RegExp _entite = RegExp('&(?:#x([0-9A-Fa-f]{1,6})|#([0-9]{1,7})|'
    '(amp|lt|gt|quot|apos));');

/// Décode les entités ; une « & » qui n'en ouvre aucune est une erreur : son
/// contenu manquerait sans signal.
String _decode(String brut) {
  var amp = brut.indexOf('&');
  if (amp < 0) return brut;
  final sortie = StringBuffer();
  var i = 0;
  while (amp >= 0) {
    final m = _entite.matchAsPrefix(brut, amp);
    if (m == null) _illisible();
    sortie.write(brut.substring(i, amp));
    final nomme = m[3];
    sortie.write(nomme != null
        ? const {
            'amp': '&',
            'lt': '<',
            'gt': '>',
            'quot': '"',
            'apos': "'"
          }[nomme]
        : String.fromCharCode(
            m[1] != null ? int.parse(m[1]!, radix: 16) : int.parse(m[2]!)));
    i = m.end;
    amp = brut.indexOf('&', i);
  }
  sortie.write(brut.substring(i));
  return sortie.toString();
}

final RegExp _echappe = RegExp('_x([0-9A-Fa-f]{4})_');

/// Caractères de contrôle et fins de ligne : une cellule tient sur une ligne,
/// et la tabulation sépare les cellules.
final RegExp _controles = RegExp('[\\x00-\\x1F\\x7F\\x85\\u2028\\u2029]+');

/// Texte d'une cellule ou nom de feuille, sur une ligne. `_x000D_` est la façon
/// dont le format écrit un caractère de contrôle.
String texteSurUneLigne(String brut) => brut
    .replaceAllMapped(
        _echappe, (m) => String.fromCharCode(int.parse(m[1]!, radix: 16)))
    .replaceAll(_controles, ' ')
    .trim();

// --- Relations -------------------------------------------------------------

/// Une relation d'une partie vers une autre.
typedef Relation = ({String type, String cible, bool externe});

/// Relations de [racine] (`<Relationships>`), par identifiant.
Map<String, Relation> lisRelations(ElementXml racine) {
  final sortie = <String, Relation>{};
  for (final e in racine.enfants) {
    final id = e.attributs['Id'];
    final type = e.attributs['Type'];
    final cible = e.attributs['Target'];
    if (e.nom != 'Relationship' || id == null || type == null) _illisible();
    if (cible == null || sortie.containsKey(id)) _illisible();
    final mode = e.attributs['TargetMode'];
    sortie[id] = (type: type, cible: cible, externe: mode == 'External');
  }
  return sortie;
}

// --- Classeur --------------------------------------------------------------

/// Une feuille déclarée par le classeur. Son nom est exigé mais n'est pas
/// gardé : il n'est jamais écrit (P2-829).
typedef FeuilleDeclaree = ({String relation, bool masquee});

final class Classeur {
  Classeur._(this.feuilles, this.date1904, this.autreContenu);

  factory Classeur.lis(ElementXml racine) {
    var autre = false;
    for (final e in racine.enfants) {
      if (e.nom == 'definedNames') {
        // `_xlnm.` : noms internes du tableur (zone d'impression, filtre).
        autre = autre ||
            e.enfants
                .any((n) => !(n.attributs['name'] ?? '').startsWith('_xlnm.'));
      } else if (!_neutres.contains(e.nom) && !e.nom.contains(':')) {
        autre = true;
      }
    }
    final feuilles = <FeuilleDeclaree>[];
    for (final e in racine.enfant('sheets')?.enfants ?? const <ElementXml>[]) {
      final relation = e.attributs['r:id'];
      if (e.nom != 'sheet' || e.attributs['name'] == null || relation == null) {
        _illisible();
      }
      feuilles.add((
        relation: relation,
        masquee: (e.attributs['state'] ?? 'visible') != 'visible',
      ));
    }
    if (feuilles.isEmpty) _illisible();
    final date1904 = racine.enfant('workbookPr')?.vrai('date1904') ?? false;
    return Classeur._(feuilles, date1904, autre);
  }

  /// Réglages sans texte de l'utilisateur ; `extLst` est écrit par Excel dans
  /// presque tous les classeurs, pour des réglages de calcul. Les parties
  /// citées ici (tableaux croisés, liens) sont signalées par l'archive.
  static const Set<String> _neutres = {
    'fileVersion', 'workbookPr', 'workbookProtection', 'bookViews', //
    'sheets', 'calcPr', 'oleSize', 'pivotCaches', 'externalReferences',
    'fileRecoveryPr', 'extLst',
  };

  final List<FeuilleDeclaree> feuilles;
  final bool date1904;

  /// Vrai si un nom défini par l'utilisateur ou un élément inconnu n'est pas
  /// lu.
  final bool autreContenu;
}

// --- Styles et chaînes -----------------------------------------------------

/// Format de nombre de chaque style de cellule, dans l'ordre du fichier.
List<FormatNombre> lisFormats(ElementXml racine) {
  final codes = <int, String>{...formatsNumerotes};
  for (final e in racine.enfant('numFmts')?.enfants ?? const <ElementXml>[]) {
    final id = int.tryParse(e.attributs['numFmtId'] ?? '');
    final code = e.attributs['formatCode'];
    if (id == null || code == null) _illisible();
    codes[id] = code;
  }
  final analyses = <int, FormatNombre>{};
  return [
    for (final xf in racine.enfant('cellXfs')?.enfants ?? const <ElementXml>[])
      () {
        final id = int.parse(xf.attributs['numFmtId'] ?? '0');
        return analyses[id] ??= FormatNombre(codes[id]);
      }(),
  ];
}

/// Chaînes partagées, dans l'ordre du fichier.
List<String> lisChaines(ElementXml racine) => [
      for (final e in racine.enfants)
        if (e.nom == 'si')
          _texteRiche(e)
        else if (e.nom != 'extLst')
          _illisible(),
    ];

/// Texte d'un `<si>` ou d'un `<is>`, fragments réunis ; le guide phonétique
/// (`rPh`) répète le texte et n'est pas dans la cellule.
String _texteRiche(ElementXml e) {
  final sortie = StringBuffer();
  void ajoute(ElementXml t) {
    if (t.enfants.isNotEmpty) _illisible();
    sortie.write(t.texte);
  }

  if (e.aDuTexte) _illisible();
  for (final f in e.enfants) {
    switch (f.nom) {
      case 't':
        ajoute(f);
      case 'r':
        if (f.aDuTexte) _illisible();
        for (final g in f.enfants) {
          if (g.nom == 't') {
            ajoute(g);
          } else if (g.nom != 'rPr') {
            _illisible();
          }
        }
      case 'rPh' || 'phoneticPr':
        break;
      default:
        _illisible();
    }
  }
  return texteSurUneLigne(sortie.toString());
}

// --- Feuille ---------------------------------------------------------------

/// Ce que les cellules d'un classeur partagent, et ce qui reste à signaler.
final class ContexteTableur {
  ContexteTableur(
      {required this.chaines, required this.formats, required this.date1904});

  final List<String> chaines;

  /// Vide si le classeur n'a pas de partie de styles.
  final List<FormatNombre> formats;
  final bool date1904;

  /// Cellules qui portent une valeur que l'utilisateur ne voit pas (choix D1).
  int masquees = 0;

  /// Feuilles rendues, donc renommées `Feuille 1`, `Feuille 2`…
  int feuillesRendues = 0;
  final Set<String> avertissements = {};

  /// Écrit l'en-tête de la feuille suivante : son **numéro** dans l'ordre des
  /// feuilles lues, jamais son nom.
  ///
  /// Pourquoi : l'audit P2-828 (`agent/specs/P2-828.md`, § 4) a montré qu'un
  /// classeur de suivi nomme souvent un onglet d'après une personne, et qu'un
  /// nom de famille seul y part en clair 170 à 200 fois sur 200, même quand il
  /// est masqué dans le tableau. L'utilisateur ne prend pas l'onglet pour du
  /// texte. Perdre le nom (« Janvier », « Synthèse ») vaut mieux que l'envoyer
  /// (principe 0) ; [avertissementNoms] le dit sans le citer.
  void ecrisEnTeteFeuille(TexteBorne sortie) {
    feuillesRendues++;
    if (sortie.longueur > 0) sortie.ecris('\n');
    sortie
      ..ecris('Feuille ')
      ..ecris('$feuillesRendues')
      ..ecris('\n');
  }

  /// Avertissement des noms de feuilles non transmis, ou `null` si aucune
  /// feuille n'a été rendue.
  String? get avertissementNoms =>
      feuillesRendues == 0 ? null : '$avertNomsDeFeuilles:$feuillesRendues';
}

/// Une ligne lue : numéro, puis `(colonne, texte)` de gauche à droite.
typedef _Ligne = (int, List<(int, String)>);

/// Cellules visibles d'une feuille.
final class Feuille {
  Feuille._(this._lignes, this._lignesMasquees, this._colonnesMasquees);

  /// Lit [racine] (`<worksheet>`). [masquee] : rien n'est rendu, les valeurs
  /// sont comptées.
  factory Feuille.lis(ElementXml racine, ContexteTableur contexte,
      {bool masquee = false}) {
    ElementXml? donnees;
    for (final e in racine.enfants) {
      if (e.nom == 'sheetData') {
        if (donnees != null) _illisible();
        donnees = e;
      } else if (!masquee && _nonLu(e)) {
        contexte.avertissements.add(avertPartiesIgnorees);
      }
    }
    if (donnees == null || donnees.aDuTexte || racine.aDuTexte) _illisible();
    final colonnesMasquees = _lisColonnesMasquees(racine.enfant('cols'));
    final fusions = _Fusions(racine.enfant('mergeCells'));

    final lignes = <_Ligne>[];
    final lignesMasquees = <int>[];
    var numero = 0;
    for (final l in donnees.enfants) {
      if (l.nom != 'row' || l.aDuTexte) _illisible();
      final r = l.attributs['r'];
      final suivant = r == null ? numero + 1 : int.parse(r);
      // En double ou dans le désordre : contenu ambigu.
      if (suivant <= numero || suivant > _ligneMax) _illisible();
      numero = suivant;
      fusions.avanceA(numero);
      final ligneMasquee = l.vrai('hidden') || _nul(l.attributs['ht']);
      if (ligneMasquee) lignesMasquees.add(numero);
      final cellules = <(int, String)>[];
      var colonne = 0;
      for (final c in l.enfants) {
        if (c.nom == 'extLst') {
          contexte.avertissements.add(avertPartiesIgnorees);
          continue;
        }
        if (c.nom != 'c' || c.aDuTexte) _illisible();
        final ref = c.attributs['r'];
        if (ref == null) {
          colonne++;
        } else {
          final (col, lig) = _reference(ref);
          if (col <= colonne || lig != numero) _illisible();
          colonne = col;
        }
        if (colonne > _colonneMax) _illisible();
        final visible = !masquee &&
            !ligneMasquee &&
            colonnesMasquees[colonne] == 0 &&
            !fusions.couvre(colonne, numero);
        final texte = _valeur(c, contexte, visible: visible);
        if (texte == null || (!visible && texte.isNotEmpty)) {
          contexte.masquees++;
        } else if (visible && texte.isNotEmpty) {
          cellules.add((colonne, texte));
        }
      }
      if (cellules.isNotEmpty) lignes.add((numero, cellules));
    }
    return Feuille._(lignes, lignesMasquees, colonnesMasquees);
  }

  final List<_Ligne> _lignes;
  final List<int> _lignesMasquees;

  /// 1 pour chaque colonne masquée (indice 0 inutilisé).
  final List<int> _colonnesMasquees;

  bool get vide => _lignes.isEmpty;

  /// Écrit la feuille : même nombre de champs sur chaque ligne, sinon
  /// l'en-tête n'est plus reconnu et des noms restent en clair (P2-754). Les
  /// lignes et colonnes masquées ne laissent ni ligne ni champ vide.
  void ecris(TexteBorne sortie) {
    if (vide) return;
    var premiere = _colonneMax;
    var derniere = 1;
    for (final (_, cellules) in _lignes) {
      if (cellules.first.$1 < premiere) premiere = cellules.first.$1;
      if (cellules.last.$1 > derniere) derniere = cellules.last.$1;
    }
    final place = List.filled(_colonneMax + 1, 0);
    var visibles = 0;
    for (var c = premiere; c <= derniere; c++) {
      place[c] = visibles;
      if (_colonnesMasquees[c] == 0) visibles++;
    }

    var precedente = 0;
    var m = 0;
    for (final (numero, cellules) in _lignes) {
      var masqueesEntre = 0;
      while (m < _lignesMasquees.length && _lignesMasquees[m] < numero) {
        if (_lignesMasquees[m] > precedente) masqueesEntre++;
        m++;
      }
      if (precedente > 0 && numero - precedente - 1 > masqueesEntre) {
        sortie.ecris('\n');
      }
      var champ = 0;
      for (final (colonne, texte) in cellules) {
        sortie.repete('\t', place[colonne] - champ);
        champ = place[colonne];
        sortie.ecris(texte);
      }
      sortie.repete('\t', visibles - 1 - champ);
      sortie.ecris('\n');
      precedente = numero;
    }
  }

  /// Réglages d'une feuille, sans texte de l'utilisateur. Les dessins, objets
  /// et tableaux cités par ces éléments sont des parties à part, signalées par
  /// l'archive. Tout autre élément est signalé.
  static const Set<String> _neutres = {
    'sheetPr', 'dimension', 'sheetViews', 'sheetFormatPr', 'cols', //
    'sheetCalcPr', 'sheetProtection', 'sortState', 'mergeCells',
    'phoneticPr', 'printOptions', 'pageMargins', 'pageSetup', 'rowBreaks',
    'colBreaks', 'ignoredErrors', 'drawing', 'legacyDrawing',
    'legacyDrawingHF', 'picture', 'tableParts',
  };

  /// Vrai si [e] porte un contenu qui n'est ni lu ni rendu.
  static bool _nonLu(ElementXml e) => switch (e.nom) {
        _ when _neutres.contains(e.nom) => false,
        // Critères de filtre, en-têtes : vides le plus souvent.
        'autoFilter' => e.enfants.isNotEmpty,
        'headerFooter' => e.enfants.any((f) => f.aDuTexte),
        // Une règle de couleur ne porte un texte qu'entre guillemets.
        'conditionalFormatting' => e.enfants.any((r) => r.enfants.any((f) =>
            f.nom == 'extLst' || f.nom == 'formula' && f.texte.contains('"'))),
        _ => true,
      };
}

/// Vrai si [mesure] est une hauteur ou une largeur nulle : l'utilisateur ne
/// voit rien, même sans l'attribut `hidden`.
bool _nul(String? mesure) => mesure != null && double.tryParse(mesure) == 0;

List<int> _lisColonnesMasquees(ElementXml? cols) {
  final sortie = List.filled(_colonneMax + 1, 0);
  var fin = 0;
  for (final c in cols?.enfants ?? const <ElementXml>[]) {
    final min = int.parse(c.attributs['min'] ?? '');
    final max = int.parse(c.attributs['max'] ?? '');
    // Plages disjointes et croissantes : sans ce contrôle, des milliers de
    // plages de 16 384 colonnes coûteraient des milliards de pas.
    if (c.nom != 'col' || min <= fin || max < min || max > _colonneMax) {
      _illisible();
    }
    fin = max;
    if (c.vrai('hidden') || _nul(c.attributs['width'])) {
      sortie.fillRange(min, max + 1, 1);
    }
  }
  return sortie;
}

final RegExp _forme = RegExp(r'^([A-Z]{1,3})([1-9][0-9]{0,6})$');

/// `(colonne, ligne)` de « B12 ».
(int, int) _reference(String ref) {
  final m = _forme.firstMatch(ref);
  if (m == null) _illisible();
  var colonne = 0;
  for (final c in m[1]!.codeUnits) {
    colonne = colonne * 26 + c - 0x40;
  }
  final ligne = int.parse(m[2]!);
  if (colonne > _colonneMax || ligne > _ligneMax) _illisible();
  return (colonne, ligne);
}

typedef _Plage = ({int gauche, int haut, int droite, int bas});

/// Cellules fusionnées, balayées de haut en bas avec les lignes.
///
/// Pourquoi un balayage : chercher chaque cellule dans chaque fusion coûterait
/// leur produit, soit des milliards de pas pour un fichier de quelques Mo.
/// Deux fusions qui se recouvrent sont refusées : le tableur ne les écrit pas.
final class _Fusions {
  _Fusions(ElementXml? racine)
      : _parHaut = [
          for (final e in racine?.enfants ?? const <ElementXml>[]) _plage(e),
        ] {
    _parHaut.sort((a, b) => a.haut - b.haut);
    _parBas = [..._parHaut]..sort((a, b) => a.bas - b.bas);
  }

  static _Plage _plage(ElementXml e) {
    final coins = (e.attributs['ref'] ?? '').split(':');
    if (e.nom != 'mergeCell' || coins.length > 2) _illisible();
    final (gauche, haut) = _reference(coins.first);
    final (droite, bas) = _reference(coins.last);
    if (droite < gauche || bas < haut) _illisible();
    return (gauche: gauche, haut: haut, droite: droite, bas: bas);
  }

  final List<_Plage> _parHaut;
  late final List<_Plage> _parBas;
  final SplayTreeMap<int, _Plage> _actives = SplayTreeMap();
  int _entrees = 0;
  int _sorties = 0;

  void avanceA(int ligne) {
    while (_entrees < _parHaut.length && _parHaut[_entrees].haut <= ligne) {
      final p = _parHaut[_entrees++];
      _retireAvant(p.haut);
      final avant = _actives.lastKeyBefore(p.droite + 1);
      if (avant != null && _actives[avant]!.droite >= p.gauche) _illisible();
      _actives[p.gauche] = p;
    }
    _retireAvant(ligne);
  }

  void _retireAvant(int ligne) {
    while (_sorties < _parBas.length && _parBas[_sorties].bas < ligne) {
      _actives.remove(_parBas[_sorties++].gauche);
    }
  }

  /// Vrai si la case est recouverte par une fusion dont elle n'est pas le coin.
  bool couvre(int colonne, int ligne) {
    final cle = _actives.lastKeyBefore(colonne + 1);
    if (cle == null) return false;
    final p = _actives[cle]!;
    return p.droite >= colonne && (p.gauche != colonne || p.haut != ligne);
  }
}

/// Texte affiché par la cellule [c] ; vide si elle est vide, `null` si elle
/// porte une valeur que son format cache. Une cellule non [visible] est
/// seulement jugée vide ou non : elle ne signale rien d'autre.
String? _valeur(ElementXml c, ContexteTableur contexte,
    {required bool visible}) {
  ElementXml? formule, v, enLigne;
  for (final e in c.enfants) {
    final double = switch (e.nom) {
      'f' => formule != null,
      'v' => v != null,
      'is' => enLigne != null,
      'extLst' => false,
      _ => true,
    };
    if (double || (e.nom == 'v' && e.enfants.isNotEmpty)) _illisible();
    switch (e.nom) {
      case 'f':
        formule = e;
      case 'v':
        v = e;
      case 'is':
        enLigne = e;
      default:
        if (visible) contexte.avertissements.add(avertPartiesIgnorees);
    }
  }
  final type = c.attributs['t'] ?? 'n';
  // Deux contenus pour une cellule : ambigu.
  if (type == 'inlineStr' ? v?.aDuTexte ?? false : enLigne != null) {
    _illisible();
  }
  final style = int.parse(c.attributs['s'] ?? '0');
  if (style != 0 || contexte.formats.isNotEmpty) {
    if (style < 0 || style >= contexte.formats.length) _illisible();
  }
  final format =
      contexte.formats.isEmpty ? _formatGeneral : contexte.formats[style];

  if (formule != null) {
    // Une formule peut rendre un texte vide : `t="str"` et `<v></v>`.
    final absente = v == null || (v.texte.isEmpty && type != 'str');
    if (!visible) {
      if (absente) return 'formule';
    } else {
      if (absente) {
        throw const RefusTableur(IngestRefused(
          'Fichier .xlsx refusé : une formule n\'a pas de valeur enregistrée '
          '(la case afficherait un résultat que le fichier ne contient pas). '
          'Ouvrez le fichier dans votre tableur, enregistrez-le, puis '
          'recommencez.',
          code: refusValeurFormuleAbsente,
        ));
      }
      contexte.avertissements.add(avertFormules);
    }
  }

  String? affiche(String texte) {
    if (texte.isEmpty) return '';
    if (format.cacheTexte) return null;
    if (visible && format.decoreTexte) {
      contexte.avertissements.add(avertFormats);
    }
    return texte;
  }

  if (type == 'inlineStr') {
    return affiche(enLigne == null ? '' : _texteRiche(enLigne));
  }
  final brut = v?.texte ?? '';
  if (brut.isEmpty) return '';
  switch (type) {
    case 's':
      final i = int.parse(brut.trim());
      if (i < 0 || i >= contexte.chaines.length) _illisible();
      return affiche(contexte.chaines[i]);
    case 'str' || 'e':
      return affiche(texteSurUneLigne(brut));
    case 'b':
      return switch (brut.trim()) {
        '1' || 'true' => affiche('VRAI'),
        '0' || 'false' => affiche('FAUX'),
        _ => _illisible(),
      };
    case 'd':
      final date = _dateIso(brut.trim());
      if (date == null && visible) contexte.avertissements.add(avertFormats);
      return affiche(date ?? texteSurUneLigne(brut));
    case 'n':
      break;
    default:
      _illisible();
  }
  final rendu = format.rendre(brut.trim(), date1904: contexte.date1904);
  if (rendu.cache) return null;
  if (visible) {
    if (rendu.nonApplique) contexte.avertissements.add(avertFormats);
    if (rendu.arrondi) contexte.avertissements.add(avertArrondis);
    if (_zeroPerdu.hasMatch(rendu.texte)) {
      contexte.avertissements.add(avertZeroPerdu);
    }
  }
  return rendu.texte;
}

final FormatNombre _formatGeneral = FormatNombre('General');
final RegExp _zeroPerdu = RegExp(r'^[1-9][0-9]{7,8}$');

final RegExp _iso = RegExp(r'^(\d{4})-(\d\d)-(\d\d)'
    r'(?:T(\d\d:\d\d)(?::\d\d(?:\.\d+)?)?Z?)?$');

String? _dateIso(String brut) {
  final m = _iso.firstMatch(brut);
  if (m == null) return null;
  final heure = m[4];
  return '${m[3]}/${m[2]}/${m[1]}'
      '${heure == null || heure == '00:00' ? '' : ' $heure'}';
}

/// Texte produit, jamais plus long que [max] : le plafond est vérifié **avant**
/// chaque écriture, si bien qu'une longue chaîne citée par des milliers de
/// cellules, ou des lignes de 16 384 champs, ne coûtent pas plus que lui.
final class TexteBorne {
  TexteBorne([this.max = maxSafeExtractedChars]);

  final int max;
  final StringBuffer _buffer = StringBuffer();

  int get longueur => _buffer.length;

  void ecris(String texte) {
    if (texte.length > max - _buffer.length) throw const ExtractedTextTooLong();
    _buffer.write(texte);
  }

  void repete(String caractere, int fois) {
    if (fois > max - _buffer.length) throw const ExtractedTextTooLong();
    if (fois > 0) _buffer.write(caractere * fois);
  }

  /// Pas de `toString` : il mettrait le texte du fichier dans un journal.
  String get texte => _buffer.toString();
}
