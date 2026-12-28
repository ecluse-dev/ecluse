import 'dart:convert';
import 'dart:typed_data';

import '../ingest_result.dart';
import 'pdf_graphics_source.dart';
import 'pdf_text_source.dart';

/// Plafonds et seuils de départ (spec P1-09 §3-4), à recalibrer sur
/// `bench/pdf/`. Valeurs de départ proposées, pas des mesures.
final class PdfLimits {
  const PdfLimits({
    this.maxBytes = 50 * 1024 * 1024,
    this.maxPages = 200,
    this.timeout = const Duration(seconds: 30),
    this.minAlnumPerTextPage = 20,
    this.maxStrayRatio = 0.05,
    this.minLetterDigitRatio = 0.5,
  });

  /// Taille du fichier (50 Mo, comme `maxSafeZipEntryBytes`).
  final int maxBytes;

  /// Nombre de pages au-delà duquel le document est refusé.
  final int maxPages;

  /// Durée d'extraction. Vérifiée **entre** les pages : une seule page ne
  /// peut pas être interrompue (extraction synchrone).
  final Duration timeout;

  /// Caractères alphanumériques à partir desquels une page « a du texte ».
  final int minAlnumPerTextPage;

  /// Part maximale de caractères parasites (U+FFFD, zone privée, contrôle,
  /// ou hors du jeu attendu d'un texte français) dans le texte d'une page.
  final double maxStrayRatio;

  /// Part minimale de lettres/chiffres parmi les caractères non blancs.
  final double minLetterDigitRatio;
}

// Motifs de refus : constantes stables, reprises dans bench/pdf/expected.json.
const String pdfRefusalNoText = 'sans_texte';
const String pdfRefusalPartial = 'partiellement_numerise';
const String pdfRefusalUnreadableText = 'texte_illisible';
const String pdfRefusalEncrypted = 'chiffre';
const String pdfRefusalMalformed = 'malforme';
const String pdfRefusalTooManyPages = 'plafond_pages';
const String pdfRefusalTooLarge = 'plafond_taille';
const String pdfRefusalTooSlow = 'plafond_duree';
const String pdfRefusalOcrLayer = 'numerise_couche_ocr';
const String pdfRefusalUnsupportedFilter = 'filtre_non_pris_en_charge';
const String pdfRefusalTooDeep = 'imbrication_excessive';
const String pdfRefusalType3CitesResource = 'type3_ressource_citee';
const String pdfRefusalSoftMaskText = 'texte_masque_souple';
const String pdfRefusalTooManyFormRuns = 'plafond_executions_formulaires';
const String pdfRefusalTooManyOperators = 'plafond_operateurs';

/// Texte affiché en taille de police nulle, ou avant toute police, que la
/// bibliothèque n'extrait pas (P2-587, règle 4 : refus plutôt que perte).
const String pdfRefusalZeroSizeText = 'texte_taille_nulle';

/// Refus d'un PDF : [code] est le motif stable, [reason] le message affiché.
IngestRefused _refuse(String code, String message) =>
    IngestRefused(message, code: code);

