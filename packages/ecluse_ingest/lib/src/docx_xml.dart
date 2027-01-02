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
///   même nombre de colonnes ; un tableau imbriqué reste dans la cellule parente.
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

/// Repère, dans un tableau placé dans un autre tableau, une colonne de naissance
/// datée (P2-1806).
///
/// Pourquoi refuser : un tableau imbriqué sort sur une seule ligne, l'en-tête
/// « Date de naissance » ne vaut plus pour les rangées et 68 à 77 % des dates
/// partaient en clair, noms masqués, donc avec un aperçu qui a l'air protégé
/// (spec P2-1791). Réécrire la liste en rangées démasquait des noms (P2-1750).
///
/// Une fiche « étiquette | valeur » n'est pas visée : la date y est sur la
/// rangée de son intitulé, et les détecteurs la lisent.
final class GardeListeEncadree {
  final List<_TableauLu> _tableaux = [];

  /// En-tête fermé sans aucune rangée de données (P2-1825) : il vaut pour le
  /// tableau encadré suivant, s'il a la même largeur.
  _TableauLu? _enTeteOrphelin;

  /// Vrai dans un tableau imbriqué : ailleurs il n'y a rien à retenir.
  bool get _imbrique => _tableaux.length > 1;

  void ouvreTableau() => _tableaux.add(_TableauLu());

  void fermeTableau() {
    if (_tableaux.isEmpty) return;
    final ferme = _tableaux.removeLast();
    if (ferme.colonnes.isNotEmpty && !ferme.donnees) _enTeteOrphelin = ferme;
    if (_tableaux.isEmpty) _enTeteOrphelin = null;
  }

  /// La rangée en cours a une cellule fusionnée : ses colonnes ne sont plus
  /// sûres, aucune date n'y est tolérée (P2-1825).
  void fusion() {
    if (_imbrique) _tableaux.last.fusion = true;
  }

  void ouvreCellule() {
    if (_imbrique) _tableaux.last.cellule = StringBuffer();
  }

  /// [texte] de la cellule en cours, déjà décodé. Un blanc sépare deux
  /// paragraphes ; les morceaux d'un même mot sont recollés.
  void texte(String texte) {
    if (_imbrique) _tableaux.last.cellule?.write(texte);
  }

  void fermeCellule() {
    if (!_imbrique) return;
    final tableau = _tableaux.last;
    tableau.rangee.add(tableau.cellule?.toString().trim() ?? '');
    tableau.cellule = null;
  }

  /// Lève [ListeEncadreeADates] dès qu'une rangée date la colonne de naissance
  /// d'un en-tête lu plus haut.
  void fermeRangee() {
    if (!_imbrique) return;
    final tableau = _tableaux.last;
    final rangee = tableau.rangee;
    final orphelin = _enTeteOrphelin;
    if (orphelin != null && tableau.colonnes.isEmpty) {
      _enTeteOrphelin = null;
      if (orphelin.largeur == rangee.length) {
        tableau.colonnes.addAll(orphelin.colonnes);
        tableau.largeur = orphelin.largeur;
        tableau.titres = orphelin.titres;
        tableau.douteuses.addAll(orphelin.douteuses);
        tableau.enTeteSansDate = orphelin.enTeteSansDate;
      }
    }
    final datees = [for (final c in rangee) _date.hasMatch(c)];
    final fusion = tableau.fusion;
    tableau.fusion = false;
    // Même largeur que l'en-tête, sans fusion, et case de naissance sans date :
    // rien n'est décalé. La date d'une autre colonne n'est tolérée que si son
    // intitulé la dit autre (« Entrée le ») : sous « Date » ou « (suite) », ce
    // peut être la naissance (P2-1825). Sous « Nom / Acte de naissance », la
    // case porte un nom ou « oui » : seule une date y compte.
    final caseSansDate = !fusion &&
        rangee.length == tableau.largeur &&
        tableau.colonnes
            .every((i) => i < rangee.length && _sansDate.hasMatch(rangee[i]));
    for (var i = 0; i < datees.length; i++) {
      // Sous un en-tête sans aucune date, une date ailleurs que sous
      // l'intitulé compte aussi : une fusion décale les colonnes.
      if (datees[i] &&
          (tableau.colonnes.contains(i) ||
              tableau.douteuses.contains(i) ||
              tableau.enTeteSansDate &&
                  !(caseSansDate && _ditAutreDate(tableau.titres[i])))) {
        throw const ListeEncadreeADates();
      }
    }
    var enTete = false;
    for (var i = 0; i < rangee.length; i++) {
      if (datees[i]) continue;
      if (_intituleDeNaissance(rangee[i])) {
        enTete = true;
        tableau.colonnes.add(i);
        if (!datees.contains(true)) tableau.enTeteSansDate = true;
      } else if (rangee[i].length <= 60 &&
          _peutEtreSansDate.hasMatch(rangee[i])) {
        enTete = true;
        tableau.douteuses.add(i);
        if (!datees.contains(true)) tableau.enTeteSansDate = true;
      }
    }
    if (enTete) {
      // Deux en-têtes de largeurs différentes : l'alignement n'est plus sûr,
      // aucune date n'est plus tolérée hors de la colonne.
      tableau.largeur =
          !fusion && (tableau.largeur == 0 || tableau.largeur == rangee.length)
              ? rangee.length
              : -1;
      tableau.titres = List.of(rangee);
    }
    if (!enTete &&
        tableau.colonnes.isNotEmpty &&
        rangee.any((c) => c.isNotEmpty)) {
      tableau.donnees = true;
    }
    rangee.clear();
  }

