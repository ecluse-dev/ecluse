/// Micro-extracteur de texte pour `word/document.xml` (format OOXML des
/// fichiers `.docx`).
///
/// Volontairement étroit plutôt que générique : l'OOXML produit par Word ou
/// LibreOffice est du XML machine-généré, bien formé, avec un tout petit
/// sous-ensemble de balises pertinentes pour du texte brut. Un scanner
/// ciblé sur ce sous-ensemble évite une dépendance XML générique tout en
/// restant fiable sur le cas réel.
///
/// Balises traitées :
/// - `<w:t>...</w:t>` : le texte d'une occurrence (« run »), seul contenu
///   copié tel quel (entités XML décodées).
/// - `<w:tab/>` : tabulation -> `\t`.
/// - `<w:br/>` / `<w:cr/>` : saut de ligne -> `\n`.
/// - `</w:p>` : fin de paragraphe -> `\n`.
///
/// - Aucun mot affiché n'est collé ni amputé (P2-1315), sinon un nom collé à
///   ce qui le précède (« SignatureMme X ») part en clair : `<w:ptab/>`
///   (tabulation de position) vaut une tabulation ; `<w:noBreakHyphen/>` rend
///   un trait d'union ; le texte d'une zone de texte (`<w:txbxContent>`) est
///   séparé de ce qui précède son ancre. La séparation n'est posée que si la
///   zone porte du texte ou un tableau : une zone vide ancrée au milieu d'un
///   mot ne doit pas le couper.
/// - Image ou dessin (`w:drawing`, `w:pict`, `w:object`) entre deux mots sans
///   espace (P2-1339) : voir [separeImage].
///
/// - Tableaux (P2-65) : `</w:tc>` -> tabulation entre cellules, `</w:tr>` -> `\n` ;
///   dans une cellule, paragraphes, tabulations et sauts de ligne deviennent des
///   espaces ; `<w:gridSpan w:val="N"/>` ajoute N-1 champs vides pour garder le
///   même nombre de colonnes ; un tableau imbriqué reste dans la cellule parente,
///   sauf la liste d'un encadré de mise en page : voir [TableauxImbriques].
///
/// - `<w:del>` et `<w:moveFrom>` (P2-875) : rien n'y est lu. Le texte supprimé
///   n'est plus à l'écran ; le texte déplacé est lu à son arrivée (`w:moveTo`).
///   Le texte ainsi écarté est rapporté par `surTexteEcarte` (P2-1442) : il
///   reste dans le fichier, l'utilisateur doit le savoir.
///
/// Tout le reste (mise en forme `w:pPr`/`w:rPr`, styles) est ignoré : ces
/// balises n'entourent jamais de texte hors `<w:t>` dans un document Word
/// standard.
library;

import 'zip_guard.dart';

/// Nombre maximal de balises (ouvrantes, fermantes, vides, commentaires) du XML
/// lu dans un `.docx` ou un `.odt` (P2-755).
///
/// Pourquoi un plafond de plus : le coût de lecture suit le nombre de balises,
/// pas la longueur du texte. Un million de paragraphes d'une lettre tient dans
/// 99 ko, donne un texte court, et gelait la démo 10 à 16 s (mesure P2-748).
/// 500 000 : la plus haute valeur ronde qui refuse les douze dépôts de cette
/// mesure, dont le plus léger porte 500 000 éléments vides. Un long document
/// ordinaire reste en dessous : 500 pages d'une mise en forme par ligne en
/// comptent 240 000.
const int maxSafeXmlTags = 500000;

/// Vrai si [xml], encore en octets, porte plus de [maxSafeXmlTags] balises.
///
/// Compte les « < » : dans un texte XML, ce caractère s'écrit `&lt;`. Une seule
/// passe sur les octets, avant le décodage et tout autre parcours.
bool tropDeBalises(List<int> xml) {
  var balises = 0;
  for (final octet in xml) {
    if (octet == 0x3C && ++balises > maxSafeXmlTags) return true;
  }
  return false;
}

final RegExp _tagPattern = RegExp('<[^<>]*>');
final RegExp _entityPattern =
    RegExp('&(#x[0-9A-Fa-f]+|#[0-9]+|amp|lt|gt|quot|apos);');