/// Ingère un PDF. Principe (spec P1-09 §3) : accepté seulement si l'on peut
/// affirmer que **tout son contenu informatif est du texte lu** ; sinon le
/// document entier est refusé avec un motif. Jamais un texte vide.
///
/// [source] et [limits] sont injectables pour les tests ; [clock] aussi
/// (aucun test ne dépend de l'heure réelle).
IngestResult ingestPdf(
  List<int> bytes, {
  PdfTextSource source = const PdfGraphicsTextSource(),
  PdfLimits limits = const PdfLimits(),
  Stopwatch? clock,
}) {
  if (bytes.length > limits.maxBytes) {
    return _refuse(
      pdfRefusalTooLarge,
      'PDF trop volumineux (plafond : ${limits.maxBytes ~/ (1024 * 1024)} Mo) : '
      'document refusé.',
    );
  }
  final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);

  final structure = _checkStructure(data);
  if (structure != null) return structure;

  final watch = clock ?? (Stopwatch()..start());

  final PdfOpenDocument doc;
  try {
    doc = source.open(data);
  } on PdfSourceException catch (e) {
    return e.encrypted ? _encrypted() : _malformed();
  }
  if (doc.isEncrypted) return _encrypted();

  final int pageCount;
  try {
    pageCount = doc.pageCount;
  } catch (_) {
    return _malformed();
  }
  if (pageCount > limits.maxPages) {
    return _refuse(
      pdfRefusalTooManyPages,
      'PDF de $pageCount pages (plafond : ${limits.maxPages}) : document '
      'refusé.',
    );
  }
  if (pageCount == 0) {
    // Pas de page, donc pas de scan : le journal ne doit pas dire `pdf_image`
    // (P2-699). Un document sans page est un fichier illisible.
    return _refuse(
      pdfRefusalUnreadableText,
      'PDF sans page : rien n\'a pu être lu, document refusé.',
    );
  }
  // Recoupement (P2-28) : un PDF abîmé peut perdre des pages dans l'arbre des
  // pages sans qu'aucune erreur ne se déclare. Si le fichier contient plus
  // d'objets « page » en clair que de pages atteignables, on ne peut pas
  // affirmer que tout le contenu est lu : refus. Limite : un PDF mis à jour par
  // ajout (versions successives d'une même page) peut aussi donner un écart ;
  // c'est un refus explicite, pas une perte silencieuse.
  final declared = _pageObjectCount(data);
  if (declared > pageCount) {
    return _malformed();
  }

  final texts = <String>[];
  final textPages = <int>[]; // numéro de page de chaque élément de [texts]
  final pagesWithoutText = <int>[]; // numéros de page, à partir de 1
  final imageOnTextPages = <int>[];
  final doubtfulPages = <int>[];
  var blankPages = 0;

  for (var i = 0; i < pageCount; i++) {
    if (watch.elapsed > limits.timeout) return _tooSlow(limits);
    final PdfPageInfo page;
    try {
      page = doc.page(i);
    } on PdfDecodedTooLarge {
      return _refuse(
        pdfRefusalTooLarge,
        'Contenu du PDF trop volumineux une fois décompressé (protection '
        'contre les bombes de décompression) : document refusé.',
      );
    } on PdfUnsupportedFilterParams {
      // Message fixe : ni le nom du paramètre ni sa valeur, lus dans le
      // fichier, ne sont cités (P2-460).
      return _refuse(
        pdfRefusalUnsupportedFilter,
        'PDF compressé avec des paramètres de décompression non pris en '
        'charge : document refusé.',
      );
    } on PdfNestingTooDeep {
      // Message fixe : aucune valeur lue dans le fichier (P2-466).
      return _refuse(
        pdfRefusalTooDeep,
        'PDF dont les éléments s\'imbriquent sur plus de huit niveaux : '
        'Écluse ne peut pas affirmer en avoir lu tout le texte. Document '
        'refusé.',
      );
    } on PdfType3CitesResource {
      // Message fixe : ni le nom de la police ni celui de la ressource,
      // lus dans le fichier, ne sont cités (P2-498).
      return _refuse(
        pdfRefusalType3CitesResource,
        'PDF dont une police Type3 dessine ses caractères avec d\'autres '
        'éléments du document (police, formulaire, motif…) : Écluse ne '
        'peut pas affirmer en avoir lu tout le texte. Document refusé.',
      );
    } on PdfSoftMaskText {
      // Message fixe : aucune valeur lue dans le fichier (P2-518).
      return _refuse(
        pdfRefusalSoftMaskText,
        'PDF dont du texte sert de masque de transparence : la bibliothèque '
        'ne le lit pas comme texte de la page, Écluse ne peut pas affirmer '
        'en avoir lu tout le texte. Document refusé.',
      );
    } on PdfTooManyFormRuns {
      // Message fixe : ni le nombre d'exécutions ni le nom d'un formulaire,
      // lus dans le fichier, ne sont cités (P2-502).
      return _refuse(
        pdfRefusalTooManyFormRuns,
        'PDF dont les éléments graphiques se dessinent les uns les autres '
        'un trop grand nombre de fois (protection contre l\'épuisement de '
        'la mémoire) : document refusé.',
      );
    } on PdfUnbalancedRestore {
      // P2-592 : message fixe, aucune valeur lue dans le fichier.
      return _malformed();
    } on PdfTooManyOperators {
      // Message fixe : aucun nombre ni contenu lu dans le fichier (P2-503).
      return _refuse(
        pdfRefusalTooManyOperators,
        'PDF dont une page porte un nombre excessif d\'instructions de '
        'dessin (protection contre l\'épuisement de la mémoire) : document '
        'refusé.',
      );
    } catch (_) {
      return _malformed();
    }

    if (page.hasInvisibleText) {
      return _refuse(
        pdfRefusalOcrLayer,
        'PDF numérisé avec une couche de texte issue d\'une reconnaissance '
        'de caractères : Écluse ne traite pas les scans. Document refusé.',
      );
    }

    if (page.hasDoubtfulColumns) doubtfulPages.add(i + 1);

    if (page.hasSplitWords) {
      // Mot coupé en deux lignes par une colonne étroite : ses morceaux ne
      // seraient pas reconnus, et un patronyme partirait en clair (P2-1293).
      // Même code que le texte illisible : le texte est là, ses mots ne se
      // lisent pas. Message fixe, aucun mot du document.
      return _refuse(
        pdfRefusalUnreadableText,
        'PDF dont une colonne étroite coupe des mots en deux lignes : un nom '
        'ainsi coupé ne serait pas reconnu. Élargissez les colonnes, ou '
        'déposez le fichier d\'origine (tableur ou texte). Document refusé.',
      );
    }

    if (page.hasZeroSizeText) {
      return _refuse(
        pdfRefusalZeroSizeText,
        'PDF avec du texte affiché en taille de police nulle, que '
        'l\'extraction ne lit pas : document refusé.',
      );
    }

    final alnum = _alnumCount(page.text);
    final quality = _textQuality(page.text, limits);
    if (alnum >= limits.minAlnumPerTextPage) {
      if (!quality) {
        return _unreadable();
      }
      if (page.hasImage) imageOnTextPages.add(i + 1);
      texts.add(page.text);
      textPages.add(i);
    } else if (!page.hasContent) {
      blankPages++; // page blanche : ni texte, ni image, ni tracé
    } else if (page.text.trim().isNotEmpty && !page.hasImage && quality) {
      // Page courte mais entièrement textuelle (« Fin », numéro de page) :
      // rien n'y est resté non lu.
      texts.add(page.text);
      textPages.add(i);
    } else if (page.text.trim().isNotEmpty && !quality) {
      // Quelques caractères, mais parasites (U+FFFD, zone privée).
      return _unreadable();
    } else if (page.hasTextOperators &&
        page.text.trim().isEmpty &&
        !page.hasImage) {
      // La page affiche du texte mais l'extracteur n'en a rien tiré : police
      // sans table ToUnicode. Texte non vide ≠ texte lu, et ici il est vide.
      return _unreadable();
    } else {
      pagesWithoutText.add(i + 1);
    }
  }

  if (pagesWithoutText.isNotEmpty) {
    if (texts.isEmpty) {
      return _refuse(
        pdfRefusalNoText,
        'PDF sans texte exploitable (scan ou image) : Écluse ne traite pas '
        'les images. Document refusé. $_saisirAilleurs',
      );
    }
    return _refuse(
      pdfRefusalPartial,
      'PDF partiellement numérisé : les pages ${pagesWithoutText.join(', ')} '
      'ne contiennent pas de texte exploitable. Le document est refusé en '
      'entier.',
    );
  }
  if (texts.isEmpty) {
    return _refuse(
      pdfRefusalNoText,
      'PDF sans texte exploitable (aucune page lue) : document refusé. '
      '$_saisirAilleurs',
    );
  }

  // Le minuteur vaut aussi pour les éléments hors texte, qui reparcourent
  // toutes les pages (P2-430).
  bool expired() => watch.elapsed > limits.timeout;
  if (expired()) return _tooSlow(limits);
  final PdfExtras extras;
  try {
    extras = doc.extras(expired);
  } on PdfReadTooSlow {
    return _tooSlow(limits);
  }
  final text = _joinPages([for (final t in texts) _recolle(t)], textPages);
  // P2-1533 : sous des colonnes douteuses, une date de naissance n'est plus
  // rattachée à son en-tête et repartait en clair. Refus plutôt que lecture de
  // travers. Message fixe, aucun mot du document.
  // P2-1577 : même fuite sans colonnes douteuses, quand l'en-tête sort soudé.
  if (doubtfulPages.isNotEmpty && _naissancesEnRangees(text) ||
      _dateHorsColonneDeNaissance(text)) {
    return _refuse(
      pdfRefusalUnreadableText,
      'PDF avec des dates de naissance dans un tableau dont les colonnes ne '
      'se lisent pas sûrement : une date pourrait rester lisible. Document '
      'refusé. $_saisirAilleurs',
    );
  }
  return IngestedText(
    text: text,
    format: IngestFormat.pdf,
    warnings: [
      if (imageOnTextPages.isNotEmpty)
        'images_non_traitees:${imageOnTextPages.join(',')}',
      if (doubtfulPages.isNotEmpty)
        'colonnes_douteuses:${doubtfulPages.join(',')}',
      if (extras.hasMetadata) 'metadonnees_non_extraites',
      if (extras.hasAnnotations) 'annotations_non_extraites',
      if (extras.hasForms) 'formulaires_non_extraits',
      if (extras.hasJavaScript) 'javascript_ignore',
      if (blankPages > 0) 'pages_blanches:$blankPages',
    ],
  );
}

