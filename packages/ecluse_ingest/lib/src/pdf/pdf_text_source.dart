import 'dart:typed_data';

/// Ce que l'ingestion sait d'une page, indépendamment de la bibliothèque PDF
/// qui l'a lue. Le garde-fou (`pdf_guard.dart`) ne raisonne que sur ces
/// valeurs : changer de bibliothèque ne touche pas ses règles.
final class PdfPageInfo {
  const PdfPageInfo({
    required this.text,
    required this.hasContent,
    required this.hasImage,
    required this.hasInvisibleText,
    this.hasTextOperators = false,
    this.hasZeroSizeText = false,
    this.hasDoubtfulColumns = false,
    this.hasSplitWords = false,
  });

  /// Texte extrait, tel quel (aucune transformation : les offsets des
  /// entités sont relatifs à ce texte).
  final String text;

  /// La page a un flux de contenu non vide. Une page sans contenu est
  /// *blanche* ; une page avec contenu mais sans texte est suspecte
  /// (image, texte vectorisé).
  final bool hasContent;

  /// La page dessine une image (XObject image ou image en ligne). Les images
  /// atteintes seulement par un XObject de formulaire ne sont pas vues : un
  /// manque conservateur, jamais un faux refus.
  final bool hasImage;

  /// Texte en mode de rendu invisible (`3 Tr`) : couche laissée par un OCR
  /// sur un scan.
  final bool hasInvisibleText;

  /// Le contenu de la page affiche du texte (`Tj`, `TJ`). Combiné à un texte
  /// extrait vide, c'est une police illisible (sans table `ToUnicode`) :
  /// du texte est là, l'extracteur n'a pas su le lire.
  final bool hasTextOperators;

  /// Le contenu de la page (ou un formulaire, ou une cellule de motif qu'il
  /// exécute) affiche une chaîne non vide en taille de police nulle, ou
  /// avant toute police : la bibliothèque ne l'extrait pas (P2-587, sonde
  /// de #955). Le texte serait perdu sans trace ; le document est refusé.
  final bool hasZeroSizeText;

  /// Un grand blanc de la page sépare peut-être deux colonnes sans qu'aucune
  /// tabulation ait été posée (P2-1271) : un nom voisin peut rester lisible.
  /// Le document est lu, avec un avertissement.
  final bool hasDoubtfulColumns;

  /// Un mot semble coupé en deux lignes par une colonne étroite (P2-1293) :
  /// ses morceaux ne seraient pas reconnus. Le document est refusé.
  final bool hasSplitWords;
}

/// Éléments hors du texte de page, que l'ingestion ne lit pas : ils peuvent
/// contenir des identifiants (spec P1-09 §4), donc donnent un avertissement.
final class PdfExtras {
  const PdfExtras({
    this.hasMetadata = false,
    this.hasAnnotations = false,
    this.hasForms = false,
    this.hasJavaScript = false,
  });

  final bool hasMetadata;
  final bool hasAnnotations;
  final bool hasForms;
  final bool hasJavaScript;
}

/// Un PDF ouvert. [page] ne doit être appelée qu'une fois, dans l'ordre :
/// l'implémentation peut libérer ce qu'elle a lu.
abstract interface class PdfOpenDocument {
  bool get isEncrypted;
  int get pageCount;

  /// Éléments hors texte. [expired] est consulté entre deux pages : quand
  /// il vaut `true`, l'implémentation lève [PdfReadTooSlow] (P2-430, le
  /// minuteur ne s'arrêtait qu'entre les pages de texte).
  PdfExtras extras(bool Function() expired);

  /// Lève [PdfDecodedTooLarge] quand les flux décodés de la page, ou du
  /// document jusque-là, dépassent le plafond de l'implémentation.
  PdfPageInfo page(int index);
}

/// Les flux décodés d'une page, ou du document, dépassent le plafond
/// (P2-430) : protection contre les bombes de décompression.
final class PdfDecodedTooLarge implements Exception {
  const PdfDecodedTooLarge();
}