  /// Un « nom de naissance » retiré, il reste parfois « né le » ou « DOB » :
  /// l'intitulé porte alors bien des dates.
  static bool _intituleDeNaissance(String c) =>
      c.length <= 60 &&
      _naissance.hasMatch(c) &&
      (_motDeDate.hasMatch(c) ||
          _naissance.hasMatch(c
              .replaceAll(_autreNaissance, ' ')
              .replaceAll(_peutEtreSansDate, ' ')));

  static bool _ditAutreDate(String titre) =>
      _autreDate.hasMatch(titre) && !_indiceDeNaissance.hasMatch(titre);

  /// « Entrée / DN », « Entrée (née) » : la date peut être la naissance.
  static final RegExp _indiceDeNaissance = RegExp(
      r'(?<!\p{L})(?:naiss\p{L}*|ddn|d\.d\.n|dob|dn|d\.n|n[ée](?:\(e\)|e)?)'
      r'(?!\p{L})',
      caseSensitive: false,
      unicode: true);

  /// Intitulés d'une date qui n'est pas la naissance.
  static final RegExp _autreDate = RegExp(
      r'(?<!\p{L})(?:entrée|sortie|admission|admise?|reçue?|arrivée|départ|'
      r'signature|signée?|consultation|visite|rendez-vous|rdv|début|fin|'
      r'échéance|inclusion|hospitalisation)(?!\p{L})',
      caseSensitive: false,
      unicode: true);

  static final RegExp _motDeDate = RegExp(r'(?<!\p{L})(?:date|ddn)(?!\p{L})',
      caseSensitive: false, unicode: true);

  /// Ce qu'écrit une case de naissance sans date complète.
  static final RegExp _sansDate = RegExp(
      r'^(?:inconnue?|à[\s\u00A0]+(?:compléter|préciser|vérifier)|'
      r'non[\s\u00A0]+(?:communiquée?|renseignée?|connue?|précisée?)|'
      r'nc|nd|n/a|voir[\s\u00A0]+(?:le[\s\u00A0]+)?dossier|oui|non|'
      r'(?:19|20)\d\d|[x?./\-–— ]*)$',
      caseSensitive: false,
      unicode: true);

  static final RegExp _naissance = RegExp(
      r'(?<!\p{L})(?:naissance|ddn|d\.d\.n|dob|n[ée](?:\(e\)|e)?[\s\u00A0]+le|'
      r'date(?:[\s\u00A0]+de)?[\s\u00A0]+naiss?|birth[\s\u00A0]*date|'
      r'date[\s\u00A0]+of[\s\u00A0]+birth)'
      r'(?!\p{L})|^n[ée](?:\(e\)|e)?$|^birth$',
      caseSensitive: false,
      unicode: true);

  /// « Lieu de naissance », « Poids de naissance » : pas une colonne de dates.
  static final RegExp _autreNaissance = RegExp(
      r'(?<!\p{L})(?:lieu|ville|commune|pays|département|poids|taille)'
      r'[\s\u00A0]+de[\s\u00A0]+naissance',
      caseSensitive: false,
      unicode: true);

  /// « Acte de naissance », « Sexe à la naissance » : une date dessous peut
  /// être la naissance ; ailleurs, seul un intitulé d'une autre date
  /// (« Reçu le ») la dispense.
  static final RegExp _peutEtreSansDate = RegExp(
      r'(?<!\p{L})(?:nom|prénom|sexe|terme|acte|extrait|certificat)'
      r'[\s\u00A0]+(?:de|à[\s\u00A0]+la)[\s\u00A0]+naissance',
      caseSensitive: false,
      unicode: true);