/// Texte du document : les pages séparées par une ligne vide, sauf quand un
/// tableau continue d'une page à la suivante (P2-1491). La détection referme
/// un tableau sur une ligne vide : les pages 2 et suivantes perdaient leur
/// en-tête, et des dates de naissance restaient en clair.
String _joinPages(List<String> texts, List<int> pages) {
  final out = StringBuffer();
  for (var i = 0; i < texts.length; i++) {
    if (i > 0) {
      final continues =
          pages[i] == pages[i - 1] + 1 && _tableGoesOn(texts[i - 1], texts[i]);
      out.write(continues ? '\n' : '\n\n');
    }
    out.write(texts[i]);
  }
  return out.toString();
}

final RegExp _motDeNaissance = RegExp(
    r'naissance|\bn[ée](?:\(e\)|e)?\s+le\b|\bddn\b',
    caseSensitive: false);
final RegExp _dateDansUneLigne =
    RegExp(r'\b(?:[0-9]{1,2}[/.-][0-9]{1,2}[/.-](?:[0-9]{4}|[0-9]{2})'
        r'|[0-9]{4}-[0-9]{2}-[0-9]{2})\b');

/// Le texte dit « naissance » et porte au moins deux rangées tabulées datées.
/// Une lettre qui donne une seule date de naissance n'est pas un tableau.
bool _naissancesEnRangees(String text) {
  if (!_motDeNaissance.hasMatch(text)) return false;
  var rangees = 0;
  for (final ligne in text.split('\n')) {
    if (ligne.contains('\t') && _dateDansUneLigne.hasMatch(ligne)) {
      if (++rangees == 2) return true;
    }
  }
  return false;
}