/// Balises de [xml], dans l'ordre : les mêmes que
/// `RegExp('<[^<>]*>').allMatches(xml)`.
///
/// Pourquoi ne pas chercher avec le motif : il s'essaie à chaque caractère, et
/// 49 Mio de texte sans balise y prenaient 0,6 s avant le moindre contrôle de
/// longueur (P2-763). `indexOf` va droit au « < » suivant.
Iterable<Match> balisesXml(String xml) sync* {
  var lt = xml.indexOf('<');
  while (lt >= 0) {
    final balise = _tagPattern.matchAsPrefix(xml, lt);
    if (balise != null) yield balise;
    lt = xml.indexOf('<', balise?.end ?? lt + 1);
  }
}

/// Lève [ExtractedTextTooLong] si [brut], entités décodées, dépasse [reste]
/// caractères, sans lire au-delà (P2-763).
void verifieLongueur(String brut, int reste) {
  // Décoder n'allonge jamais : `&lt;` rend un caractère.
  if (brut.length <= reste) return;
  var longueur = 0;
  var i = 0;
  while (i < brut.length) {
    final esperluette = brut.indexOf('&', i);
    longueur += (esperluette < 0 ? brut.length : esperluette) - i;
    if (longueur > reste) throw const ExtractedTextTooLong();
    if (esperluette < 0) return;
    final entite = _entityPattern.matchAsPrefix(brut, esperluette);
    longueur += entite == null ? 1 : _decodeXmlEntities(entite[0]!).length;
    i = entite?.end ?? esperluette + 1;
  }
  if (longueur > reste) throw const ExtractedTextTooLong();
}

/// Faut-il une espace entre [avant] (dernier caractère écrit) et [apres], de
/// part et d'autre d'une image (P2-1339) ?
///
/// Une image, en ligne ou flottante, peut être ancrée au milieu d'un mot : on
/// ne sépare que devant un mot à majuscule, ou un nombre qui suit une lettre,
/// pour ne pas couper un nom ou un numéro en deux (sa seconde moitié partirait
/// en clair). Deux mots en minuscules restent donc collés.
bool separeImage(String avant, String apres) {
  if (avant.isEmpty || apres.isEmpty) return false;
  if (avant.trim().isEmpty || apres[0].trim().isEmpty) return false;
  // Trait d'union ou apostrophe : le mot continue.
  if ('-\u2010\u2011\'\u2019'.contains(avant)) return false;
  if (_chiffre.hasMatch(apres[0])) {
    return _majuscule(avant) || _minuscule(avant);
  }
  if (!_majuscule(apres[0])) return false;
  return !_majuscule(avant) || apres.length > 1 && _minuscule(apres[1]);
}

final RegExp _chiffre = RegExp('[0-9]');
bool _majuscule(String c) => c != c.toLowerCase();
bool _minuscule(String c) => c != c.toUpperCase();

const _images = {'w:drawing', 'w:pict', 'w:object'};

/// En-têtes d'une colonne de date de naissance, réduits à leurs lettres.
const _entetesDeNaissance = {
  'datedenaissance', 'datenaissance', 'datenaiss', 'naissance', 'néle',
  'néele', 'nele', 'neele', 'ddn', 'dateofbirth', 'birthdate', 'dob', //
};

/// En-têtes, réduits à leurs lettres, des colonnes dont chaque nom reste masqué
/// une fois la liste mise en rangées.
const _entetesDeNoms = {
  'nom', 'prénom', 'prenom', 'prénoms', 'prenoms', 'nomprénom', 'nomprenom',
  'nometprénom', 'nometprenom', 'nomdenaissance', 'nomdusage', 'patient',
  'patiente', 'résident', 'resident', 'résidente', 'residente', 'salarié',
  'salarie', 'salariée', 'salariee', 'bénéficiaire', 'beneficiaire', //
};
const _entetesDeNumeros = {'chambre', 'lit', 'matricule'};
const _entetesDeMedecin = {'médecin', 'medecin', 'médecintraitant'};
final _civilite = RegExp(r'^(Dr|Pr|M\.|Mme)\.? ');