  /// « 13/01/1933 », « 1933-01-13 », « 12 mars 1950 », « 12.III.50 ».
  static final RegExp _date = RegExp(
      r'\d{1,2}\s?[./-]\s?(?:\d{1,2}|[IVX]{1,4})\s?[./-]\s?\d{2}'
      // Avec plus de blancs, l'année entière : « v 3 .  4 .  12 » n'en est pas.
      r'|\d{1,2}\s{0,3}[./-]\s{0,3}(?:\d{1,2}|[IVX]{1,4})\s{0,3}[./-]\s{0,3}'
      r'(?:19|20)\d\d'
      r'|\d{4}-\d{2}-\d{2}'
      r'|\d{1,2}(?:er)?\s+(?:janv|févr|fevr|mars|avr|mai|juin|juil|ao[uû]t|sept'
      r'|oct|nov|déc|dec)\p{L}{0,6}\.?\s+\d{2}',
      caseSensitive: false,
      unicode: true);
}

final class _TableauLu {
  final Set<int> colonnes = {};

  /// Colonnes « Acte de naissance », « Nom de naissance »…
  final Set<int> douteuses = {};

  /// Cases de la dernière rangée d'en-tête.
  List<String> titres = const [];
  final List<String> rangee = [];
  StringBuffer? cellule;
  bool enTeteSansDate = false;

  /// La rangée en cours a une cellule fusionnée.
  bool fusion = false;

  /// Nombre de cases de la rangée d'en-tête ; -1 si deux en-têtes diffèrent
  /// ou si l'en-tête est fusionné.
  int largeur = 0;

  /// Vrai dès qu'une rangée non vide suit l'en-tête.
  bool donnees = false;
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
  final encadres = GardeListeEncadree();

  for (final match in balisesXml(documentXml)) {
    if (inTextRun && nonLuDepth == 0) {
      final brut = documentXml.substring(cursor, match.start);
      verifieLongueur(brut,
          maxChars - buffer.length - (celluleDepth > 0 ? cellule.length : 0));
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
      encadres.texte(lu);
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
    if (_isOpeningTag(tag, 'w:tbl')) {
      encadres.ouvreTableau();
    } else if (_isClosingTag(tag, 'w:tbl')) {
      encadres.fermeTableau();
    } else if (_isOpeningTag(tag, 'w:t')) {
      inTextRun = true;
    } else if (_isClosingTag(tag, 'w:t')) {
      inTextRun = false;
    } else if (_images.contains(nom)) {
      image = true;
    } else if (nom == 'w:txbxContent') {
      zoneASeparer = !tag.startsWith('</') && !tag.endsWith('/>');
    } else if (_isStandaloneTag(tag, 'w:noBreakHyphen')) {
      encadres.texte('-');
      (celluleDepth > 0 ? cellule : buffer).write('-');
      dernier = '-';
    } else if (_isStandaloneTag(tag, 'w:tab') ||
        _isStandaloneTag(tag, 'w:ptab')) {
      encadres.texte(' ');
      (celluleDepth > 0 ? cellule : buffer)
          .write(celluleDepth > 0 ? ' ' : '\t');
      dernier = '';
    } else if (_isStandaloneTag(tag, 'w:br') || _isStandaloneTag(tag, 'w:cr')) {
      encadres.texte(' ');
      (celluleDepth > 0 ? cellule : buffer)
          .write(celluleDepth > 0 ? ' ' : '\n');
      dernier = '';
    } else if (_isClosingTag(tag, 'w:p')) {
      encadres.texte(' ');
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
        buffer.write('\t' * tabsEnAttente);
        tabsEnAttente = 0;
        cellule.clear();
        span = 1;
      }
      encadres.ouvreCellule();
      if (vide) {
        encadres.fermeCellule();
        if (celluleDepth == 0) tabsEnAttente = 1;
      } else {
        celluleDepth++;
      }
    } else if (_isStandaloneTag(tag, 'w:gridSpan')) {
      final n =
          int.tryParse(RegExp(r'w:val="(\d+)"').firstMatch(tag)?[1] ?? '');
      if (n != null && n > 1) {
        encadres.fusion();
        if (celluleDepth == 1) span = n > 64 ? 64 : n;
      }
    } else if (_isStandaloneTag(tag, 'w:gridBefore')) {
      encadres.fusion();
    } else if (_isClosingTag(tag, 'w:tc') && celluleDepth > 0) {
      encadres.fermeCellule();
      if (celluleDepth == 1) {
        buffer.write(cellule.toString().replaceAll(_blancs, ' ').trim());
        tabsEnAttente = span;
      } else {
        cellule.write(' ');
      }
      celluleDepth--;
    } else if (_isClosingTag(tag, 'w:tr')) {
      encadres.fermeRangee();
      if (celluleDepth > 0) {
        cellule.write(' ');
      } else {
        buffer.write('\t' * (tabsEnAttente > 0 ? tabsEnAttente - 1 : 0));
        buffer.write('\n');
        tabsEnAttente = 0;
      }
    }

    final enCours = celluleDepth > 0 ? cellule.length : 0;
    if (buffer.length + enCours > maxChars) {
      throw const ExtractedTextTooLong();
    }

    cursor = match.end;
  }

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