/// Libellés de colonne que la détection sait lire (`tableau_csv.dart`,
/// P2-78), sans accents ni ponctuation. Une cellule d'en-tête doit en être un
/// **entier** pour que la date de la colonne soit masquée.
const Set<String> _colonnesDeNaissance = {
  'datedenaissance', 'naissance', 'nele', 'neele', 'ddn', 'dn', 'dob',
  'datenaissance', 'datenaiss', 'datenais', 'dateofbirth', 'birthdate', //
};

/// Un libellé de date de naissance n'importe où dans une ligne. « Lieu de
/// naissance » ou « Nom de naissance » n'en sont pas.
final RegExp _libelleDeDate = RegExp(
    r'date\s+(?:de\s+)?naiss|\bn[ée](?:\(e\)|e)?\s+le\b|\bddn\b',
    caseSensitive: false);

String _cleDeColonne(String cellule) => cellule
    .toLowerCase()
    .replaceAll(RegExp('[éè]'), 'e')
    .replaceAll(RegExp('[^a-z]'), '');

/// Le libellé suivi de sa date : une donnée, pas un en-tête.
final RegExp _naissanceSuivieDUneDate = RegExp(
    r'(?:naissance|\bn[ée](?:\(e\)|e)?\s+le|\bddn)\b[\s:]*[0-9]',
    caseSensitive: false);