final _nonLettres = RegExp(r'[^\p{L}]', unicode: true);

/// Une case de la colonne de naissance ne porte qu'une date : un nom écrit là
/// ne serait plus masqué par voisinage.
final _dateSeule = RegExp(
    r'^(\d{4}|\d{4}-\d{2}-\d{2}|\d{1,2} ?[./ -] ?\d{1,2} ?[./ -] ?(\d{4}|\d{2})|'
    r'\d{1,2}(er)? (janvier|février|fevrier|mars|avril|mai|juin|juillet|août|'
    r'aout|septembre|octobre|novembre|décembre|decembre) \d{4})$',
    caseSensitive: false);

/// Vrai si [rangees] est une liste à colonne de naissance que la mise en
/// rangées protège sans rien découvrir.
///
/// Aplati, un tableau masque par voisinage des noms que ses rangées laissent
/// lire. La règle est donc étroite : l'en-tête est la première rangée non vide,
/// faite des seuls en-têtes connus dont un de naissance ; chaque rangée a sa
/// largeur, sans case à deux-points ; sous la naissance une date seule, sous un
/// nom aucun chiffre, sous « Chambre », « Lit » ou « Matricule » un chiffre,
/// sous « Médecin » une civilité. Une date au moins est exigée.
bool _listeDeNaissances(List<List<({String texte, int n})>> rangees) {
  bool vide(List<({String texte, int n})> r) => r.every((c) => c.texte.isEmpty);
  var i = 0;
  while (i < rangees.length && vide(rangees[i])) {
    i++;
  }
  if (i == rangees.length) return false;
  final titres = <int, String>{};
  var largeur = 0;
  for (final entete in rangees[i]) {
    final titre = entete.texte.toLowerCase().replaceAll(_nonLettres, '');
    if (!_entetesDeNaissance.contains(titre) &&
        !_entetesDeNoms.contains(titre) &&
        !_entetesDeNumeros.contains(titre) &&
        !_entetesDeMedecin.contains(titre)) {
      return false;
    }
    titres[largeur] = titre;
    largeur += entete.n;
  }
  var datee = false;
  for (final rangee in rangees.skip(i + 1)) {
    if (vide(rangee)) continue;
    var position = 0;
    for (final c in rangee) {
      final titre = titres[position];
      position += c.n;
      if (c.texte.isEmpty) continue;
      if (c.texte.contains(':')) return false;
      if (_entetesDeNoms.contains(titre) && _chiffre.hasMatch(c.texte)) {
        return false;
      }
      if (_entetesDeNumeros.contains(titre) && !_chiffre.hasMatch(c.texte)) {
        return false;
      }
      if (_entetesDeMedecin.contains(titre) && !_civilite.hasMatch(c.texte)) {
        return false;
      }
      if (_entetesDeNaissance.contains(titre)) {
        if (!_dateSeule.hasMatch(c.texte)) return false;
        datee = true;
      }
    }
    if (position != largeur) return false;
  }
  return datee;
}

/// Liste placée dans un encadré, un tableau d'une cellule (P2-1750).
///
/// Aplatie dans sa cellule, elle sortait sur une seule ligne : ses en-têtes ne
/// valaient plus, et toutes ses dates de naissance partaient en clair. Elle est
/// écrite en rangées et en cellules **seulement** si quatre conditions tiennent :
/// la cellule qui la porte est seule dans sa rangée, elle ne porte aucun autre
/// texte, le tableau imbriqué a deux rangées et deux colonnes au moins, et il a
/// une colonne de date de naissance ([_listeDeNaissances]).
///
/// Partout ailleurs la sortie est inchangée : sortie de sa cellule, une liste
/// perdait la colonne « Nom » ou l'étiquette « Patient : » qui masquait ses
/// noms.
class TableauxImbriques {
  var _profondeur = 0;
  var _cellulesDeLaRangee = 0;
  // Listes de la cellule extérieure en cours : leurs bornes dans son texte.
  final _listes =
      <({int debut, int fin, List<List<({int debut, int fin, int n})>> r})>[];
  var _rangees = <List<({int debut, int fin, int n})>>[];
  var _rangee = <({int debut, int fin, int n})>[];
  var _debutTableau = 0;
  var _debutCellule = 0;
  var _colonnes = 1;
  ({String brut, String lignes})? _reserve;