/// Un flux porte des paramètres de filtre que la mesure des octets décodés
/// ne sait pas borner (P2-460) : prédicteur hors de la norme, nombre de
/// composantes, de bits ou de colonnes hors des valeurs prises en charge.
/// Distinct de [PdfDecodedTooLarge] : le flux n'a pas été décodé, il peut
/// être minuscule ; « trop volumineux » serait un motif inexact.
final class PdfUnsupportedFilterParams implements Exception {
  const PdfUnsupportedFilterParams();
}

/// Les ressources d'une page (formulaires, motifs de pavage, procédures de
/// glyphe des polices Type3) s'imbriquent sur plus de huit niveaux (P2-466,
/// décision du mainteneur du 9 décembre 2026). La bibliothèque ne lit pas le
/// texte au-delà : il serait perdu en silence, et la mesure des octets
/// décodés, bornée à cette profondeur, ne couvrirait pas ces flux.
final class PdfNestingTooDeep implements Exception {
  const PdfNestingTooDeep();
}

/// Une procédure de glyphe d'une police Type3 cite une autre ressource
/// (police, formulaire, motif, état graphique, dégradé, espace de couleur,
/// propriétés) : P2-498, décision 96. La bibliothèque exécute ces glyphes
/// avec des ressources qui ne sont pas toujours celles que la norme prévoit
/// (vides pour une Type3 sans `/Resources`) : le texte ainsi cité était perdu
/// sans avertissement (sondes sur #834 et #845).
final class PdfType3CitesResource implements Exception {
  const PdfType3CitesResource();
}

/// Un contenu exécuté pour calculer un masque souple (groupe `/G` d'un
/// `/SMask` cité par la page, et ce qu'il dessine) affiche du texte : P2-518.
/// La bibliothèque l'exécute pour le masque, pas pour la page ; ce texte
/// était perdu sans avertissement (sonde de #872).
final class PdfSoftMaskText implements Exception {
  const PdfSoftMaskText();
}

/// Les formulaires d'une page seraient exécutés plus de fois que le budget
/// (P2-502, décision 97) : k formulaires imbriqués dont chacun dessine m fois
/// le suivant font m^k exécutions pour quelques Ko (sonde P2-499, § 2 :
/// jusqu'à 46 s et 4,5 Go pour 2,2 Ko).
final class PdfTooManyFormRuns implements Exception {
  const PdfTooManyFormRuns();
}

/// Les contenus d'une page (et des formulaires, motifs et masques qu'elle
/// exécute) comptent plus de lexèmes que le budget (P2-503, décision 97) :
/// sous le plafond d'octets, 30 Ko compressés de `q` montaient à 4 Go
/// (sonde P2-499, § 3).
final class PdfTooManyOperators implements Exception {
  const PdfTooManyOperators();
}

/// Un contenu imbriqué exécuté par la page (formulaire, cellule de motif,
/// procédure de glyphe Type3) a un `Q` de plus que
/// ses `q` : il dépile un état de la page que la bibliothèque ne rétablit
/// pas, et aucun compteur ne suit plus l'état réel (P2-592, sonde de #965,
/// S1 et S2). La norme veut `q` et `Q` appariés dans un même flux : refus
/// `malforme`.
final class PdfUnbalancedRestore implements Exception {
  const PdfUnbalancedRestore();
}

/// Le délai de lecture est dépassé hors de la boucle des pages.
final class PdfReadTooSlow implements Exception {
  const PdfReadTooSlow();
}

/// Le PDF est illisible (structure invalide, mot de passe requis…).
/// [encrypted] distingue le cas « mot de passe requis ».
final class PdfSourceException implements Exception {
  const PdfSourceException({this.encrypted = false});

  final bool encrypted;
}

/// Interface mince devant la bibliothèque PDF, pour la remplacer sans
/// toucher au garde-fou (spec P1-09 §2). Aucune exécution de JavaScript,
/// aucun lien suivi : une implémentation ne fait que lire.
abstract interface class PdfTextSource {
  /// Ouvre [bytes] sans mot de passe. Lève [PdfSourceException] si le
  /// document est illisible.
  PdfOpenDocument open(Uint8List bytes);
}