/// Une cellule qui est une date et rien d'autre : ce que la colonne coupée
/// masque (`_celluleDate` de la détection). Seuls les espaces sont rognés, comme
/// elle le fait.
final RegExp _dateSeule = RegExp(r'^ *(?:[0-9]{1,2}[/.-][0-9]{1,2}[/.-]'
    r'(?:[0-9]{4}|[0-9]{2})|[0-9]{4}-[0-9]{2}-[0-9]{2}) *\r?$');

/// Les deux coupures d'en-tête que la détection recolle (`tableau_csv.dart`,
/// P2-1391) : fin de la cellule du haut, puis ce que porte la ligne suivante.
const Map<String, String> _entetesCoupes = {
  'datede': 'naissance',
  'date': 'denaissance',
};

/// La clé que la détection calcule pour ces cellules (`_normalise`,
/// `tableau_csv.dart`) : « Dâte de » désigne sa colonne à elle aussi.
String _cleCoupee(String cellule) => cellule
    .toLowerCase()
    .replaceAll(RegExp('[àâä]'), 'a')
    .replaceAll(RegExp('[éèêë]'), 'e')
    .replaceAll(RegExp('[îï]'), 'i')
    .replaceAll(RegExp('[ôö]'), 'o')
    .replaceAll(RegExp('[ùûü]'), 'u')
    .replaceAll('ç', 'c')
    .replaceAll(RegExp('[^a-z]'), '');

/// Colonne de naissance d'un en-tête coupé sur [haut] et [bas], ou -1. Un
/// guillemet ou un point-virgule fait lire ces lignes autrement à la détection :
/// elles ne sont alors pas reconnues ici.
int _colonneCoupee(String haut, String bas) {
  final lignes = '$haut$bas';
  if (lignes.contains('"') || lignes.contains(';')) return -1;
  if (_dateDansUneLigne.hasMatch(lignes)) return -1;
  return _rangCoupe(haut, bas, '\t');
}

int _rangCoupe(String haut, String bas, String separateur) {
  if (!haut.contains(separateur) || haut.length > 400 || bas.length > 400) {
    return -1;
  }
  final titres = [for (final c in haut.split(separateur)) _cleCoupee(c)];
  final i = titres.indexWhere(_entetesCoupes.containsKey);
  if (i < 0) return -1;
  final suite = bas.split(separateur).map(_cleCoupee);
  return suite.contains(_entetesCoupes[titres[i]]) ? i : -1;
}

/// P2-1577 : une rangée tabulée porte une date sous un en-tête de naissance qui
/// ne la couvre pas. La détection ne rattache une date à sa colonne que si
/// l'en-tête a une cellule de naissance entière et la rangée autant de colonnes
/// que lui : sinon la date reste en clair. Un navigateur soude les dernières
/// cellules de l'en-tête à l'impression. Seules les rangées d'au moins trois
/// cellules comptent : en dessous, c'est un formulaire « libellé, valeur ».
bool _colonneNonCouvrante(String text) {
  List<String>? entete;
  var colonne = -1;
  for (final ligne in text.split('\n')) {
    if (ligne.trim().isEmpty) {
      entete = null;
      continue;
    }
    final cellules = ligne.split('\t');
    // Un en-tête soudé peut porter les dates de ses jours.
    if (!_dateDansUneLigne.hasMatch(ligne) ||
        ligne.contains('\t') &&
            _libelleDeDate.hasMatch(ligne) &&
            !_naissanceSuivieDUneDate.hasMatch(ligne)) {
      final i = cellules
          .indexWhere((c) => _colonnesDeNaissance.contains(_cleDeColonne(c)));
      if (i >= 0 || _libelleDeDate.hasMatch(ligne)) {
        entete = cellules;
        colonne = i;
      }
    } else if (entete != null && cellules.length >= 3) {
      final couverte = colonne >= 0 &&
          cellules.length == entete.length &&
          (cellules[colonne].trim().isEmpty ||
              _dateDansUneLigne.hasMatch(cellules[colonne]));
      if (!couverte) return true;
    }
  }
  return false;
}