  /// Caractères retenus ici, à compter dans le plafond de longueur.
  int get enAttente => _reserve?.lignes.length ?? 0;

  void ouvreTableau(int position) {
    if (++_profondeur != 1) return;
    _debutTableau = position;
    _rangees = [];
    _rangee = [];
  }

  void fermeTableau(int position) {
    if (_profondeur == 0 || _profondeur-- != 1) return;
    if (_rangees.length < 2 ||
        !_rangees.any((r) => r.length > 1 || r.single.n > 1)) {
      return;
    }
    _listes.add((debut: _debutTableau, fin: position, r: _rangees));
  }

  void ouvreCellule(int position, {bool vide = false, int colonnes = 1}) {
    if (_profondeur != 1) return;
    _debutCellule = position;
    _colonnes = colonnes;
    if (vide) fermeCellule(position);
  }

  /// Nombre de colonnes que couvre la cellule ouverte.
  void fusion(int colonnes) {
    if (_profondeur == 1) _colonnes = colonnes;
  }

  void fermeCellule(int position) {
    if (_profondeur != 1) return;
    _rangee.add((debut: _debutCellule, fin: position, n: _colonnes));
  }

  void fermeRangee() {
    if (_profondeur != 1 || _rangee.isEmpty) return;
    _rangees.add(_rangee);
    _rangee = [];
  }

  /// Ouverture d'une cellule extérieure : rend le texte, gardé tel quel, de la
  /// cellule mise en réserve, qui n'était donc pas seule dans sa rangée.
  String? ouvreCelluleExterieure() {
    _cellulesDeLaRangee++;
    _listes.clear();
    _profondeur = 0;
    final brut = _reserve?.brut;
    _reserve = null;
    return brut;
  }

  /// Fermeture d'une cellule extérieure de texte [brut]. Vrai si elle est mise
  /// en réserve : l'appelant ne l'écrit pas.
  bool reserve(StringBuffer cellule) {
    if (_cellulesDeLaRangee != 1 || _listes.isEmpty) return false;
    final brut = cellule.toString();
    final lignes = <String>[];
    var lu = 0;
    for (final liste in _listes) {
      if (brut.substring(lu, liste.debut).trim().isNotEmpty) return false;
      lu = liste.fin;
      final rangees = [
        for (final rangee in liste.r)
          [
            for (final c in rangee)
              (
                texte: brut
                    .substring(c.debut, c.fin)
                    .replaceAll(_blancs, ' ')
                    .trim(),
                n: c.n
              )
          ]
      ];
      if (!_listeDeNaissances(rangees)) return false;
      lignes.add(rangees
          .map((r) => r.map((c) => c.texte + '\t' * (c.n - 1)).join('\t'))
          .join('\n'));
    }
    if (brut.substring(lu).trim().isNotEmpty) return false;
    _reserve = (
      brut: brut.replaceAll(_blancs, ' ').trim(),
      lignes: lignes.join('\n\n'),
    );
    return true;
  }

  /// Fin d'une rangée extérieure : rend les lignes d'une cellule restée seule.
  String? finRangeeExterieure() {
    final lignes = _reserve?.lignes;
    _reserve = null;
    _cellulesDeLaRangee = 0;
    return lignes;
  }
}