/// P2-1597 : sous un en-tête coupé en deux lignes (LibreOffice), la détection
/// masque la colonne du haut, et [_colonneNonCouvrante] refusait à tort. Le
/// refus n'est levé que si chaque ligne du document est prouvée sans date
/// possible hors de cette colonne : une liste de formes de dates à refuser en
/// oublie toujours une (sonde de #2255), on liste donc ce qui est admis.
bool _prouveeSousEnteteCoupe(String text) {
  final lignes = [
    for (final l in text.split('\n'))
      l.endsWith('\r') ? l.substring(0, l.length - 1) : l,
  ];
  int? colonne;
  var largeur = 0;
  var ouvert = false;
  for (var n = 0; n < lignes.length; n++) {
    final ligne = lignes[n];
    if (ligne.contains('\r')) return false;
    final cellules = ligne.split('\t');
    final haut =
        n + 1 < lignes.length ? _colonneCoupee(ligne, lignes[n + 1]) : -1;
    if (haut >= 0) {
      // Tous les en-têtes coupés doivent désigner la même colonne.
      if (colonne != null && (haut != colonne || cellules.length != largeur)) {
        return false;
      }
      colonne = haut;
      largeur = cellules.length;
      ouvert = true;
      if (!_sansDatePossible(cellules) ||
          !_sansDatePossible(lignes[n + 1].split('\t'))) {
        return false;
      }
      n++;
      continue;
    }
    // Un en-tête coupé que la détection lirait autrement (autre séparateur,
    // guillemet, date) lui ferait masquer une autre colonne jusqu'au bout du
    // tableau.
    if (n + 1 < lignes.length &&
        const [';', '\t', '|', ',']
            .any((s) => _rangCoupe(ligne, lignes[n + 1], s) >= 0)) {
      return false;
    }
    // La détection referme le tableau sur une ligne d'une seule cellule, et
    // lit autrement une ligne à guillemet : plus rien n'est alors couvert.
    if (cellules.length < 2 || ligne.contains('"')) ouvert = false;
    if (ouvert && cellules.length == largeur && colonne! < largeur) {
      final date = cellules[colonne];
      if (date.trim().isEmpty || _dateSeule.hasMatch(date)) {
        cellules.removeAt(colonne);
      }
    }
    if (!_sansDatePossible(cellules)) return false;
  }
  return colonne != null;
}

/// Vrai si ces cellules ne peuvent pas porter une date de naissance : au plus
/// un nombre de cinq chiffres ou moins par cellule (chambre, matricule), deux
/// par ligne, et jamais avec un nom de mois.
bool _sansDatePossible(List<String> cellules) {
  var total = 0;
  var mois = false;
  for (final cellule in cellules) {
    final nombres = _nombre.allMatches(cellule).toList();
    if (nombres.length > 1) return false;
    if (nombres.any((m) => m[0]!.length > 5)) return false;
    total += nombres.length;
    mois = mois || _nomDeMois.hasMatch(cellule);
  }
  return total == 0 || total <= 2 && !mois;
}

/// Une suite de chiffres, de toute écriture (pleine chasse comprise).
final RegExp _nombre = RegExp(r'\p{Nd}+', unicode: true);

final RegExp _nomDeMois = RegExp(
    r'(?<!\p{L})(?:janv(?:ier)?|f[ée]vr?(?:ier)?|mars|avr(?:il)?|mai|juin|'
    r'juil(?:let)?|ao[ûu]t|sept(?:embre)?|oct(?:obre)?|nov(?:embre)?|'
    r'd[ée]c(?:embre)?)(?!\p{L})',
    caseSensitive: false,
    unicode: true);

bool _dateHorsColonneDeNaissance(String text) =>
    _colonneNonCouvrante(text) && !_prouveeSousEnteteCoupe(text);

/// Un morceau de cellule repliée : des mots seuls, courts.
final RegExp _morceauDeCellule =
    RegExp(r"^\p{L}[\p{L}\p{M}'’ -]{0,39}$", unicode: true);

/// P2-1533 : une cellule de nom repliée sort sur une ou deux lignes sans
/// tabulation, suivies du reste de sa rangée qui commence par une tabulation.
/// La première ligne sans tabulation refermait le tableau, et les rangées
/// suivantes perdaient leur en-tête. Recollée seulement si le nombre de
/// colonnes obtenu est celui de la rangée tabulée qui précède.
String _recolle(String text) {
  final lignes = text.split('\n');
  final sortie = <String>[];
  for (final ligne in lignes) {
    var recollee = ligne;
    if (ligne.startsWith('\t') && ligne.trim().isNotEmpty) {
      for (var n = 1; n <= 2 && n < sortie.length; n++) {
        final morceaux = sortie.sublist(sortie.length - n);
        if (!morceaux.every(_morceauDeCellule.hasMatch)) break;
        final avant = sortie[sortie.length - n - 1];
        if (!avant.contains('\t')) continue;
        final candidate = '${morceaux.map((m) => m.trim()).join(' ')}$ligne';
        if (candidate.split('\t').length == avant.split('\t').length) {
          sortie.length -= n;
          recollee = candidate;
        }
        break;
      }
    }
    sortie.add(recollee);
  }
  return sortie.join('\n');
}

/// La dernière ligne de [before] et la première de [after] sont-elles deux
/// rangées d'un même tableau ? Il faut la preuve : autant de colonnes, au
/// moins une colonne où les deux portent une date complète ou un long numéro
/// (un en-tête n'en porte pas), et aucune colonne qui passe de chiffres à du
/// texte sans chiffre. Dans le doute : non.
bool _tableGoesOn(String before, String after) {
  final last = before.substring(before.lastIndexOf('\n') + 1).split('\t');
  final end = after.indexOf('\n');
  final first = after.substring(0, end < 0 ? after.length : end).split('\t');
  if (last.length < 2 || last.length != first.length) return false;
  var proof = false;
  for (var c = 0; c < last.length; c++) {
    final a = last[c].trim();
    final b = first[c].trim();
    if (a.isEmpty || b.isEmpty) continue;
    if (_digit.hasMatch(a) != _digit.hasMatch(b)) return false;
    proof = proof || (_isDataValue(a) && _isDataValue(b));
  }
  return proof;
}

final RegExp _digit = RegExp(r'[0-9]');
final RegExp _fullDate =
    RegExp(r'^[0-9]{1,2}[/.-][0-9]{1,2}[/.-](?:[0-9]{2}){1,2}$');
final RegExp _numberOnly = RegExp(r'^\+?[0-9 .\u00a0\u202f]+$');

/// Matricule d'une ou deux lettres et d'au moins quatre chiffres (P2-1533) : un
/// planning n'a ni date ni long numéro, et perdait son en-tête page suivante.
final RegExp _matricule = RegExp(r'^[A-Z]{1,2}[0-9]{4,}$');

bool _isDataValue(String cell) =>
    _fullDate.hasMatch(cell) ||
    _matricule.hasMatch(cell) ||
    _numberOnly.hasMatch(cell) && _digit.allMatches(cell).length >= 8;

IngestRefused _tooSlow(PdfLimits limits) => _refuse(
      pdfRefusalTooSlow,
      'Lecture du PDF trop longue (plafond : ${limits.timeout.inSeconds} s) '
      ': document refusé.',
    );

// P2-1396 : chaque refus courant finit par ce que la personne peut faire.
// Phrases fixes, rien n'y vient du fichier.
const String _saisirAilleurs =
    'Déposez le fichier d\'origine (traitement de texte ou tableur), ou '
    'saisissez son texte.';

IngestRefused _encrypted() => _refuse(
      pdfRefusalEncrypted,
      'PDF chiffré : document refusé. Enregistrez-en une copie sans mot de '
      'passe, puis recommencez.',
    );

IngestRefused _malformed() => _refuse(
      pdfRefusalMalformed,
      'PDF illisible ou malformé : document refusé. Enregistrez de nouveau le '
      'document d\'origine en PDF, ou collez son texte.',
    );