/// Lève [ExtractedTextTooLong] dès que le texte produit (cellule en cours
/// comprise) dépasse [maxChars] caractères (P2-742).
///
/// [surTexteEcarte] est appelé quand du texte supprimé ou déplacé est écarté,
/// sans le recevoir : aucune valeur ne sort d'ici.
String extractDocxPlainText(String documentXml,
    {int maxChars = maxSafeExtractedChars, void Function()? surTexteEcarte}) {
  final buffer = StringBuffer();
  // Contenu de la cellule de tableau courante (P2-65) : les paragraphes, tabulations
  // et sauts de ligne d'une cellule deviennent des espaces, pour que la rangée
  // tienne sur une ligne (cellules séparées par une tabulation).
  final cellule = StringBuffer();
  final imbriques = TableauxImbriques();
  var cursor = 0;
  var inTextRun = false;
  var celluleDepth = 0;
  var span = 1;
  var tabsEnAttente = 0;
  var nonLuDepth = 0;
  // Zone de texte ouverte dont rien n'est encore écrit (P2-1315).
  var zoneASeparer = false;
  // Image rencontrée depuis le dernier texte (P2-1339), et dernier caractère de
  // ce texte, vide après un blanc.
  var image = false;
  var dernier = '';

  for (final match in balisesXml(documentXml)) {
    if (inTextRun && nonLuDepth == 0) {
      final brut = documentXml.substring(cursor, match.start);
      verifieLongueur(
          brut,
          maxChars -
              buffer.length -
              imbriques.enAttente -
              (celluleDepth > 0 ? cellule.length : 0));
      final cible = celluleDepth > 0 ? cellule : buffer;
      if (zoneASeparer && brut.isNotEmpty) {
        cible.write(celluleDepth > 0 ? ' ' : '\n');
        zoneASeparer = false;
        dernier = '';
      }
      final lu = _decodeXmlEntities(brut);
      if (lu.isNotEmpty) {
        if (image && separeImage(dernier, lu)) {
          cible.write(' ');
        }
        image = false;
        dernier = lu[lu.length - 1].trim().isEmpty ? '' : lu[lu.length - 1];
      }
      cible.write(lu);
    }

    final tag = match.group(0)!;
    final nom = _tagName(tag);
    // Texte d'un passage supprimé (`w:delText`) ou déplacé (`w:t` sous
    // `w:moveFrom`) : des blancs seuls ne disent rien (P2-1442).
    if (surTexteEcarte != null &&
        (_isClosingTag(tag, 'w:delText') ||
            nonLuDepth > 0 && _isClosingTag(tag, 'w:t')) &&
        documentXml.substring(cursor, match.start).trim().isNotEmpty) {
      surTexteEcarte();
    }
    // La balise vide (`<w:del/>` d'une marque de paragraphe) n'ouvre rien.
    if ((nom == 'w:del' || nom == 'w:moveFrom') && !tag.endsWith('/>')) {
      if (!tag.startsWith('</')) {
        nonLuDepth++;
      } else if (nonLuDepth > 0) {
        nonLuDepth--;
      }
    }
    if (nonLuDepth > 0) {
      cursor = match.end;
      continue;
    }
    if (_isOpeningTag(tag, 'w:t')) {
      inTextRun = true;
    } else if (_isClosingTag(tag, 'w:t')) {
      inTextRun = false;
    } else if (_images.contains(nom)) {
      image = true;
    } else if (nom == 'w:txbxContent') {
      zoneASeparer = !tag.startsWith('</') && !tag.endsWith('/>');
    } else if (_isStandaloneTag(tag, 'w:noBreakHyphen')) {
      (celluleDepth > 0 ? cellule : buffer).write('-');
      dernier = '-';
    } else if (_isStandaloneTag(tag, 'w:tab') ||
        _isStandaloneTag(tag, 'w:ptab')) {
      (celluleDepth > 0 ? cellule : buffer)
          .write(celluleDepth > 0 ? ' ' : '\t');
      dernier = '';
    } else if (_isStandaloneTag(tag, 'w:br') || _isStandaloneTag(tag, 'w:cr')) {
      (celluleDepth > 0 ? cellule : buffer)
          .write(celluleDepth > 0 ? ' ' : '\n');
      dernier = '';
    } else if (_isClosingTag(tag, 'w:p')) {
      (celluleDepth > 0 ? cellule : buffer)
          .write(celluleDepth > 0 ? ' ' : '\n');
      dernier = '';
    } else if (_tagName(tag) == 'w:tc' && !tag.startsWith('</')) {
      final vide = tag.endsWith('/>');
      if (celluleDepth == 0) {
        // Zone de texte qui commence par un tableau : la cellule est nettoyée
        // de ses blancs, la séparation se pose avant elle.
        if (zoneASeparer) {
          buffer.write('\n');
          zoneASeparer = false;
        }
        buffer.write(imbriques.ouvreCelluleExterieure() ?? '');
        buffer.write('\t' * tabsEnAttente);
        tabsEnAttente = 0;
        cellule.clear();
        span = 1;
      } else {
        imbriques.ouvreCellule(cellule.length, vide: vide);
      }
      if (vide) {
        if (celluleDepth == 0) tabsEnAttente = 1;
      } else {
        celluleDepth++;
      }
    } else if (celluleDepth > 0 && _isStandaloneTag(tag, 'w:gridSpan')) {
      final n =
          int.tryParse(RegExp(r'w:val="(\d+)"').firstMatch(tag)?[1] ?? '');
      if (n != null && n > 1) {
        if (celluleDepth == 1) {
          span = n > 64 ? 64 : n;
        } else {
          imbriques.fusion(n > 64 ? 64 : n);
        }
      }
    } else if (celluleDepth > 0 && _isOpeningTag(tag, 'w:tbl')) {
      imbriques.ouvreTableau(cellule.length);
    } else if (celluleDepth > 0 && _isClosingTag(tag, 'w:tbl')) {
      imbriques.fermeTableau(cellule.length);
    } else if (_isClosingTag(tag, 'w:tc') && celluleDepth > 0) {
      if (celluleDepth == 1) {
        if (!imbriques.reserve(cellule)) {
          buffer.write(cellule.toString().replaceAll(_blancs, ' ').trim());
        }
        tabsEnAttente = span;
      } else {
        imbriques.fermeCellule(cellule.length);
        cellule.write(' ');
      }
      celluleDepth--;
    } else if (_isClosingTag(tag, 'w:tr')) {
      if (celluleDepth > 0) {
        imbriques.fermeRangee();
        cellule.write(' ');
      } else {
        final liste = imbriques.finRangeeExterieure();
        if (liste != null) {
          buffer.write(liste);
        } else {
          buffer.write('\t' * (tabsEnAttente > 0 ? tabsEnAttente - 1 : 0));
        }
        buffer.write('\n');
        tabsEnAttente = 0;
      }
    }

    final enCours = celluleDepth > 0 ? cellule.length : 0;
    if (buffer.length + enCours + imbriques.enAttente > maxChars) {
      throw const ExtractedTextTooLong();
    }

    cursor = match.end;
  }

  // Rangée jamais fermée : le texte gardé en réserve n'est pas perdu.
  buffer.write(imbriques.finRangeeExterieure() ?? '');
  return buffer.toString();
}