IngestRefused _unreadable() => _refuse(
      pdfRefusalUnreadableText,
      'Texte du PDF illisible (encodage de polices) : document refusé. '
      '$_saisirAilleurs',
    );

/// Contrôle de structure **avant** la bibliothèque : les lecteurs courants
/// reconstruisent un PDF tronqué ou à table `xref` cassée et en tirent du
/// texte. Écluse ne lit que ce qu'elle peut affirmer avoir lu en entier :
/// une structure cassée est un refus (politique, règle n°4 de `CLAUDE.md`).
IngestRefused? _checkStructure(Uint8List data) {
  final head = String.fromCharCodes(
    data.sublist(0, data.length < 1024 ? data.length : 1024),
  );
  if (!head.contains('%PDF-')) return _malformed();

  final tailStart = data.length > 2048 ? data.length - 2048 : 0;
  final tail = String.fromCharCodes(data.sublist(tailStart));
  if (!tail.contains('%%EOF')) return _malformed();
  final match = RegExp(r'startxref\s+(\d+)').allMatches(tail).lastOrNull;
  if (match == null) return _malformed();
  final offset = int.tryParse(match.group(1)!);
  if (offset == null || offset < 0 || offset >= data.length) {
    return _malformed();
  }
  final at = String.fromCharCodes(
    data.sublist(offset, offset + 64 > data.length ? data.length : offset + 64),
  );
  // Table classique (`xref`) ou flux de références (`N G obj`).
  if (!RegExp(r'^\s*(xref|\d+\s+\d+\s+obj)').hasMatch(at)) return _malformed();
  return null;
}

int _alnumCount(String text) {
  var n = 0;
  for (final r in text.runes) {
    if (_isLetterOrDigit(r)) n++;
  }
  return n;
}

bool _isLetterOrDigit(int r) =>
    (r >= 0x30 && r <= 0x39) ||
    (r >= 0x41 && r <= 0x5A) ||
    (r >= 0x61 && r <= 0x7A) ||
    (r >= 0xC0 && r <= 0x24F && r != 0xD7 && r != 0xF7) ||
    r == 0x153 ||
    r == 0x152;

/// Jeu de caractères attendu dans un texte français : ASCII imprimable,
/// Latin-1 (accents, espace insécable), œ/Œ/Ÿ, ponctuation typographique,
/// euro, ligatures `fi`/`fl`. Tout le reste — Latin étendu A hors œ,
/// zone privée, U+FFFD — compte comme parasite : c'est ce qui trahit une
/// police sans table `ToUnicode` même quand le bruit ressemble à des lettres.
bool _isExpected(int r) =>
    r == 0x09 ||
    r == 0x0A ||
    r == 0x0D ||
    r == 0x0C ||
    (r >= 0x20 && r <= 0x7E) ||
    (r >= 0xA0 && r <= 0xFF) ||
    r == 0x152 ||
    r == 0x153 ||
    r == 0x178 ||
    (r >= 0x2010 && r <= 0x206F) ||
    r == 0x20AC ||
    r == 0xFB01 ||
    r == 0xFB02;

bool _textQuality(String text, PdfLimits limits) {
  var nonBlank = 0;
  var stray = 0;
  var letterDigit = 0;
  for (final r in text.runes) {
    if (r == 0x20 || r == 0xA0 || r == 0x09 || r == 0x0A || r == 0x0D) {
      continue;
    }
    nonBlank++;
    if (!_isExpected(r)) stray++;
    if (_isLetterOrDigit(r)) letterDigit++;
  }
  if (nonBlank == 0) return true;
  return stray / nonBlank <= limits.maxStrayRatio &&
      letterDigit / nonBlank >= limits.minLetterDigitRatio;
}

final RegExp _pageObject = RegExp(r'/Type\s*/Page(?![A-Za-z])');

/// Nombre d'objets `/Type /Page` visibles en clair dans le fichier (ceux qui
/// sont dans un flux compressé n'y figurent pas : l'écart ne joue que dans un
/// sens, « plus d'objets que de pages lues »).
int _pageObjectCount(Uint8List data) =>
    _pageObject.allMatches(latin1.decode(data)).length;