/// Blancs d'ASCII seuls (pas l'espace insécable : une cellule garde les siennes).
final RegExp _blancs = RegExp(r'[ \t\r\n]+');

bool _isOpeningTag(String tag, String name) =>
    !tag.startsWith('</') && !tag.endsWith('/>') && _tagName(tag) == name;

bool _isClosingTag(String tag, String name) =>
    tag.startsWith('</') && _tagName(tag) == name;

/// Balise vide (`<w:tab/>`, éventuellement avec attributs), jamais une
/// balise fermante.
bool _isStandaloneTag(String tag, String name) =>
    !tag.startsWith('</') && _tagName(tag) == name;

String _tagName(String tag) {
  var s = tag.startsWith('</') ? tag.substring(2) : tag.substring(1);
  if (s.endsWith('/>')) {
    s = s.substring(0, s.length - 2);
  } else if (s.endsWith('>')) {
    s = s.substring(0, s.length - 1);
  }
  final boundary = s.indexOf(RegExp(r'[\s/]'));
  return (boundary == -1 ? s : s.substring(0, boundary)).trim();
}

String _decodeXmlEntities(String text) {
  if (!text.contains('&')) return text;
  return text.replaceAllMapped(_entityPattern, (match) {
    final token = match.group(1)!;
    switch (token) {
      case 'amp':
        return '&';
      case 'lt':
        return '<';
      case 'gt':
        return '>';
      case 'quot':
        return '"';
      case 'apos':
        return "'";
    }
    if (token.startsWith('#x') || token.startsWith('#X')) {
      return String.fromCharCode(int.parse(token.substring(2), radix: 16));
    }
    return String.fromCharCode(int.parse(token.substring(1)));
  });
}
