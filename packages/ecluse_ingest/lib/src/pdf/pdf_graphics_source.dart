import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:pdf_cos/pdf_cos.dart';
import 'package:pdf_document/pdf_document.dart';
import 'package:pdf_graphics/pdf_graphics.dart';

import '../zip_guard.dart';
import 'pdf_executed_tokens.dart';
import 'pdf_mots_coupes.dart';
import 'pdf_releves_octets.dart';
import 'pdf_text_source.dart';
import 'pdf_texte_taille_nulle.dart';

/// Implémentation de [PdfTextSource] sur `pdf_graphics` (version fixée).
///
/// Les seuls appels à la bibliothèque du dépôt sont ici.
final class PdfGraphicsTextSource implements PdfTextSource {
  const PdfGraphicsTextSource({
    this.maxDecodedBytesPerPage = 32 * 1024 * 1024,
    this.maxDecodedBytesTotal = 128 * 1024 * 1024,
    this.work,
    this.maxFormExecutionsPerPage = 200000,
    this.maxTokensPerPage = 1000000,
    this.maxTokensPerDocument,
  });

  /// Octets décodés au plus pour une page : ses flux de contenu et les
  /// XObjects de formulaire de ses ressources (P2-430). Un flux de contenu
  /// ordinaire pèse quelques Ko à quelques Mo ; `pdf_cos` ne pose aucun
  /// plafond, et quelques centaines de Ko compressés suffisaient à en
  /// produire des centaines de Mo.
  final int maxDecodedBytesPerPage;

  /// Octets décodés au plus pour tout le document, chaque flux compté une
  /// fois : `pdf_cos` garde en cache les flux décodés.
  final int maxDecodedBytesTotal;

  /// Compteur du travail de la mesure, pour les tests de coût (P2-498) :
  /// `null` d'ordinaire.
  final PdfMeasureWork? work;

  /// Exécutions de formulaires au plus pour une page (P2-502, décision 97).
  ///
  /// La marche ne mesure chaque formulaire qu'une fois par page, mais la
  /// bibliothèque l'exécute à chaque `Do` : k formulaires imbriqués dont
  /// chacun dessine m fois le suivant font m^k exécutions pour un fichier de
  /// 2 Ko, sous les plafonds de profondeur et d'octets (sonde P2-499, § 2 :
  /// 10^6 exécutions lues en 3,3 s, 10^7 refusées après 46 s et 4,5 Go). Le
  /// budget compte le produit des citations, sans rien exécuter. Fixé par la
  /// même mesure : les éventails lus en moins de 1 s sur `main` (jusqu'à
  /// 168 420 exécutions, 0,6 s) restent lus ; ceux de 1,1 million et plus,
  /// lus en plus de 3 s ou jamais, sont refusés avec motif.
  final int maxFormExecutionsPerPage;

  /// Lexèmes (opérateurs et opérandes) au plus dans les contenus d'une page
  /// et de ses formulaires, motifs et masques mesurés (P2-503, décision 97).
  ///
  /// Le plafond d'octets décodés borne les octets, pas le travail de
  /// l'interpréteur de la bibliothèque, ni sa mémoire : sonde P2-499, § 3,
  /// 30 Ko compressés de `q` montaient à 4 Go, 4,3 millions de `(A) Tj`
  /// étaient lus en 11 s, 1,9 million de `[(A) -1 (B)] TJ` en 16 s. Le
  /// coût de lecture y suit le nombre de lexèmes (de 1,0 à 1,4 µs chacun
  /// pour ces trois formes) : un million de lexèmes, soit cent fois une page
  /// de texte dense, se lit en moins de 1,5 s sur la même machine.
  final int maxTokensPerPage;

  /// Plafond du budget du document, en unités (P2-602, décision 126,
  /// reprise 1 de #999). Par défaut (null), huit budgets de page, soit
  /// 8 000 000, atteint par parts de page (voir plus bas) : un budget de
  /// page levé (mesures « budget levé » du banc, tests sans budget) lève
  /// aussi celui du document. Donné, c'est un budget fixe, sans parts.
  ///
  /// Pourquoi : rien ne bornait la somme des pages. Sonde de #982 : la page
  /// la plus lente trouvée sous le budget d'une page (formulaire de
  /// 100 000 `n` dessiné 72 fois, rabais de P2-590) se lit en 656 ms ; son
  /// tracé ouvert redessiné, répété sur 6 pages, se lisait en 2,4 s et sur
  /// 20 pages en 7,4 s, sans refus ; 20 pages de 950 000 lexèmes de `re` en
  /// contenu direct, en 7,5 s, avant même P2-590. Le plafond de durée
  /// (`PdfLimits.timeout`, 30 s, vérifié entre les pages) ne refuse
  /// qu'après coup.
  ///
  /// Chaque page pèse une estimation de son temps de lecture, en unités
  /// d'environ 0,25 µs (`_Open._documentCost`) : lexèmes exécutés, redessins
  /// comptés deux fois, dix par dessin de formulaire, et poids des chaînes
  /// affichées. Le budget après k pages est la part de deux pages pleines,
  /// plus 150 000 par page, sans dépasser ce plafond (`_Open._documentBudget`).
  /// La page qui le dépasse est refusée par la marche, avant toute exécution ;
  /// la première page n'est jugée que par ses propres budgets. Jamais une
  /// durée : le verdict ne dépend pas de la machine.
  final int? maxTokensPerDocument;

  @override
  PdfOpenDocument open(Uint8List bytes) {
    try {
      return _Open(
          PdfDocument.open(bytes),
          maxDecodedBytesPerPage,
          maxDecodedBytesTotal,
          work,
          maxFormExecutionsPerPage,
          maxTokensPerPage,
          maxTokensPerDocument ?? 8 * maxTokensPerPage,
          maxTokensPerDocument == null);
    } on CosPasswordException {
      throw const PdfSourceException(encrypted: true);
    } catch (_) {
      // Le message d'erreur d'une bibliothèque peut citer du contenu.
      throw const PdfSourceException();
    }
  }
}

/// Travail de la mesure d'un document, compté en octets (P2-498, reprise 2
/// de #859).
///
/// Un test de coût chronométré dépend de la charge de la machine : la CI a
/// échoué de 0,7 % sur une borne « ≤ 2 × main » mesurée en durée. Ce
/// compteur rend la règle déterministe. [measuredBytes] est le travail que
/// `main` fait déjà (la mesure des flux sous plafond, code inchangé) ;
/// [ruleDecodedBytes] et [scannedBytes] sont ce que la règle P2-498 y
/// ajoute. La relecture d'un octet par [glyphCitesResource] coûte moins que
/// son décodage (mesure de la reprise : 15,4 Mo relus en 38 à 82 ms,
/// décompressés en 209 à 252 ms) : compter l'un comme l'autre majore le
/// coût de la règle.
final class PdfMeasureWork {
  /// Octets décodés par la mesure des flux, comme sur `main`.
  int measuredBytes = 0;

  /// Octets décodés une fois de plus par la règle, pour juger une procédure
  /// de glyphe déjà mesurée sans être lue.
  int ruleDecodedBytes = 0;

  /// Octets relus par [glyphCitation], à chaque lecture (P2-813), et par
  /// [contentShowsText] dans un groupe de masque souple (P2-518).
  int scannedBytes = 0;

  /// Octets parcourus par [glyphMayCiteResource], le tri qui précède la
  /// relecture d'un glyphe par [glyphCitesResource] (P2-535) : une table
  /// consultée par octet, sans lexique.
  int prefilteredBytes = 0;

  /// Procédures de glyphe Type3 parcourues par la mesure, une fois par
  /// police et par page, comme sur `main` (P2-516).
  int type3ProcsWalked = 0;

  /// Procédures de glyphe Type3 examinées par la règle P2-498 pour juger une
  /// police nommée dans un contenu (P2-516).
  ///
  /// Sonde sur #859 : une Type3 de 20 000 procédures nommée par 2 000 à
  /// 5 000 formulaires coûtait ×5,9 à ×6,5 en temps (jusqu'à 8 s), alors
  /// que le compte en octets restait à 1,00 × : la règle reparcourait toutes
  /// les procédures à chaque formulaire, sans rien décoder. Ce compteur, et
  /// [type3ProcsWalked] pour la référence de `main`, rendent ce coût
  /// visible sans horloge.
  int type3ProcsJudged = 0;

  /// Exécutions de formulaires comptées par la marche de la page la plus
  /// chargée jusque-là (P2-502) : un formulaire cité m fois par un contenu
  /// exécuté n fois compte n × m. Saturé juste au-dessus du budget
  /// [PdfGraphicsTextSource.maxFormExecutionsPerPage].
  int formExecutions = 0;

  /// Pages remises à `PdfTextExtractor` après le jugement de la marche
  /// (P2-601). Un refus de la marche laisse ce compte à 0 : la bibliothèque
  /// n'a rien exécuté de la page. Un test de coût le lit à la place d'une
  /// durée, qui dépend de la charge de la machine (seuil de 1 s dépassé une
  /// fois en CI à 1,34 s, puis vert au rejeu).
  int pagesExtracted = 0;

  /// Pages remises à `PdfTextExtractor` **avant** le jugement de la marche
  /// (P2-603, réserve M1 de la sonde de #988). Toujours 0 sur un code sain.
  ///
  /// [pagesExtracted] ne prouve pas à lui seul que la bibliothèque n'a rien
  /// exécuté avant le refus : le mutant M1 de la sonde (extraction placée
  /// avant `_checkDecodedSize`) le laissait à 0, et le test restait vert.
  /// L'extraction passe désormais par un point d'accès unique qui vérifie
  /// que la page a été jugée ; `pdf_extraction_apres_jugement_test.dart`
  /// vérifie que ce point d'accès est le seul appel à la bibliothèque.
  int pagesExtractedBeforeJudgment = 0;

  /// Unités comptées pour le document jusque-là, page refusée comprise
  /// (P2-602, [PdfGraphicsTextSource.maxTokensPerDocument]).
  int documentTokens = 0;
}

/// Objets examinés par la marche des espaces de couleur, dégradés et masques
/// souples (P2-501), cumulés sur l'isolat. Compteur d'opérations pour les
/// tests de coût, déterministe là où une durée ne l'est pas ; aucun effet
/// sur la lecture. Remis à zéro par le test qui le lit.
int pdfColorWalkSteps = 0;

final class _Open implements PdfOpenDocument {
  _Open(
      this._doc,
      this._maxPerPage,
      this._maxTotal,
      this._work,
      this._maxFormRuns,
      this._maxTokens,
      this._maxDocumentTokens,
      this._documentShares);

  final PdfDocument _doc;
  final PdfMeasureWork? _work;
  final int _maxPerPage;
  final int _maxTotal;
  final int _maxFormRuns;
  final int _maxTokens;
  final int _maxDocumentTokens;

  /// Budget du document par parts de page ([_documentBudget]) ; faux si
  /// [PdfGraphicsTextSource.maxTokensPerDocument] est donné : il est alors
  /// le budget fixe du document (tests et mesures qui le lèvent).
  final bool _documentShares;

  /// Lexèmes exécutés des pages déjà jugées (P2-602).
  int _documentTokens = 0;

  /// Pages jugées sans refus jusque-là (P2-602).
  int _pagesCounted = 0;

  /// Poids d'une exécution de formulaire dans le budget du document, en
  /// lexèmes (P2-602).
  ///
  /// Le budget de la page compte un `Do` pour ses deux lexèmes, et le
  /// contenu redessiné au huitième (P2-590). Mais chaque dessin coûte aussi
  /// un surcoût fixe à la bibliothèque (état sauvé et rétabli, `/Matrix`,
  /// découpe par `/BBox`) que ce compte ne voit pas : première sonde de
  /// #982, un formulaire de 24 lexèmes dessiné 198 700 fois se lisait en
  /// 1,0 à 1,4 s, au bord du budget de la page. Mesure de la PR (une
  /// machine) : 120 000 dessins en 725 ms, 198 700 en 1 017 ms, soit
  /// environ 3,7 µs par dessin, contre 0,33 à 0,37 µs par lexème pour des
  /// tracés lus directement. Un dessin vaut donc ici dix lexèmes : sans ce
  /// poids, deux pages de ce piège passaient sous le budget du document en
  /// 2 s ou plus. Le budget de la page n'est pas changé, et une page seule
  /// n'est pas refusée par ce poids (voir [_checkDecodedSize]).
  static const int _formRunTokens = 10;

  /// Pages jugées par la marche ([_checkDecodedSize] sans refus), seules
  /// à pouvoir être remises à la bibliothèque ([_extract], P2-603).
  final Set<int> _judgedPages = {};

  /// Flux déjà comptés dans [_decodedTotal] (identité des objets).
  final Set<CosStream> _countedForDocument = Set.identity();
  int _decodedTotal = 0;

  /// Taille décodée des flux de police déjà mesurés et acceptés : tables
  /// `/ToUnicode` (P2-459), programmes de police `/FontFile`, `/FontFile2`,
  /// `/FontFile3` et `/CIDToGIDMap` (P2-465), par objet (identité : `pdf_cos` rend le même objet pour une même
  /// référence). Sonde sur #808, cas H22 : une table de 26 Mio partagée par
  /// 60 pages était redécodée pour la mesure à chaque page, alors que la
  /// bibliothèque la garde en cache ; un PDF lu en 4,3 s était refusé en
  /// `plafond_duree`. Une table déjà mesurée n'est plus décodée : sa taille
  /// connue est comptée pour la page, comme avant ; pour le document, elle
  /// l'est une fois ([_countedForDocument]).
  ///
  /// Borné **par octets**, au plafond du document (P2-464) : chaque entrée
  /// compte la taille décodée de sa table plus [_fontStreamEntryCost], et la
  /// somme reste sous [_maxTotal]. Au-delà, une table nouvelle est mesurée à
  /// chaque page, comme avant ; la mesure n'est jamais relâchée, seul le
  /// temps en dépend.
  ///
  /// Le cache était borné à 4 096 entrées. Sonde sur #808 (2e passage), cas
  /// C4096 : 4 096 petites tables distinctes le remplissaient, puis une table
  /// partagée de 26 Mio était redécodée à chaque page (H22) ; un PDF valide,
  /// lu en 3,0 s sur la base, était refusé en `plafond_duree`. Une borne en
  /// nombre d'entrées laisse toujours un tel préfixe évincer les tables
  /// suivantes ; une borne en octets ne le peut pas : une table n'est mesurée
  /// pour la première fois qu'à l'intérieur du plafond du document
  /// ([_decodedTotal]), donc la somme des tailles en cache ne le dépasse
  /// jamais. Seul le coût fixe par entrée peut épuiser la borne, au-delà de
  /// deux millions d'entrées pour 128 Mio, plus que de tables dans un PDF
  /// sous le plafond de taille de fichier (50 Mo, quelques dizaines d'octets
  /// au moins par objet).
  ///
  /// Les programmes de police partagent ce cache et sa borne (P2-465) : un
  /// programme de police partagé par toutes les pages, comme le sont
  /// d'ordinaire les polices embarquées, n'est décodé qu'une fois.
  ///
  /// Le cache ne garde que des entiers : la table décodée, elle, est gardée
  /// par `pdf_cos`, et elle est comptée une fois dans [_decodedTotal]. La
  /// mémoire du cache reste donc bien en deçà de sa borne.
  final Map<CosStream, int> _fontStreamSizes = Map.identity();
  int _fontStreamCachedBytes = 0;

  /// Flux mesurés jusqu'ici comme profil de sortie seulement (P2-529), avec
  /// la tolérance propre à cet usage : prédicteur TIFF illisible par
  /// `pdf_cos` lu vide (voir [decodeBounded]).
  ///
  /// Un flux peut aussi être cité comme table `/ToUnicode`, programme de
  /// police ou procédure de glyphe, où ce prédicteur est refusé avec motif.
  /// Sa taille en cache ([_fontStreamSizes]) ne vaut pas jugement pour ces
  /// usages : il y est remesuré sans la tolérance (sonde sur #891, 2e
  /// passage : un flux profil de sortie et `/ToUnicode` d'une police citée
  /// après la 1re page était repris du cache, et le texte sortait sans sa
  /// table, faux et sans motif, quand `main` le refusait). Un flux partagé
  /// par deux usages est jugé pour chacun.
  final Set<CosStream> _measuredAsProfileOnly = Set.identity();

  /// Coût fixe compté par entrée du cache : de l'ordre de ce qu'occupe une
  /// entrée d'une table de hachage (clé, valeur, chaînage).
  static const int _fontStreamEntryCost = 64;

  /// Niveaux d'objets parcourus au plus sous un espace de couleur, un
  /// dégradé ou une fonction (P2-501). Un vrai PDF en a moins de dix
  /// (Séparation → fonction → tableau de fonctions…).
  static const int _maxColorLevel = 64;

  /// Ce que la marche des couleurs (P2-501) a trouvé sous chaque objet, pour
  /// tout le document : un espace de couleur ([_colorSpaceOf]), un dégradé
  /// ([_shadingOf]), une fonction ([_functionOf]). Un même objet peut tenir
  /// plusieurs rôles : un tableau est un espace de couleur ici, une liste de
  /// fonctions là.
  ///
  /// Sonde de #872 : la première version refaisait la marche à chaque page,
  /// et suivait tout le graphe sous l'objet. Un DeviceN partagé par 200
  /// pages, dont les attributs portaient un tableau d'un million de nombres
  /// (PDF de 2 Mo sans piège, lu en 32 ms sur `main`), était refusé
  /// `plafond_duree` après 30 s ; des attributs qui pointaient vers le
  /// catalogue faisaient compter les contenus de toutes les pages pour une
  /// seule (refus `plafond_taille`). Chaque objet est maintenant examiné une
  /// fois pour le document, et seulement par les chemins que suit la
  /// bibliothèque (voir [_colorFind]).
  final Map<CosObject, _ColorFound> _colorSpaceOf = Map.identity();
  final Map<CosObject, _ColorFound> _shadingOf = Map.identity();
  final Map<CosObject, _ColorFound> _functionOf = Map.identity();

  /// Objets dont la marche est en cours, par rôle : les retrouver plus bas
  /// est un cycle.
  final Set<CosObject> _colorOpen = Set.identity();
  final Set<CosObject> _shadingOpen = Set.identity();
  final Set<CosObject> _functionOpen = Set.identity();

  /// Entrées cumulées des listes de flux et de noms gardées : borne de la
  /// mémoire de la marche. Une liste identique à celle de l'unique objet
  /// au-dessous qui en a une est partagée, pas copiée ; seul un graphe
  /// construit pour multiplier les combinaisons peut approcher la borne, et
  /// il est alors refusé (`plafond_taille`) plutôt que mesuré en partie.
  int _colorListEntries = 0;

  /// Borne de [_colorListEntries] : deux millions d'entrées, du même ordre
  /// que celle du cache des flux de police (P2-464).
  static const int _maxColorListEntries = 2 * 1024 * 1024;

  /// Flux et noms trouvés sous [entry] dans le rôle [role] (marche faite une
  /// fois pour le document, puis reprise). Les chemins suivis sont ceux de
  /// `pdf_graphics` 16.2.0 (version fixée), relus dans son code :
  ///
  /// - espace de couleur : `ICCBased` → son flux (profil) ; `Indexed` (ou
  ///   `I`) → espace de base et flux de table ; `Separation` et `DeviceN` →
  ///   espace de remplacement et fonction de teinte ; un nom qui n'est pas
  ///   un espace de l'appareil → rendu dans [_ColorFound.names], résolu par
  ///   l'appelant dans les ressources (la bibliothèque le cherche là) ;
  /// - dégradé : son flux (maillage), son `/ColorSpace`, sa `/Function` ;
  /// - fonction : son flux (quel que soit son type : un flux de trop, jamais
  ///   de moins), ses `/Functions` ; un tableau, chacune de ses fonctions.
  ///
  /// Le reste n'est pas parcouru : la bibliothèque ne le lit pas
  /// (`/Alternate` d'un ICC, attributs d'un DeviceN…), et le parcourir
  /// coûtait sans rien protéger. Une image n'est jamais mesurée.
  ///
  /// Lève [PdfNestingTooDeep] sur un cycle (la bibliothèque y récurse sans
  /// fin) ou au-delà de [_maxColorLevel] niveaux (graphe anormalement
  /// profond : refus plutôt que débordement de pile), [PdfDecodedTooLarge]
  /// au-delà de [_maxColorListEntries].
  _ColorFound _colorFind(_ColorRole role, CosObject? entry, [int level = 0]) {
    pdfColorWalkSteps++;
    final cos = _doc.cos;
    final object = cos.resolve(entry);
    if (object is! CosArray &&
        object is! CosDictionary &&
        object is! CosStream &&
        object is! CosName) {
      return _ColorFound.none;
    }
    final (memo, open) = switch (role) {
      _ColorRole.space => (_colorSpaceOf, _colorOpen),
      _ColorRole.shading => (_shadingOf, _shadingOpen),
      _ColorRole.function => (_functionOf, _functionOpen),
    };
    final known = memo[object];
    if (known != null) return known;
    if (level > _maxColorLevel || !open.add(object)) {
      throw const PdfNestingTooDeep();
    }
    final streams = <CosStream>[];
    final parts = <_ColorFound>[];
    void stream(CosObject? e) {
      final s = cos.resolve(e);
      if (s is! CosStream) return;
      final subtype = s.dictionary['Subtype'];
      if (subtype is CosName && subtype.value == 'Image') return;
      streams.add(s);
    }

    String? name;
    switch (role) {
      case _ColorRole.space:
        if (object is CosName) {
          if (!_deviceSpaces.contains(object.value)) name = object.value;
        } else if (object is CosArray && object.length > 0) {
          final family = cos.resolve(object[0]);
          final f = family is CosName ? family.value : '';
          if (f == 'ICCBased' && object.length > 1) {
            stream(object[1]);
          } else if ((f == 'Indexed' || f == 'I') && object.length >= 4) {
            parts.add(_colorFind(_ColorRole.space, object[1], level + 1));
            stream(object[3]);
          } else if ((f == 'Separation' || f == 'DeviceN') &&
              object.length >= 4) {
            parts.add(_colorFind(_ColorRole.space, object[2], level + 1));
            parts.add(_colorFind(_ColorRole.function, object[3], level + 1));
          }
        }
      case _ColorRole.shading:
        final dict = object is CosStream
            ? object.dictionary
            : object is CosDictionary
                ? object
                : null;
        if (dict != null) {
          stream(object);
          parts
              .add(_colorFind(_ColorRole.space, dict['ColorSpace'], level + 1));
          parts.add(
              _colorFind(_ColorRole.function, dict['Function'], level + 1));
        }
      case _ColorRole.function:
        if (object is CosArray) {
          for (final item in object.items) {
            parts.add(_colorFind(_ColorRole.function, item, level + 1));
          }
        } else {
          final dict = object is CosStream
              ? object.dictionary
              : object is CosDictionary
                  ? object
                  : null;
          if (dict != null) {
            stream(object);
            final functions = cos.resolve(dict['Functions']);
            if (functions is CosArray) {
              parts.add(_colorFind(_ColorRole.function, functions, level + 1));
            }
          }
        }
    }
    open.remove(object);
    final found = _ColorFound.merge(streams, name, parts);
    if (found.fresh) {
      _colorListEntries += found.streams.length + found.names.length;
      if (_colorListEntries > _maxColorListEntries) {
        throw const PdfDecodedTooLarge();
      }
    }
    memo[object] = found;
    return found;
  }

  /// Noms d'espaces de l'appareil (et leurs abréviations d'image en ligne),
  /// et `Pattern` : la bibliothèque ne les cherche pas dans les ressources.
  static const Set<String> _deviceSpaces = {
    'DeviceGray',
    'G',
    'DeviceRGB',
    'RGB',
    'DeviceCMYK',
    'CMYK',
    'Pattern',
  };

  /// Verdict de [glyphCitation] par procédure de glyphe Type3 déjà lue
  /// (P2-498, P2-813) : chaque procédure n'est décodée qu'une fois de plus
  /// pour tout le document, même partagée par toutes les pages.
  ///
  /// `null` : procédure illisible pour la mesure.
  final Map<CosStream, GlyphCitation?> _glyphCites = Map.identity();

  /// Polices Type3 dont toutes les procédures ont été jugées, sans qu'aucune
  /// cite une ressource (P2-516) : une police nommée de nouveau, par un
  /// autre formulaire ou une autre page, n'est pas rejugée.
  ///
  /// Sonde sur #859 : la règle P2-498 reparcourait toutes les `/CharProcs`
  /// à chaque contenu qui nommait la police, même quand le verdict de chaque
  /// procédure était déjà dans [_glyphCites]. Une Type3 de 20 000
  /// procédures nommée par 5 000 formulaires faisait examiner cent millions
  /// de procédures (×5,9 à ×6,5 en temps, jusqu'à 8 s). Le verdict ne dépend
  /// que des octets des procédures, pas de la page ni des ressources de
  /// l'appelant : le garder pour le document ne relâche aucun refus. Une
  /// police dont un glyphe cite une ressource n'y entre jamais : la page qui
  /// la nomme est refusée, et le document avec elle.
  final Set<CosDictionary> _type3Judged = Set.identity();

  /// Polices Type3 faites de symboles en images, lues (P2-1544), et drapeau de
  /// la page en cours : elle en porte une, donc des images non lues.
  final Set<CosDictionary> _symbolFonts = Set.identity();
  bool _symbolGlyphs = false;

  /// Par procédure de glyphe, les noms qu'elle pose en images, ou `null` si
  /// elle fait autre chose ; par table `/ToUnicode`, la police qui la lit.
  /// Chaque flux n'est lu qu'une fois, même partagé par des milliers de polices.
  final Map<CosStream, List<String>?> _imageProcs = Map.identity();
  final Map<CosObject, PdfFontInfo> _symbolTables = Map.identity();

  /// Lexèmes de chaque procédure de glyphe Type3 mesurée (P2-555), pondérés
  /// par famille d'opérateurs, à la première exécution sur une page et aux
  /// suivantes ([glyphCost], P2-574), pour le
  /// document, comptés sur les octets de la mesure : une procédure reprise
  /// du cache sur une page suivante n'est ni redécodée ni relue. Compte
  /// arrêté juste au-dessus du budget d'une page : il suffit à refuser sur
  /// toute page, et le lexique ne relit jamais plus d'un million de
  /// lexèmes d'un glyphe de 30 Mo.
  final Map<CosStream, GlyphCost> _glyphTokens = Map.identity();

  /// Code → procédure de glyphe de chaque police Type3, par `/Encoding
  /// /Differences` (P2-555), pour le document.
  final Map<CosDictionary, Map<int, CosStream>> _type3Procs = Map.identity();

  /// Profils de sortie du document : le flux `/DestOutputProfile` de chaque
  /// entrée de `/OutputIntents` du catalogue (P2-529).
  ///
  /// `pdf_graphics` 16.2.0 (version fixée) les décode tous en résolvant le
  /// contexte de couleur du document (`PdfColorContext.forDocument`, relu
  /// dans son code : chaque flux, dans l'ordre, jusqu'au premier profil
  /// lisible), dès la lecture d'une page, hors de toute mesure jusque-là.
  /// Compte rendu de l'agent C sur #882 : un profil Flate à `/Predictor 2
  /// /Colors 0` faisait tourner sans fin le prédicteur TIFF de `pdf_cos`
  /// (délai de 15 s dépassé, sans motif) ; le minuteur, vérifié entre deux
  /// pages, n'y pouvait rien. Tous sont mesurés, pas seulement le premier :
  /// un flux de trop, jamais de moins. Ils passent par la mesure des flux de
  /// police ([_checkDecodedSize]) : mêmes filtres, mêmes paramètres
  /// acceptés, même plafond, décodés une fois pour le document et comptés
  /// pour chaque page, comme un profil ICC cité par la page (P2-501, P2-517).
  late final List<CosStream> _outputProfiles = () {
    final cos = _doc.cos;
    final intents = cos.resolve(_doc.catalog['OutputIntents']);
    if (intents is! CosArray) return const <CosStream>[];
    final streams = <CosStream>[];
    final seen = Set<CosStream>.identity();
    for (final item in intents.items) {
      final intent = cos.resolve(item);
      if (intent is! CosDictionary) continue;
      final stream = cos.resolve(intent['DestOutputProfile']);
      if (stream is CosStream && seen.add(stream)) streams.add(stream);
    }
    return streams;
  }();

  @override
  bool get isEncrypted => _doc.cos.isEncrypted;

  @override
  int get pageCount => _doc.pageCount;

  @override
  PdfExtras extras(bool Function() expired) {
    final cos = _doc.cos;
    final catalog = _doc.catalog;
    var annotations = false;
    try {
      for (var i = 0; i < _doc.pageCount && !annotations; i++) {
        if (expired()) throw const PdfReadTooSlow();
        annotations = _doc.page(i).annotations.isNotEmpty;
      }
    } on PdfReadTooSlow {
      rethrow;
    } catch (_) {
      // Une page dont les annotations sont illisibles est comptée comme en
      // ayant : on avertit plutôt que de se taire.
      annotations = true;
    }
    final names = cos.resolve(catalog['Names']);
    final openAction = cos.resolve(catalog['OpenAction']);
    final aa = cos.resolve(catalog['AA']);
    final javascript =
        (names is CosDictionary && names.containsKey('JavaScript')) ||
            (openAction is CosDictionary && openAction.containsKey('JS')) ||
            aa is CosDictionary;
    return PdfExtras(
      hasMetadata: _doc.info.values.any((v) => v.trim().isNotEmpty),
      hasAnnotations: annotations,
      hasForms: cos.resolve(catalog['AcroForm']) is CosDictionary,
      hasJavaScript: javascript,
    );
  }

  @override
  PdfPageInfo page(int index) {
    final page = _doc.page(index);
    // Avant tout décodage par la bibliothèque : taille décodée mesurée avec
    // un plafond, flux par flux (P2-430).
    _symbolGlyphs = false;
    _checkDecodedSize(page);
    _judgedPages.add(index);
    final content = page.contentBytes();
    final text = _extract(index);
    return PdfPageInfo(
      text: text,
      hasDoubtfulColumns: _doubtfulPages.contains(index),
      hasSplitWords: _splitPages.contains(index),
      hasContent: content.any((b) => b > 0x20),
      hasImage: _drawsImage(page, content) || _symbolGlyphs,
      hasInvisibleText: montreTexteInvisible(content),
      hasTextOperators: montreTexte(content),
      // P2-587 : après le budget de la page, vérifié par [_checkDecodedSize].
      hasZeroSizeText: showsZeroSizeText(_doc.cos, content, page.resources),
    );
  }

  /// Seul appel à `PdfTextExtractor`, donc seule exécution d'une page par
  /// la bibliothèque (P2-603). Compte l'extraction pour les tests de coût,
  /// et à part celle d'une page que la marche n'a pas encore jugée : c'est
  /// le défaut du mutant M1 de la sonde de #988, invisible pour une horloge
  /// quand la page est légère.
  String _extract(int index) {
    final work = _work;
    if (work != null) {
      work.pagesExtracted++;
      if (!_judgedPages.contains(index)) work.pagesExtractedBeforeJudgment++;
    }
    final extrait = PdfTextExtractor.extract(_doc, index);
    if (motsCoupes(extrait)) _splitPages.add(index);
    final lu = avecColonnes(extrait);
    if (lu.frontiereDouteuse) _doubtfulPages.add(index);
    return _avecListeDeMatricules(lu.texte);
  }

  /// Pages dont une frontière de colonne est douteuse (P2-1271).
  final Set<int> _doubtfulPages = {};

  /// Pages dont un mot est coupé par une colonne étroite (P2-1293).
  final Set<int> _splitPages = {};

  /// La page **dessine** une image : un opérateur `Do` dont le nom désigne
  /// un XObject de sous-type `Image`, ou une image en ligne. Un XObject
  /// simplement déclaré dans les ressources, mais jamais dessiné, ne compte
  /// pas (sinon tout PDF produit par un outil qui déclare ses ressources en
  /// bloc serait signalé à tort).
  bool _drawsImage(PdfPage page, Uint8List content) {
    final cos = _doc.cos;
    final xObjects = cos.resolve(page.resources['XObject']);
    if (xObjects is CosDictionary) {
      for (final name in nomsDessines(content)) {
        final entry = xObjects[name];
        if (entry == null) continue;
        final object = cos.resolve(entry);
        if (object is CosStream) {
          final subtype = object.dictionary['Subtype'];
          if (subtype is CosName && subtype.value == 'Image') return true;
        }
      }
    }
    return _hasInlineImage(content);
  }

  /// Lève [PdfDecodedTooLarge] si les flux que la bibliothèque va décoder
  /// pour [page] (contenu, XObjects de formulaire **dessinés**, motifs de
  /// pavage cités, procédures de glyphe des polices Type3, tables
  /// `/ToUnicode`, programmes de police et `/CIDToGIDMap` des polices
  /// citées) dépassent le plafond de la page, ou portent le document
  /// au-delà du plafond total. Lève [PdfNestingTooDeep] au-delà de huit
  /// niveaux d'imbrication (P2-466).
  ///
  /// Mesure, pas extraction : chaque flux est décodé ici sous plafond, gardé
  /// le temps de la mesure de la page (pour y relever les formulaires
  /// dessinés : au plus le plafond de la page), puis relâché ; la
  /// bibliothèque le décode ensuite elle-même.
  ///
  /// - Un flux cité plusieurs fois dans `/Contents` est compté à chaque
  ///   citation pour la page : `contentBytes()` le concatène autant de fois
  ///   (P2-455, cas H08). Pour le document, il est compté une fois
  ///   (`pdf_cos` garde le flux décodé en cache).
  /// - Les tables `/ToUnicode` des polices citées par la page et par ses
  ///   formulaires sont mesurées de même (P2-459), ainsi que leurs
  ///   programmes de police et la `/CIDToGIDMap` de leurs polices
  ///   descendantes (P2-465), mais décodés une seule fois pour le document :
  ///   un flux déjà mesuré compte sa taille connue pour la page sans être
  ///   redécodé (sonde sur #808, cas H22).
  /// - Seuls les formulaires dont le nom apparaît dans le contenu qui les
  ///   cite sont comptés (P2-455, cas L10 : 40 formulaires déclarés dans des
  ///   ressources partagées étaient comptés pour chaque page qui n'en dessine
  ///   qu'un). Le relevé est large (tout jeton `/Nom`, pas seulement ceux
  ///   suivis de `Do`) : un nom pris à tort fait compter un flux de trop,
  ///   jamais de moins. Si un contenu n'a pas pu être décodé ici, tous les
  ///   formulaires déclarés sont comptés, comme avant P2-455.
  void _checkDecodedSize(PdfPage page) {
    final cos = _doc.cos;
    final sizes = Map<CosStream, int>.identity();
    // Formulaires déjà parcourus, par dictionnaire de ressources de résolution
    // (un formulaire sans `/Resources` hérite de celles de son appelant).
    final walked = Map<CosStream, Set<CosDictionary>>.identity();
    // Les mêmes, parcourus comme contenu d'un groupe de masque souple
    // (P2-518) : un formulaire lu hors du masque l'est de nouveau dedans,
    // pour y relever le texte.
    final walkedInMask = Map<CosStream, Set<CosDictionary>>.identity();
    final formBytes = Map<CosStream, Uint8List?>.identity();
    // Polices citées par les contenus de la page, formulaires et motifs
    // compris (P2-611, [_fontCacheEntries]).
    final pageFonts = Set<CosDictionary>.identity();
    // Exécutions de formulaires entraînées par une exécution de chaque
    // formulaire, par ressources héritées ([nested], P2-502).
    final runsOf = Map<CosStream, Map<CosDictionary, int>>.identity();
    // Formulaires et motifs en cours de marche, du plus haut au plus profond,
    // avec leurs ressources de résolution (au plus 8 : [maxDepth]) ; motifs
    // de pavage parmi eux (P2-546, [nested]).
    final active = <(CosStream, CosDictionary)>[];
    final activePatterns = Set<CosStream>.identity();
    // Lexèmes des contenus de la page (P2-503) : par flux, pour une nouvelle
    // citation du même flux, et en tout.
    final tokensOf = Map<CosStream, int>.identity();
    var pageTokens = 0;
    // Poids des chaînes de chaque flux mesuré, lu dans le même compte
    // (P2-602, [_lastStringWeight]).
    final stringsOf = Map<CosStream, int>.identity();
    // Opérateurs `sh` de chaque flux mesuré (P2-610, [_lastShadings]).
    final shadingsOf = Map<CosStream, int>.identity();
    // Opérateurs `Tf` de chaque flux mesuré (P2-611, [_lastFontSets]).
    final fontSetsOf = Map<CosStream, int>.identity();
    // Peintures sous un motif de chaque flux mesuré (P2-616,
    // [_lastPatternPaints]).
    final patternPaintsOf = Map<CosStream, int>.identity();
    // Les mêmes, par nom (P2-617, [_lastShadingNames]).
    final shadingNamesOf = Map<CosStream, Map<String?, int>?>.identity();
    final paintNamesOf = Map<CosStream, Map<String?, int>?>.identity();
    void addTokens(CosStream stream, Uint8List bytes) {
      var n = tokensOf[stream];
      if (n == null) {
        n = contentTokenCount(bytes, _maxTokens - pageTokens + 1);
        tokensOf[stream] = n;
        stringsOf[stream] = _lastStringWeight;
        shadingsOf[stream] = _lastShadings;
        fontSetsOf[stream] = _lastFontSets;
        patternPaintsOf[stream] = _lastPatternPaints;
        shadingNamesOf[stream] = _lastShadingNames;
        paintNamesOf[stream] = _lastPatternPaintNames;
      }
      pageTokens += n;
      if (pageTokens > _maxTokens) throw const PdfTooManyOperators();
    }

    var pageBytes = 0;
    var newForDocument = 0;

    Uint8List? measure(CosStream stream, {bool outputProfile = false}) {
      final firstTime = !_countedForDocument.contains(stream);
      final budget = _maxPerPage - pageBytes;
      final totalBudget =
          firstTime ? _maxTotal - _decodedTotal - newForDocument : budget;
      final measured = decodeBounded(
        stream,
        budget < totalBudget ? budget : totalBudget,
        resolve: cos.resolve,
        outputProfile: outputProfile,
      );
      sizes[stream] = measured.size;
      _work?.measuredBytes += measured.size;
      pageBytes += measured.size;
      if (firstTime) {
        _countedForDocument.add(stream);
        newForDocument += measured.size;
      }
      return measured.bytes;
    }

    // Taille d'un flux de police (table `/ToUnicode`, programme de police,
    // `/CIDToGIDMap`) comptée pour la page : mesurée sous plafond la première
    // fois, puis reprise du cache du document ([_fontStreamSizes]).
    //
    // [onDecoded] reçoit les octets décodés quand le flux est mesuré ici (et
    // non repris du cache) : la règle P2-498 relit ainsi une procédure de
    // glyphe sur les octets de la mesure, sans la décoder une seconde fois.
    //
    // [outputProfile] : profil de sortie de `/OutputIntents` (P2-529), voir
    // [decodeBounded].
    void fontStream(CosObject? entry,
        {void Function(Uint8List?)? onDecoded, bool outputProfile = false}) {
      final stream = cos.resolve(entry);
      if (stream is! CosStream) return;
      // Mesuré jusqu'ici comme profil de sortie seulement, et cité ici pour
      // un autre usage : remesuré sans la tolérance du profil, même s'il est
      // en cache ou déjà compté pour la page ([_measuredAsProfileOnly]).
      final judgeAgain =
          !outputProfile && _measuredAsProfileOnly.contains(stream);
      final already = sizes[stream];
      if (already != null && !judgeAgain) return;
      final known = judgeAgain ? null : _fontStreamSizes[stream];
      if (known != null) {
        // Déjà mesuré sur une page précédente, filtres et paramètres
        // acceptés : compté pour cette page sans être redécodé.
        sizes[stream] = known;
        pageBytes += known;
        if (pageBytes > _maxPerPage) throw const PdfDecodedTooLarge();
        return;
      }
      // Déjà compté pour la page comme profil : [measure] le recompte.
      if (already != null) pageBytes -= already;
      final bytes = measure(stream, outputProfile: outputProfile);
      if (outputProfile) {
        _measuredAsProfileOnly.add(stream);
      } else {
        _measuredAsProfileOnly.remove(stream);
      }
      onDecoded?.call(bytes);
      final size = sizes[stream]!;
      final cost = size + _fontStreamEntryCost;
      if (!_fontStreamSizes.containsKey(stream) &&
          _fontStreamCachedBytes + cost <= _maxTotal) {
        _fontStreamSizes[stream] = size;
        _fontStreamCachedBytes += cost;
      }
    }

    // Programmes de police d'un descripteur : `/FontFile` (Type1),
    // `/FontFile2` (TrueType), `/FontFile3` (CFF, OpenType).
    void descriptor(CosObject? entry) {
      final d = cos.resolve(entry);
      if (d is! CosDictionary) return;
      for (final key in const ['FontFile', 'FontFile2', 'FontFile3']) {
        fontStream(d[key]);
      }
    }

    // Niveau d'imbrication au plus (P2-466) : la page est au niveau 0, un
    // formulaire, un motif de pavage ou les procédures de glyphe d'une police
    // Type3 qu'elle cite au niveau 1, et ainsi de suite. Au-delà, refus avec
    // motif (décision du mainteneur du 9 décembre 2026) : la mesure
    // s'arrêtait là en silence, et la bibliothèque, qui ne lit pas le texte
    // plus profond, l'aurait perdu en silence (sonde sur #808, H05b et H07).
    const maxDepth = 8;

    // Polices Type3 déjà parcourues pour la page : une police citée par ses
    // propres ressources ne fait pas boucler la marche.
    final type3Walked = Set<CosDictionary>.identity();

    // Une procédure de glyphe d'une police Type3 citée par la page cite une
    // autre ressource (P2-498) : refus levé après la marche de la page, pour
    // qu'un PDF que `main` refusait pour une autre raison sur cette page
    // garde son motif.
    var type3CitesResource = false;

    // Polices Type3 que la bibliothèque peut exécuter sur la page : nommées
    // dans un contenu lu, ou dans les ressources de la page quand son
    // contenu n'a pas pu être lu ici (P2-555) ; l'exécution à blanc de
    // P2-564 ([_executedTokens]) ne tourne que si la page en nomme une.
    final type3Named = Set<CosDictionary>.identity();

    // Un contenu exécuté pour calculer un masque souple (groupe `/G` d'un
    // `/SMask`, et ce qu'il dessine) affiche du texte (P2-518) : refus levé
    // après la marche de la page, comme le précédent.
    var softMaskText = false;

    // [glyphCitation], octets relus comptés ([PdfMeasureWork]).
    //
    // Tri d'abord (P2-535) : un glyphe sans `/` ni `Tf`, `Do`, `gs`, `sh`
    // ne peut rien citer, et n'est pas relu par le lexique.
    //
    // `null` si les octets sont illisibles ici : rien à juger.
    GlyphCitation? scan(Uint8List? bytes) {
      if (bytes == null) return null;
      _work?.prefilteredBytes += bytes.length;
      if (!glyphMayCiteResource(bytes)) return GlyphCitation.none;
      return glyphCitation(bytes,
          onPass: () => _work?.scannedBytes += bytes.length);
    }

    // Exécutions de formulaires (P2-502), saturées juste au-dessus du
    // budget : un produit de citations ne déborde jamais.
    final cap = _maxFormRuns + 1;
    int times(int a, int b) {
      final p = (a > cap ? cap : a) * (b > cap ? cap : b);
      return p > cap ? cap : p;
    }

    int plus(int a, int b) => a + b > cap ? cap : a + b;

    late final int Function(List<Uint8List>?, CosDictionary, int, bool) walk;

    // Ressources qui citent quelque chose à parcourir plus profond.
    bool hasNested(CosDictionary resources) =>
        cos.resolve(resources['Font']) is CosDictionary ||
        cos.resolve(resources['XObject']) is CosDictionary ||
        cos.resolve(resources['Pattern']) is CosDictionary ||
        cos.resolve(resources['ColorSpace']) is CosDictionary ||
        cos.resolve(resources['Shading']) is CosDictionary ||
        cos.resolve(resources['ExtGState']) is CosDictionary;

    // Procédures de glyphe d'une police Type3 (`/CharProcs`), que la
    // bibliothèque exécute comme du contenu, et polices, formulaires et motifs
    // de ses ressources (sonde sur #808, H11 : une police en P1 citée par une
    // procédure de glyphe faisait boucler la lecture). Les procédures sont
    // des flux de police : mesurées une fois pour le document. Toutes sont
    // mesurées (le relevé des glyphes dessinés n'est pas fait ici) ; leurs
    // ressources sont parcourues en entier (prudence : un flux de trop,
    // jamais de moins). Sans `/Resources` propres, la police emprunte celles
    // de son appelant.
    //
    // Sauf si **aucun** de ses glyphes ne cite rien ([GlyphCitation.none],
    // P2-813) : la bibliothèque n'ouvre alors aucune de ces ressources, et
    // les parcourir n'ajoutait que des niveaux qui n'existent pas. Mesure
    // P2-806 : neuf Type3 côte à côte, sans `/Resources`, comptaient pour
    // neuf niveaux, et la page était refusée `imbrication_excessive`.
    //
    // Si ses glyphes ne peuvent ouvrir qu'un espace de couleur
    // ([GlyphCitation.colors]), seuls les espaces de couleur sont mesurés,
    // sans niveau de plus. Les parcourir en entier refusait des PDF sains lus
    // auparavant : un formulaire n'est jugé qu'à sa première visite, et la
    // marche d'une police voisine, faite plus haut, ne l'y amène plus (154
    // sur 9 000 PDF au hasard). Un glyphe illisible pour la mesure garde la
    // marche entière.
    // Procédures de glyphe de [font], police Type3 nommée dans un contenu lu
    // (P2-498) : une seule qui cite une ressource fait refuser la page. Une
    // police atteinte sans contenu lu (ressources parcourues en entier par
    // prudence) n'est pas jugée : elle n'est dessinée que si un glyphe d'une
    // autre Type3 la cite, et cette Type3-là est refusée.
    void checkGlyphs(CosDictionary font) {
      if (_symbolFonts.contains(font)) {
        _symbolGlyphs = true;
        return;
      }
      // Déjà jugée sans citation pour le document (P2-516).
      if (_type3Judged.contains(font)) return;
      final procs = cos.resolve(font['CharProcs']);
      if (procs is! CosDictionary) return;
      for (final proc in procs.entries.values) {
        _work?.type3ProcsJudged++;
        final stream = cos.resolve(proc);
        if (stream is! CosStream) continue;
        // Verdict pris sur les octets de la mesure ([type3]) ; à défaut
        // (flux mesuré plus tôt par un autre chemin, comme programme de
        // police ou formulaire, ou page condamnée avant sa relecture),
        // décodée une fois de plus sous le plafond de la page, où elle vient
        // d'être mesurée.
        // Illisible ici, elle l'est aussi pour la bibliothèque, qui la lit
        // vide : rien n'y est cité.
        final cites = _glyphCites.putIfAbsent(stream, () {
          final decoded =
              decodeBounded(stream, _maxPerPage, resolve: cos.resolve);
          _work?.ruleDecodedBytes += decoded.size;
          return scan(decoded.bytes);
        });
        if (cites == GlyphCitation.cites) {
          if (_isSymbolImageFont(font, procs)) {
            _symbolFonts.add(font);
            _symbolGlyphs = true;
          } else {
            type3CitesResource = true;
          }
          return;
        }
      }
      _type3Judged.add(font);
    }

    // Police Type3 [font] (voir plus haut) : procédures mesurées, ressources
    // parcourues. Chaque procédure est relue par [glyphCitesResource] sur
    // les octets de sa mesure (P2-498), une fois pour le document, que la
    // police soit nommée dans un contenu lu ou seulement atteinte par la
    // marche prudente : le verdict est prêt si une page suivante la nomme
    // ([checkGlyphs]), sans second décodage. Reprise 2 de #859 : une police
    // jugée seulement quand elle était nommée était décodée une seconde fois
    // sur la page qui la nommait après l'avoir mesurée ailleurs (3,0 × la
    // mesure de `main`, compté en octets). Ni relecture une fois la page
    // condamnée ni relecture d'un verdict connu : le coût reste celui de la
    // mesure plus une lecture linéaire (sonde sur #859 : un glyphe non
    // dessiné de 30 Mo décodés passait de 0,58 s à 2,2 s).
    void type3(CosDictionary font, CosDictionary resources, int depth) {
      if (!type3Walked.add(font)) return;
      final procs = cos.resolve(font['CharProcs']);
      var whole = procs is! CosDictionary;
      var colors = false;
      if (procs is CosDictionary) {
        for (final proc in procs.entries.values) {
          _work?.type3ProcsWalked++;
          final stream = cos.resolve(proc);
          fontStream(proc,
              onDecoded: stream is! CosStream
                  ? null
                  : (bytes) {
                      // Lexèmes de la procédure (P2-555), sur les octets de
                      // la mesure.
                      _glyphTokens[stream] ??= bytes == null
                          ? (first: 0, again: 0, popsCaller: false)
                          : glyphCost(bytes, _maxTokens + 1);
                      if (type3CitesResource ||
                          _glyphCites.containsKey(stream)) {
                        return;
                      }
                      _glyphCites[stream] = scan(bytes);
                    });
          if (stream is! CosStream) continue;
          switch (_glyphCites[stream]) {
            case GlyphCitation.none:
              break;
            case GlyphCitation.colors:
              colors = true;
            // `null` : illisible, page déjà condamnée, ou flux mesuré par un
            // autre chemin.
            case GlyphCitation.cites || null:
              whole = true;
          }
        }
      }
      final own = cos.resolve(font['Resources']);
      final inner = own is CosDictionary ? own : resources;
      if (!whole) {
        final spaces = cos.resolve(inner['ColorSpace']);
        if (colors && spaces is CosDictionary) {
          walk(null, CosDictionary({'ColorSpace': spaces}), depth, false);
        }
        return;
      }
      if (!hasNested(inner)) return;
      if (depth >= maxDepth) throw const PdfNestingTooDeep();
      walk(null, inner, depth + 1, false);
    }

    // Flux des polices citées par [content] dans [resources], que la
    // bibliothèque décode en chargeant la police, hors de toute mesure
    // jusque-là. Un prédicteur TIFF à ligne vide y tournait sans fin, et le
    // minuteur, vérifié entre deux pages, n'y pouvait rien : P2-459 pour les
    // tables `/ToUnicode` (cas P1 de la sonde sur #803), P2-465 pour les
    // programmes de police et la `/CIDToGIDMap` des polices descendantes
    // (cas H12 à H15 de la sonde sur #808). Ils passent par la même mesure
    // que les flux de contenu : mêmes filtres, mêmes paramètres acceptés,
    // même plafond. Chaque flux est compté une fois par page, et décodé une
    // fois pour tout le document.
    void fontStreams(
        List<Uint8List>? content, CosDictionary resources, int depth) {
      final fonts = cos.resolve(resources['Font']);
      if (fonts is! CosDictionary) return;
      final keys = fonts.entries.keys;
      final used = content == null ? keys : namesUsedIn(content, keys);
      for (final name in used) {
        final font = cos.resolve(fonts[name]);
        if (font is! CosDictionary) continue;
        pageFonts.add(font);
        fontStream(font['ToUnicode']);
        descriptor(font['FontDescriptor']);
        // Police composite (Type0) : la police descendante porte son propre
        // descripteur et, pour une CIDFontType2, la `/CIDToGIDMap`.
        final descendants = cos.resolve(font['DescendantFonts']);
        final list = descendants is CosArray
            ? descendants.items
            : descendants is CosDictionary
                ? [descendants]
                : const <CosObject>[];
        for (final item in list) {
          final descendant = cos.resolve(item);
          if (descendant is! CosDictionary) continue;
          descriptor(descendant['FontDescriptor']);
          fontStream(descendant['CIDToGIDMap']);
        }
        final subtype = font['Subtype'];
        if (subtype is CosName && subtype.value == 'Type3') {
          type3(font, resources, depth);
          if (content != null && !type3CitesResource) checkGlyphs(font);
          if (content != null || depth == 0) type3Named.add(font);
        }
      }
    }

    // Flux d'un espace de couleur, d'un dégradé ou d'une fonction (P2-501,
    // sonde P2-499 § 1) : profils ICC, fonctions échantillonnées (type 0) ou
    // calculées (type 4), flux d'un dégradé à maillage. La bibliothèque les
    // décode en dessinant, hors de toute mesure jusque-là : un prédicteur
    // TIFF à ligne vide y tournait sans fin (32 PDF de 1 Ko). Ils passent
    // par la mesure des flux de police : mêmes filtres, même plafond, décodés
    // une fois pour le document, comptés pour chaque page qui les atteint.
    //
    // La marche sous l'objet est faite une fois pour le document
    // ([_colorFind]) ; la page reprend la liste des flux trouvés. Un nom
    // d'espace trouvé en chemin (base d'un Indexed, remplacement d'une
    // Séparation) est cherché dans [resources], comme le fait la
    // bibliothèque. Une page ne compte chaque objet de départ qu'une fois
    // par rôle ([colorRoots]).
    final colorRoots = <_ColorRole, Set<CosObject>>{
      for (final r in _ColorRole.values) r: Set<CosObject>.identity(),
    };
    // Poids de l'ombre la plus lourde citée par la page (P2-616,
    // [_shadingWeight]) : par `sh` (dictionnaires `/Shading`) et par
    // peinture sous un motif d'ombre (`/PatternType 2`). Chaque `sh` et
    // chaque peinture comptent au poids de la plus lourde : un de trop,
    // jamais un de moins, sans résoudre les noms opération par opération.
    var shWeight = 0;
    var patternWeight = 0;
    // Motif de pavage cité par la page (P2-620) : un nom de motif non
    // résolu pèse alors au moins [_tilingPaintTokens].
    var tilingCited = false;
    // Opérations du contenu de la page relevées par le curseur pour les
    // motifs de pavage (P2-629) : remplissages qui exécutent vraiment une
    // cellule, par nom de motif ; null si aucun n'a été relevé.
    _ContentOps? pageFillOps;
    int sizeOf(CosStream stream) => sizes[stream] ?? 0;
    void colorStreams(
        _ColorRole role, CosObject? entry, CosDictionary resources) {
      final root = cos.resolve(entry);
      if (!colorRoots[role]!.add(root)) return;
      final found = _colorFind(role, root);
      for (final stream in found.streams) {
        fontStream(stream);
      }
      if (found.names.isEmpty) return;
      final spaces = cos.resolve(resources['ColorSpace']);
      if (spaces is! CosDictionary) return;
      for (final name in found.names) {
        final named = spaces[name];
        if (named != null) colorStreams(_ColorRole.space, named, resources);
      }
    }

    // Formulaire ou motif de pavage [object], cité depuis [resources] au
    // niveau [depth] : mesuré, puis parcouru au niveau suivant.
    //
    // [inMask] : exécuté pour calculer un masque souple (P2-518).
    //
    // Renvoie les exécutions de formulaires qu'entraîne **une** exécution de
    // [object], la sienne comprise (P2-502). Le compte est gardé par couple
    // (objet, ressources) : la marche reste linéaire, et un formulaire
    // atteint par deux chemins compte pour chacun. Un formulaire qui se cite
    // lui-même, encore en cours de marche, est refusé (P2-546, ci-dessous).
    //
    // [pattern] : [object] est un motif de pavage.
    //
    // [executes] : la citation est une vraie exécution (reprise P2-546) ;
    // consulté seulement si [object] est déjà en cours de marche. Absent :
    // la citation est une exécution (motif, masque souple).
    int nested(
        CosStream object, CosDictionary resources, int depth, bool inMask,
        {bool pattern = false, bool Function()? executes}) {
      final own = cos.resolve(object.dictionary['Resources']);
      final inner = own is CosDictionary ? own : resources;
      final seenWith =
          (inMask ? walkedInMask : walked).putIfAbsent(object, Set.identity);
      if (!seenWith.add(inner)) {
        // Encore en cours de marche : un cycle (P2-546). Sonde de #907 : un
        // formulaire qui se dessine 10 fois, ou un cycle A → B → A,
        // comptait pour une exécution, et `pdf_graphics` le ré-exécute
        // jusqu'à sa profondeur maximale (16 niveaux de formulaires) : plus
        // de 20 s. Refus comme imbrication excessive, au-delà des 8 niveaux
        // de P2-466 dès le premier tour. Sauf si un motif de pavage est sur
        // le cycle : la bibliothèque le voit déjà actif et remplit en
        // couleur unie (`_activeTilingPatterns`), le cycle s'arrête là.
        for (var i = active.length - 1; i >= 0; i--) {
          final (o, r) = active[i];
          if (!identical(o, object) || !identical(r, inner)) continue;
          var cut = false;
          for (var j = i; j < active.length && !cut; j++) {
            cut = activePatterns.contains(active[j].$1);
          }
          // Reprise (sonde de #921, T01 à T09) : avec des ressources
          // partagées, le nom du formulaire apparaît dans son propre contenu
          // sans qu'il s'y dessine (police, `BMC`, chaîne, commentaire du
          // même nom) ; le relevé large de [namesUsedIn] le prenait pour un
          // cycle, refusé à tort. Seul un `Do` exécuté ferme un cycle ; une
          // simple mention compte pour une exécution, comme sur `main`.
          if (!cut && (executes == null || executes())) {
            throw const PdfNestingTooDeep();
          }
          break;
        }
        return runsOf[object]?[inner] ?? 1;
      }
      if (depth >= maxDepth) throw const PdfNestingTooDeep();
      active.add((object, inner));
      if (pattern) activePatterns.add(object);
      // Mesuré une fois par page (la bibliothèque garde le contenu analysé
      // d'un formulaire dessiné plusieurs fois) ; ses octets sont gardés le
      // temps de la mesure de la page, pour un formulaire sans `/Resources`
      // atteint depuis d'autres ressources.
      final Uint8List? bytes = sizes.containsKey(object)
          ? formBytes[object]
          : (formBytes[object] = measure(object));
      // Exécuté comme du contenu : ses lexèmes comptent pour la page, une
      // fois par marche (P2-503).
      if (bytes != null && !tokensOf.containsKey(object)) {
        addTokens(object, bytes);
      }
      // Illisible ici : tout ce qu'il pourrait citer est compté (prudence).
      final runs = plus(
          1, walk(bytes == null ? null : [bytes], inner, depth + 1, inMask));
      active.removeLast();
      if (pattern) activePatterns.remove(object);
      runsOf.putIfAbsent(object, Map.identity)[inner] = runs;
      return runs;
    }

    walk = (List<Uint8List>? content, CosDictionary resources, int depth,
        bool inMask) {
      var runs = 0;
      // Texte dans un masque souple (P2-518). Sonde de #872, reproduite sur
      // `main` (compte rendu de l'agent C sur #882) : `pdf_graphics` exécute
      // le groupe `/G` d'un `/SMask` pour calculer le masque, pas pour la
      // page ; le texte qu'il affiche (par `Tj` ou `TJ`, ou dans un
      // formulaire qu'il dessine) était absent de l'extraction, document
      // accepté. Relevé large (tout opérateur d'affichage de texte) : un
      // refus de trop, jamais une perte. Un contenu illisible ici l'est aussi
      // pour la bibliothèque, qui le lit vide. Lecture lexicale
      // ([contentShowsText]) : seuls les opérateurs comptent, pas les octets
      // d'une image en ligne ni ceux d'une chaîne (sonde de #898).
      if (inMask && !softMaskText && content != null) {
        softMaskText = content.any((part) {
          _work?.scannedBytes += part.length;
          return contentShowsText(part);
        });
      }
      fontStreams(content, resources, depth);
      final xObjects = cos.resolve(resources['XObject']);
      if (xObjects is CosDictionary) {
        final keys = xObjects.entries.keys;
        final drawn = content == null ? keys : namesUsedIn(content, keys);
        // Nombre de `Do` par nom (P2-502) ; un nom relevé sans `Do` lisible
        // (contenu illisible, autre forme) compte pour une exécution.
        // Relevé fait au premier formulaire dessiné seulement.
        Map<String, int>? draws;
        // Opérations relevées par le curseur de la bibliothèque, au besoin
        // seulement ([executes] : un cycle à juger).
        _ContentOps? ops;
        var opsRead = false;
        for (final name in drawn) {
          final object = cos.resolve(xObjects[name]);
          if (object is! CosStream) continue;
          final subtype = object.dictionary['Subtype'];
          if (subtype is! CosName || subtype.value != 'Form') continue;
          draws ??= content == null ? const <String, int>{} : doCounts(content);
          final n = draws[name] ?? 1;
          runs = plus(
              runs,
              times(
                  n < 1 ? 1 : n,
                  nested(object, resources, depth, inMask, executes: () {
                    // Contenu illisible ici : la bibliothèque le lit vide,
                    // aucun `Do` n'y est exécuté.
                    if (content == null) return false;
                    if (!opsRead) {
                      opsRead = true;
                      ops = _contentOps(content);
                    }
                    final lexical = ops;
                    // Illisible pour le curseur : relevé large des `Do`.
                    if (lexical == null) return draws![name] != null;
                    return (lexical.draws[name] ?? 0) > 0;
                  })));
        }
      }
      // Motifs de pavage (`/PatternType 1`) : un flux de contenu, avec ses
      // ressources, que la bibliothèque exécute pour remplir une forme
      // (sonde sur #808, H09 : une police en P1 citée par un motif faisait
      // boucler la lecture). Un motif de dégradé n'est pas un flux : ses
      // flux (fonctions, espace de couleur, maillage) sont mesurés (P2-501).
      final patterns = cos.resolve(resources['Pattern']);
      _ContentOps? fillOps;
      var fillOpsRead = false;
      if (patterns is CosDictionary) {
        final keys = patterns.entries.keys;
        final used = content == null ? keys : namesUsedIn(content, keys);
        for (final name in used) {
          final object = cos.resolve(patterns[name]);
          if (object is CosStream) {
            // Cellule exécutée à chaque remplissage (P2-546, sonde de #907 :
            // 50 remplissages d'un motif qui dessine une chaîne de
            // formulaires duraient plus de 20 s, le motif comptait une
            // fois) : `pdf_graphics` 16.2.0 (`_fillWithTilingPattern`) la
            // rejoue une fois par carreau sous 4 carreaux, l'enregistre une
            // fois au-delà, soit 3 exécutions au plus par remplissage. Les
            // formulaires de la cellule sont comptés pour 3 exécutions par
            // remplissage fait avec ce motif ([_contentOps]) ; le motif
            // lui-même reste compté une fois, comme avant, pour qu'un motif
            // sans formulaire ne refuse rien de plus.
            //
            // Reprise (sonde de #921, S10, S11) : la première version
            // comptait toute peinture de la page ; une page de 5 000 `Tj`
            // remplie une fois avec un motif de 15 formulaires était
            // refusée. Contenu illisible pour le curseur : toute peinture
            // compte ([paintCount], relevé large). Motif cité sans
            // remplissage relevé (hérité par un formulaire…) : un.
            if (_patternShading(object) == null) tilingCited = true;
            final cell =
                nested(object, resources, depth, inMask, pattern: true);
            if (!fillOpsRead && content != null) {
              fillOpsRead = true;
              fillOps = _contentOps(content,
                  glyphsFill: _glyphsFillIn(cos, resources));
              if (depth == 0) pageFillOps = fillOps;
            }
            final paints = content == null
                ? 1
                : fillOps == null
                    ? paintCount(content)
                    : fillOps.fills[name] ?? 0;
            runs = plus(
                runs,
                plus(
                    1,
                    times(3 * (paints < 1 ? 1 : paints),
                        cell > 1 ? cell - 1 : 0)));
          }
          // Motif d'ombre : dictionnaire, ou flux dont le type n'est pas 1
          // (P2-617 : `pdf_graphics` 16.2.0 ne traite en pavage qu'un flux
          // de `/PatternType 1` ; un flux de `/PatternType 2` y peint son
          // `/Shading` comme un dictionnaire, que P2-616 ne pesait pas).
          final shadingOf = _patternShading(object);
          if (shadingOf != null) {
            colorStreams(_ColorRole.shading, shadingOf, resources);
            patternWeight =
                max(patternWeight, _shadingWeight(shadingOf, sizeOf));
          }
        }
      }
      // Espaces de couleur (profil ICC, fonction de teinte d'une Séparation
      // ou d'un DeviceN, table d'un Indexed) et dégradés (fonctions, flux
      // d'un maillage) cités par le contenu (P2-501).
      for (final (key, role) in const [
        ('ColorSpace', _ColorRole.space),
        ('Shading', _ColorRole.shading),
      ]) {
        final dict = cos.resolve(resources[key]);
        if (dict is! CosDictionary) continue;
        final keys = dict.entries.keys;
        final used = content == null ? keys : namesUsedIn(content, keys);
        for (final name in used) {
          colorStreams(role, dict[name], resources);
          if (role == _ColorRole.shading) {
            shWeight = max(shWeight, _shadingWeight(dict[name], sizeOf));
          }
        }
      }
      // Masques souples des états graphiques cités (`/SMask` : un
      // formulaire `/G`, exécuté avec ses ressources, et sa fonction de
      // transfert `/TR`) (P2-501).
      final states = cos.resolve(resources['ExtGState']);
      if (states is CosDictionary) {
        final keys = states.entries.keys;
        final used = content == null ? keys : namesUsedIn(content, keys);
        for (final name in used) {
          final state = cos.resolve(states[name]);
          if (state is! CosDictionary) continue;
          // Police choisie par l'état graphique (`/Font [police corps]`,
          // P2-530) : une Type3 y est mesurée et jugée comme si le contenu
          // la nommait par `Tf`. Compte rendu de l'agent C sur #882 (sonde
          // de #859, « T3 posée par `gs` ») : la même Type3 dont un glyphe
          // affiche du texte était refusée choisie par `Tf`, acceptée
          // choisie par `gs`, et le texte du glyphe absent. `pdf_graphics`
          // 16.2.0 n'applique pas cette entrée (relu dans son code) ; la
          // règle n'ajoute que des refus, et ne change rien à ce qu'elle lit.
          final stateFont = cos.resolve(state['Font']);
          if (stateFont is CosArray && stateFont.length > 0) {
            final font = cos.resolve(stateFont[0]);
            final subtype = font is CosDictionary ? font['Subtype'] : null;
            if (font is CosDictionary &&
                subtype is CosName &&
                subtype.value == 'Type3') {
              type3(font, resources, depth);
              if (content != null && !type3CitesResource) checkGlyphs(font);
            }
          }
          final mask = cos.resolve(state['SMask']);
          if (mask is! CosDictionary) continue;
          final group = cos.resolve(mask['G']);
          if (group is CosStream) {
            runs = plus(runs, nested(group, resources, depth, true));
          }
          colorStreams(_ColorRole.function, mask['TR'], resources);
        }
      }
      return runs;
    };

    // Flux de `/Contents` dans l'ordre de leurs citations, répétitions
    // comprises (P2-546) : la bibliothèque les joint en un seul flux logique
    // (`PdfPage.contentBytes`), autant de fois qu'ils sont cités. Sonde de
    // #907 : un `Do` cité par un flux répété, ou séparé de son nom par la
    // frontière de deux flux, n'était pas compté.
    final parts = <Uint8List>[];
    final partOf = Map<CosStream, Uint8List>.identity();
    var opaque = false;
    // Lexèmes des flux de `/Contents`, citations répétées comprises (P2-564),
    // et leurs chaînes (P2-602).
    var contentTokens = 0;
    var contentStrings = 0;
    var contentShadings = 0;
    var contentFontSets = 0;
    var contentPatternPaints = 0;
    // Par nom, citations répétées comprises (P2-617).
    final contentShadingNames = <String?, int>{};
    final contentPaintNames = <String?, int>{};
    void names(CosStream stream) {
      for (final (from, into) in [
        (shadingNamesOf[stream], contentShadingNames),
        (paintNamesOf[stream], contentPaintNames),
      ]) {
        if (from == null) continue;
        for (final MapEntry(:key, :value) in from.entries) {
          into[key] = (into[key] ?? 0) + value;
        }
      }
    }

    void part(CosStream stream) {
      final known = sizes[stream];
      if (known != null) {
        // Nouvelle citation du même flux : concaténé une fois de plus, avec
        // son séparateur.
        pageBytes += known + 1;
        if (pageBytes > _maxPerPage) throw const PdfDecodedTooLarge();
        final bytes = partOf[stream];
        if (bytes != null) parts.add(bytes);
        final tokens = tokensOf[stream];
        if (tokens != null) {
          pageTokens += tokens;
          contentTokens += tokens;
          contentStrings += stringsOf[stream]!;
          contentShadings += shadingsOf[stream]!;
          contentFontSets += fontSetsOf[stream]!;
          contentPatternPaints += patternPaintsOf[stream]!;
          names(stream);
          if (pageTokens > _maxTokens) throw const PdfTooManyOperators();
        }
        return;
      }
      final bytes = measure(stream);
      if (bytes == null) {
        opaque = true;
      } else {
        parts.add(bytes);
        partOf[stream] = bytes;
        addTokens(stream, bytes);
        contentTokens += tokensOf[stream]!;
        contentStrings += stringsOf[stream]!;
        contentShadings += shadingsOf[stream]!;
        contentFontSets += fontSetsOf[stream]!;
        contentPatternPaints += patternPaintsOf[stream]!;
        names(stream);
      }
    }

    final contents = cos.resolve(page.dict['Contents']);
    if (contents is CosStream) part(contents);
    if (contents is CosArray) {
      for (final item in contents.items) {
        final stream = cos.resolve(item);
        if (stream is CosStream) part(stream);
      }
    }
    final resources = cos.resolve(page.resources);
    var formRuns = 0;
    if (resources is CosDictionary) {
      final runs = walk(opaque ? null : parts, resources, 0, false);
      formRuns = runs;
      final work = _work;
      if (work != null && runs > work.formExecutions) {
        work.formExecutions = runs;
      }
      // Budget d'exécutions de formulaires (P2-502) : vérifié après la
      // marche, qui reste linéaire, avant toute exécution par la bibliothèque.
      if (runs > _maxFormRuns) throw const PdfTooManyFormRuns();
    }
    // Profils de sortie du document (P2-529), que la bibliothèque décode en
    // lisant toute page : mesurés comme un profil ICC de page.
    for (final profile in _outputProfiles) {
      fontStream(profile, outputProfile: true);
    }
    _decodedTotal += newForDocument;
    if (type3CitesResource) throw const PdfType3CitesResource();
    if (softMaskText) throw const PdfSoftMaskText();
    // Lexèmes exécutés, ré-exécutions comprises (P2-564, spec P2-562), après
    // les jugements P2-498 et P2-518 : une page condamnée pour une citation
    // ou un texte de masque garde son motif (sonde de #932, A21 : le motif
    // passait de `texte_masque_souple` à `plafond_operateurs`).
    //
    // Remplace le relevé de P2-555, qui comptait une fois la procédure de
    // tout code présent dans une chaîne de la page, toutes polices
    // confondues : sonde de #932, familles F4 et C2, une page dont le code
    // d'un glyphe lourd n'apparaissait qu'en Helvetica était refusée, et un
    // glyphe affiché en 20 tailles ne comptait qu'une fois.
    //
    // Sans formulaire, motif, masque ni Type3 nommée, rien n'est ré-exécuté :
    // le compte de la marche est déjà celui des lexèmes exécutés, et la page
    // ne paie rien de plus.
    var executed = pageTokens;
    // Poids des chaînes pour le budget du document (P2-602) : celui du
    // lexique des contenus, ou, si la page est exécutée à blanc, les
    // passages de texte qu'elle émet, rejeux de formulaires et de cellules
    // compris (le plus grand des deux).
    var strings = contentStrings;
    // Changements de police exécutés (P2-611) : ceux des contenus, ou, si
    // la page est exécutée à blanc, ceux de ses formulaires et cellules
    // compris.
    var fontSets = contentFontSets;
    // Poids d'un `sh` et d'une peinture sous un motif dont le nom n'est pas
    // résolu (P2-617) : l'ombre la plus lourde de la page, comme P2-616 ;
    // un `sh` jamais moins que [_shadingTokens]. Une peinture jamais moins
    // qu'un remplissage de pavage si la page en cite un (P2-620) : le nom
    // non résolu peut être le sien.
    final shFallback = max(_shadingTokens, shWeight);
    final paintFallback = max(tilingCited ? _tilingPaintTokens : 0,
        patternWeight == 0 ? 0 : max(_shadingTokens, patternWeight));
    // Ombres exécutées à blanc (P2-610, P2-616, P2-617) : chaque `sh` et
    // chaque peinture sous un motif au poids de sa propre ombre, rejeux de
    // formulaires et de cellules compris.
    var executedShadingCost = 0;
    // Codes affichés en police Type3, rejeux compris (P2-609).
    var type3Codes = 0;
    if (type3Named.isNotEmpty || formBytes.isNotEmpty) {
      final (
        :tokens,
        :shows,
        :chars,
        :shadingCost,
        fontSets: executedFontSets,
        :glyphShows,
      ) = _executedTokens(parts, contentTokens, resources, formBytes, sizes,
          tokensOf, shFallback, paintFallback);
      executed = max(executed, tokens);
      strings = max(strings, _stringBase * shows + chars);
      executedShadingCost = shadingCost;
      fontSets = max(fontSets, executedFontSets);
      type3Codes = glyphShows;
    }
    // Ombres de la page (P2-610), jugées sur la page seule : une page de
    // 400 000 `sh` à fonction PostScript, 800 000 lexèmes, passait sous le
    // budget de la page et se lisait en 9 s (sonde de #999). Chaque `sh` et
    // chaque peinture sous un motif d'ombre pèsent l'ombre la plus lourde
    // de la page (P2-616) ; un `sh` jamais moins que [_shadingTokens].
    //
    // Reprise P2-617 (décision 134, sonde de #1014) : chacun pèse sa propre
    // ombre, nommée dans les ressources du flux qui l'exécute ; un nom
    // inconnu pèse la plus lourde, comme avant. Le compte des contenus
    // (noms relevés dans les ressources de la page) et celui de l'exécution
    // à blanc (formulaires et cellules compris) : le plus grand des deux.
    var shadingCost = 0;
    for (final MapEntry(:key, :value) in contentShadingNames.entries) {
      shadingCost += value * _shCost(resources, key, shFallback);
    }
    for (final MapEntry(:key, :value) in contentPaintNames.entries) {
      // Motif de pavage (P2-629) : seuls les remplissages qui exécutent la
      // cellule, relevés par le curseur, pèsent un remplissage de pavage ;
      // les autres peintures relevées sont des affichages en police sans
      // contours, qui parcourent la cellule d'un motif coloré
      // ([tilingTextColorCost], P2-630).
      final fillOps = pageFillOps;
      final cell = _tilingCell(resources, key);
      final cellTokens = cell == null ? null : tokensOf[cell];
      if (fillOps != null &&
          key != null &&
          cell != null &&
          cellTokens != null) {
        final fills = fillOps.fills[key] ?? 0;
        shadingCost += fills * _tilingPaintTokens +
            (value > fills ? value - fills : 0) *
                tilingTextColorCost(cell,
                    (bytes: formBytes[cell], tokens: cellTokens), _doc.cos);
      } else {
        shadingCost += value * _paintCost(resources, key, paintFallback);
      }
    }
    // Comptes sans relevé par nom (aucun ne devrait manquer) : au poids le
    // plus lourd.
    final namedShadings = contentShadingNames.values.fold(0, (a, b) => a + b);
    final namedPaints = contentPaintNames.values.fold(0, (a, b) => a + b);
    if (contentShadings > namedShadings) {
      shadingCost += (contentShadings - namedShadings) * shFallback;
    }
    if (contentPatternPaints > namedPaints) {
      shadingCost += (contentPatternPaints - namedPaints) * paintFallback;
    }
    shadingCost = max(shadingCost, executedShadingCost);
    if (shadingCost > _maxPageShadingTokens) {
      throw const PdfTooManyOperators();
    }
    // Chargements de police (P2-611) : au plus un par police citée tant
    // que la page en cite moins que le cache de la bibliothèque n'en garde
    // ([_fontCacheEntries]) ; au-delà, chaque `Tf` peut recharger la
    // sienne. Jugés sur la page seule, puis dans le budget du document.
    final fontLoads =
        pageFonts.length <= _fontCacheEntries ? pageFonts.length : fontSets;
    if (_fontLoadTokens * fontLoads > _maxPageFontTokens) {
      throw const PdfTooManyOperators();
    }
    // Budget du document (P2-602), après ceux de la page : une page qui
    // dépasse le sien garde son motif. Le même motif, car c'est le même
    // compte, pondéré et sommé ; la page n'est pas remise à la bibliothèque.
    //
    // La première page n'est jugée que par ses propres budgets : le budget
    // du document ne change le verdict d'aucun document d'une page (un
    // éventail de 111 110 formulaires, lu en 0,6 s, pèse plus de 2 000 000
    // avec le poids des dessins).
    _documentTokens += _documentCost(
      executed: executed,
      pageTokens: pageTokens,
      strings: strings,
      formRuns: formRuns,
      shadingCost: shadingCost,
      fontLoads: fontLoads,
      type3Codes: type3Codes,
    );
    _pagesCounted++;
    _work?.documentTokens = _documentTokens;
    if (_pagesCounted > 1 && _documentTokens > _documentBudget(_pagesCounted)) {
      throw const PdfTooManyOperators();
    }
  }

  /// Budget du document après [pages] pages jugées (P2-602, reprise 1 de
  /// #999) : deux budgets de page, plus [_documentTokensPerPage] par page
  /// jugée, sans dépasser le plafond [_maxDocumentTokens].
  ///
  /// Pourquoi une part par page : un plafond fixe (2 000 000, tête
  /// précédente) refusait des documents sains longs que `main` lit en moins
  /// de 1,6 s (sonde de #999 : 100 et 200 pages de texte placé glyphe par
  /// glyphe, 150 pages de graphiques à 5 000 points, 20 et 40 pages de
  /// texte vectorisé, 5 sur 13). Ces pages pèsent de 15 000 à 125 000 :
  /// elles ne consomment jamais la part des deux premières pages. Une page
  /// lourde, elle, dépasse sa part : deux pages de plus de 1 150 000 sont
  /// refusées dès la deuxième.
  ///
  /// Pourquoi un plafond : sans lui, des pages chacune un peu au-dessus de
  /// leur part se liraient jusqu'au plafond de pages (200). Le plafond, huit
  /// budgets de page, vaut au plus 2 s de lecture sur la machine de la
  /// mesure (0,25 µs par unité ; 60 pages de 28 000 `(a) Tj`, lues en 2,4 s
  /// par `main`, sont refusées en 1,7 s). Il refuse le plus lourd des
  /// documents sains longs mesurés (200 pages de 3 000 glyphes placés un à
  /// un, 8 400 000, lu en 1,5 s par `main`) : voir `LIMITES.md`. Sept
  /// budgets refusaient aussi 200 pages de texte crénelé (7 000 000).
  int _documentBudget(int pages) {
    if (!_documentShares) return _maxDocumentTokens;
    final share = 2 * _maxTokens + _documentTokensPerPage * pages;
    return share < _maxDocumentTokens ? share : _maxDocumentTokens;
  }

  /// Part de chaque page jugée dans le budget du document (P2-602).
  static const int _documentTokensPerPage = 150000;

  /// Unités d'une page dans le budget du document (P2-602) : une estimation
  /// du temps de lecture par la bibliothèque, en unités d'environ 0,25 µs
  /// (machine de la mesure), à partir des seuls comptes de la marche.
  ///
  /// - [executed] : les lexèmes exécutés que borne `maxTokensPerPage`,
  ///   rabais des tracés redessinés compris (P2-590).
  /// - Le redessin compte une seconde fois (`executed - pageTokens`) : le
  ///   rabais d'un huitième sert le budget de la page, mais redessiner reste
  ///   plus cher qu'il ne le dit. Mesure : 100 000 `n` × 72, 988 000
  ///   lexèmes comptés, lus en 0,48 s, soit 1 900 000 unités ; 15 000 `n` ×
  ///   72, 149 000 comptés, 74 ms.
  /// - Chaque dessin de formulaire pèse [_formRunTokens] de plus.
  /// - [strings] : le poids des chaînes ([_lastStringWeight]), celles des
  ///   contenus de la page (citations répétées comprises), ou, si la page
  ///   est exécutée à blanc, ses passages de texte ([PdfExecutedTokens.shows]
  ///   et [PdfExecutedTokens.chars]), redessins de formulaires compris : une
  ///   chaîne n'est jamais rabattue par P2-590.
  ///
  /// Pages mesurées (machine de la reprise ; unités, temps de `main`) :
  /// `(a) Tj` × 480 000, 3 360 000 et 0,85 s ; 100 000 `n` × 72, 1 876 000
  /// et 0,48 à 0,58 s ; 2 000 glyphes vectorisés de 8 courbes, 122 000 et
  /// 27 ms ; 3 000 glyphes placés un à un, 42 000 et 7,4 ms (compté large :
  /// les nombres de `Tm` coûtent peu).
  static int _documentCost({
    required int executed,
    required int pageTokens,
    required int strings,
    required int formRuns,
    required int shadingCost,
    required int fontLoads,
    required int type3Codes,
  }) {
    final redrawn = executed > pageTokens ? executed - pageTokens : 0;
    return executed +
        redrawn +
        _formRunTokens * formRuns +
        strings +
        shadingCost +
        _fontLoadTokens * fontLoads +
        _type3CodeTokens * type3Codes;
  }

  /// Poids d'un opérateur `sh` dans le budget du document, en unités
  /// d'environ 0,25 µs (P2-610, sonde de #999, 2e passage).
  ///
  /// Pourquoi : `sh` ne comptait que ses deux lexèmes. Or `pdf_graphics`
  /// 16.2.0 relit l'ombre et sa fonction à chaque `sh` (`_applyShading`
  /// appelle `PdfShading.parse` sans cache) puis la convertit en dégradé.
  /// Mesures (une passe, ombre axiale) : avec une fonction PostScript
  /// (type 4), environ 22 µs par `sh` sur la machine de la sonde (20 000
  /// `sh` par page, 60 pages lues en 26 s) et 46 µs sur celle de la PR ;
  /// avec une fonction exponentielle (type 2), 8 µs sur celle de la PR.
  /// 128 unités, 32 µs à 0,25 µs l'unité, comptent le cas PostScript au
  /// moins une fois et demie sur la machine de la sonde, tous les `sh` au
  /// même prix (un de trop, jamais un de moins). Un document de 200 pages
  /// de 100 dégradés pèse ainsi 2 560 000 unités : il reste lu.
  static const int _shadingTokens = 128;

  /// Poids d'un remplissage sous un motif de pavage, en unités d'environ
  /// 0,25 µs (P2-620, sonde de #1020) : 40, soit 10 µs.
  ///
  /// Pourquoi : depuis P2-617, ce remplissage pesait 0, ses cellules étant
  /// comptées à part ; une cellule vide ne comptait donc rien. Or
  /// `pdf_graphics` 16.2.0 (`_fillWithTilingPattern`) paie chaque
  /// remplissage avant même de lire la cellule (matrice du motif, cache des
  /// opérations), puis découpe et enregistre la cellule. Mesures de la PR
  /// (une passe, machine où 480 000 `(a) Tj` se lisent en 0,76 à 0,92 s,
  /// comme sur la machine de la mesure) : 400 000 `re f` de 10 pt (20 pages
  /// de 20 000) se lisent en 0,48 s en gris uni, 0,50 s sous un motif absent
  /// des ressources, 2,4 s sous un pavage dont la cellule n'a aucune
  /// opération, 3,5 s sous une cellule `n`. Le surcoût du pavage va donc de
  /// 5 à 8 µs par remplissage (20 à 31 unités), que la marche ne voyait pas.
  /// 40 unités le comptent au moins une fois et quart ; le coût des
  /// carreaux rejoués s'y ajoute (`PdfExecutedTokens`, P2-620). Une page
  /// de 100 000 remplissages (4 000 000 unités, lue en 0,9 s) reste sous
  /// le plafond des ombres de la page ; 20 pages de 20 000 dépassent le
  /// budget du document dès la troisième.
  static const int _tilingPaintTokens = 40;

  /// Poids d'une ombre, en unités d'environ 0,25 µs : ce que coûte un `sh`
  /// qui la peint, ou une peinture sous un motif d'ombre qui la porte
  /// (P2-616, sonde de #1009). 0 pour ce qui n'est pas une ombre.
  ///
  /// Pourquoi : `pdf_graphics` 16.2.0 garde l'ombre lue (`PdfShading.parse`
  /// a un cache), mais refait son dessin à chaque `sh` : `toGradient`
  /// évalue la fonction 33 à 61 fois (ombres axiales et radiales),
  /// `toFunctionMesh` 625 fois sur une grille de 1 150 triangles (type 1),
  /// `toMesh` redécode le flux du maillage (types 4 à 7) et évalue la
  /// fonction à chaque sommet. Le poids fixe de P2-610 (128 unités) laissait
  /// passer une page de 1 000 `sh` à fonction PostScript de 3 000
  /// opérations, lue en 6,5 s.
  ///
  /// Mesures (une machine, une passe, `bench/mesure_cout_pdf.dart`, par
  /// `sh`), et poids retenus, environ une fois et demie à deux fois la
  /// mesure (un de trop, jamais un de moins) :
  /// - axiale ou radiale, fonction PostScript de 29 octets : 20 µs (80
  ///   unités) ; de 510, 1 700, 5 100 et 17 000 octets : 97 µs, 279 µs,
  ///   840 µs et 2,6 ms, soit environ 0,6 unité par octet de programme.
  ///   Poids : 64 plus [_functionWeight] (un par octet de programme) ;
  /// - type 1, fonction PostScript de 40 octets : 400 µs (1 600 unités) ;
  ///   de 1 700 et 17 000 octets : 5,4 ms et 49 ms, environ 11,5 unités
  ///   par octet. Poids : 2 000 plus 18 fois [_functionWeight] ;
  /// - maillage libre (type 4), 8 octets par sommet : 100, 1 000 et 5 000
  ///   triangles, 89 µs, 0,77 ms et 4,1 ms, environ 0,14 unité par octet du
  ///   flux décodé. Poids : 64 plus un quart d'unité par octet ;
  /// - carreaux de Coons (type 6), 61 octets par carreau : 100 et 1 000
  ///   carreaux, 2,5 ms et 31 ms, environ 1,7 à 2 unités par octet. Poids,
  ///   types 6 et 7 : 64 plus 4 unités par octet ;
  /// - maillage à fonction (couleur = fonction d'un paramètre par sommet),
  ///   fonction PostScript de 1 700 octets : 300 et 3 000 sommets, 2,6 ms
  ///   et 26 ms. Poids ajouté : sommets × [_functionWeight] / 33, les
  ///   sommets comptés comme si chaque point ne portait que ses
  ///   coordonnées et un paramètre (plus de sommets que le flux n'en a) ;
  /// - fonctions échantillonnées (65 535 échantillons : 17 µs) et
  ///   d'assemblage (2 000 sous-fonctions : 230 µs) : un par fonction de
  ///   l'arbre, plus un par sous-fonction citée.
  ///
  /// Mesuré une fois pour le document par objet ([_shadingWeights]), sur
  /// les tailles décodées que la page vient de mesurer ([sizeOf]).
  int _shadingWeight(CosObject? entry, int Function(CosStream) sizeOf) {
    final cos = _doc.cos;
    final object = cos.resolve(entry);
    final dict = object is CosStream
        ? object.dictionary
        : object is CosDictionary
            ? object
            : null;
    if (dict == null) return 0;
    final known = _shadingWeights[object];
    if (known != null) return known;
    int intOf(String key, int fallback) {
      final v = cos.resolve(dict[key]);
      return v is CosInteger ? v.value : fallback;
    }

    final type = intOf('ShadingType', 0);
    final function = _functionWeight(dict['Function'], sizeOf, 0);
    int weight;
    if (type >= 4 && type <= 7) {
      final bytes = object is CosStream ? sizeOf(object) : 0;
      weight = 64 + (type >= 6 ? 4 * bytes : bytes ~/ 4);
      if (function > 0) {
        final bits = 2 * intOf('BitsPerCoordinate', 16).clamp(1, 32) +
            intOf('BitsPerComponent', 8).clamp(1, 32);
        final points = bytes * 8 ~/ bits;
        weight += min(points * function ~/ 33, _maxShadingWeight);
      }
    } else if (type == 1) {
      weight = 2000 + 18 * function;
    } else {
      weight = 64 + function;
    }
    weight = min(weight, _maxShadingWeight);
    _shadingWeights[object] = weight;
    return weight;
  }

  /// Poids d'une évaluation de la fonction [entry] pour [_shadingWeight]
  /// (P2-616) : un par fonction, plus un par octet de programme PostScript
  /// (type 4) et un par sous-fonction d'un assemblage (type 3) ; un tableau
  /// de fonctions, la somme. Mesuré une fois par objet
  /// ([_functionWeights]) ; au-delà de [_maxColorLevel] niveaux, rien de
  /// plus (la marche des couleurs a déjà refusé un tel graphe).
  int _functionWeight(
      CosObject? entry, int Function(CosStream) sizeOf, int level) {
    if (level > _maxColorLevel) return 0;
    final cos = _doc.cos;
    final object = cos.resolve(entry);
    final known = _functionWeights[object];
    if (known != null) return known;
    var weight = 0;
    if (object is CosArray) {
      for (final item in object.items) {
        weight += _functionWeight(item, sizeOf, level + 1);
        if (weight > _maxShadingWeight) break;
      }
    } else {
      final dict = object is CosStream
          ? object.dictionary
          : object is CosDictionary
              ? object
              : null;
      if (dict == null) return 0;
      final t = cos.resolve(dict['FunctionType']);
      final type = t is CosInteger ? t.value : -1;
      weight = 1;
      if (type == 4 && object is CosStream) weight += sizeOf(object);
      if (type == 3) {
        final functions = cos.resolve(dict['Functions']);
        if (functions is CosArray) {
          weight +=
              functions.length + _functionWeight(functions, sizeOf, level + 1);
        }
      }
    }
    weight = min(weight, _maxShadingWeight);
    _functionWeights[object] = weight;
    return weight;
  }

  /// Entrée `/Shading` d'un motif que `pdf_graphics` 16.2.0 peint comme un
  /// motif d'ombre (P2-617), ou null : un motif de pavage (flux de
  /// `/PatternType 1`, `_isTilingPattern`), ou un objet qui n'est pas un
  /// motif. Un dictionnaire sans `/Shading` rend null aussi : rien à peser.
  CosObject? _patternShading(CosObject? pattern) {
    final cos = _doc.cos;
    final dict = pattern is CosStream
        ? pattern.dictionary
        : pattern is CosDictionary
            ? pattern
            : null;
    if (dict == null) return null;
    final type = cos.resolve(dict['PatternType']);
    if (pattern is CosStream && type is CosInteger && type.value == 1) {
      return null;
    }
    return dict['Shading'];
  }

  /// Poids d'un `sh` qui nomme [name] dans [resources] (P2-617), ou
  /// [fallback] (l'ombre la plus lourde de la page) si le nom est inconnu
  /// (null), absent des ressources, ou d'une ombre que la marche n'a pas
  /// pesée : un de trop, jamais un de moins.
  int _shCost(CosObject? resources, String? name, int fallback) {
    final cos = _doc.cos;
    if (name == null || resources is! CosDictionary) return fallback;
    final group = cos.resolve(resources['Shading']);
    if (group is! CosDictionary) return fallback;
    final w = _shadingWeights[cos.resolve(group[name])];
    return w == null ? fallback : max(_shadingTokens, w);
  }

  /// Cellule du motif de pavage [name] de [resources] (P2-629) : un flux de
  /// `/PatternType 1`, comme le lit [_paintCost] ; null sinon.
  CosStream? _tilingCell(CosObject? resources, String? name) {
    final cos = _doc.cos;
    if (name == null || resources is! CosDictionary) return null;
    final group = cos.resolve(resources['Pattern']);
    if (group is! CosDictionary) return null;
    final pattern = cos.resolve(group[name]);
    if (pattern is! CosStream) return null;
    final type = cos.resolve(pattern.dictionary['PatternType']);
    return type is CosInteger && type.value == 1 ? pattern : null;
  }

  /// Poids d'une peinture sous le motif [name] de [resources] (P2-617) :
  /// [_tilingPaintTokens] pour un motif de pavage (P2-620 ; ses cellules
  /// sont comptées à part, par la marche), le poids de son ombre pour un
  /// motif d'ombre, [fallback] (le motif d'ombre le plus lourd de la page)
  /// sinon.
  int _paintCost(CosObject? resources, String? name, int fallback) {
    final cos = _doc.cos;
    if (name == null || resources is! CosDictionary) return fallback;
    final group = cos.resolve(resources['Pattern']);
    if (group is! CosDictionary) return fallback;
    final pattern = cos.resolve(group[name]);
    if (pattern is CosStream) {
      final type = cos.resolve(pattern.dictionary['PatternType']);
      if (type is CosInteger && type.value == 1) return _tilingPaintTokens;
    }
    final shading = _patternShading(pattern);
    final w = shading == null ? null : _shadingWeights[cos.resolve(shading)];
    return w == null ? fallback : max(_shadingTokens, w);
  }

  /// Poids d'ombre au plus (P2-616) : borne les produits ; une seule ombre
  /// de ce poids dépasse déjà tout budget.
  static const int _maxShadingWeight = 1 << 32;

  /// Poids des ombres et des fonctions déjà mesurés pour le document
  /// (P2-616).
  final Map<CosObject, int> _shadingWeights = Map.identity();
  final Map<CosObject, int> _functionWeights = Map.identity();

  /// Plafond des ombres d'une page, en unités (P2-610) : quatre budgets de
  /// page, environ 1 s de lecture à 0,25 µs l'unité, soit 31 250 `sh`. Une
  /// page de 20 000 `sh` à fonction PostScript (0,44 s sur la machine de la
  /// sonde) reste lue ; celle de 400 000 est refusée par la marche.
  int get _maxPageShadingTokens => 4 * _maxTokens;

  /// Entrées du cache de polices de `pdf_graphics` 16.2.0
  /// (`_sharedFontCapacity`, LRU partagé par tout le processus, clé :
  /// l'identité du dictionnaire de police) (P2-611).
  ///
  /// Tant qu'une page cite au plus ce nombre de polices, chacune est
  /// chargée au plus une fois pour la page : les entrées des documents
  /// lus avant sont plus anciennes et partent les premières. Au-delà, un
  /// cycle sur plus de 128 polices les recharge toutes à chaque `Tf`.
  static const int _fontCacheEntries = 128;

  /// Poids d'un chargement de police (`PdfFontInfo.load`) dans les budgets
  /// de la page et du document, en unités d'environ 0,25 µs (P2-611, sonde
  /// de #999, 2e passage).
  ///
  /// Pourquoi : un `Tf` ne comptait que ses trois lexèmes. Or un `Tf` qui
  /// manque le cache recharge la police (largeurs, encodage, table
  /// `/ToUnicode`, programme) : environ 50 µs sur la machine de la sonde,
  /// 77 µs sur celle de la PR, pour une police Type1 de `/Widths` et
  /// `/Differences` de 256 entrées (2 000 polices en cycle, 20 000 `Tf` par
  /// page, 20 pages lues en 20 s). 400 unités, 100 µs, comptent ce cas deux
  /// fois sur la machine de la sonde. Une police intégrée lourde coûte
  /// sans doute plus à charger : non mesuré (voir la PR).
  static const int _fontLoadTokens = 400;

  /// Plafond des chargements de police d'une page, en unités (P2-611) :
  /// quatre budgets de page, environ 1 s de lecture à 0,25 µs l'unité, soit
  /// 10 000 chargements. Un budget de page levé le lève aussi.
  int get _maxPageFontTokens => 4 * _maxTokens;

  /// Poids de plus de chaque code affiché en police Type3 dans le budget du
  /// document (P2-609, sonde de #999, 2e passage).
  ///
  /// Pourquoi : un code Type3 ne pesait que son octet de chaîne, environ une
  /// unité, et l'exécution de sa procédure une fois par état (#943). Or la
  /// bibliothèque refait pour chaque code le placement du glyphe gardé et
  /// l'extraction de son caractère : environ 0,5 µs (mesure de #971, et
  /// sonde : 200 pages de 40 000 codes lues en 4,2 s), soit deux unités de
  /// 0,25 µs. Trois unités de plus, quatre en tout, comptent large d'un
  /// facteur deux : la mesure de la PR (machine plus lente) donne 0,77 µs
  /// par code, et le plafond du document doit valoir 2 s sur une machine
  /// plus lente que celle de la mesure. Avec ce poids, une page de 40 000
  /// codes pèse environ 160 000 unités : le plafond est atteint avant la
  /// 51e page. Une page de 3 000 codes (police bitmap d'un export ancien)
  /// pèse 12 000 unités : 200 pages restent lues.
  static const int _type3CodeTokens = 3;

  /// Exécution à blanc de la page ([PdfExecutedTokens], P2-564) sur les
  /// contenus mesurés par [_checkDecodedSize] : renvoie les lexèmes
  /// exécutés de la page, ré-exécutions et rabais compris, et ses passages
  /// de texte avec leurs caractères (P2-602), ses opérateurs `sh` (P2-610),
  /// ses changements de police (P2-611) et ses codes Type3 (P2-609).
  ///
  /// [shadingCost] : ses `sh` et ses peintures sous un motif, chacun au
  /// poids de sa propre ombre (P2-617, [_shCost], [_paintCost]), nommée
  /// dans les ressources du flux qui l'exécute ; [shFallback] et
  /// [paintFallback] pour un nom non résolu.
  ({
    int tokens,
    int shows,
    int chars,
    int shadingCost,
    int fontSets,
    int glyphShows,
  }) _executedTokens(
      List<Uint8List> parts,
      int contentTokens,
      CosObject? resources,
      Map<CosStream, Uint8List?> formBytes,
      Map<CosStream, int> sizes,
      Map<CosStream, int> tokensOf,
      int shFallback,
      int paintFallback) {
    if (resources is! CosDictionary) {
      return (
        tokens: 0,
        shows: 0,
        chars: 0,
        shadingCost: 0,
        fontSets: 0,
        glyphShows: 0,
      );
    }
    final cos = _doc.cos;
    // Procédure de glyphe mesurée plus tôt par un autre chemin (programme de
    // police, formulaire) : décodée une fois de plus sous le plafond de la
    // page ; illisible ici, la bibliothèque la lit vide.
    Uint8List? glyphBytes(CosStream stream) {
      final decoded = decodeBounded(stream, _maxPerPage, resolve: cos.resolve);
      _work?.ruleDecodedBytes += decoded.size;
      return decoded.bytes;
    }

    final paints = Map<CosStream, int>.identity();
    final fill = Map<CosDictionary, bool>.identity();
    final count = PdfExecutedTokens(
      cos: cos,
      maxTokens: _maxTokens,
      maxRuns: _maxFormRuns,
      formContent: (stream) => sizes.containsKey(stream)
          ? (bytes: formBytes[stream], tokens: tokensOf[stream] ?? 0)
          : null,
      glyph: (stream) => _glyphTokens[stream] ??= () {
        final bytes = glyphBytes(stream);
        return bytes == null
            ? (first: 0, again: 0, popsCaller: false)
            : glyphCost(bytes, _maxTokens + 1);
      }(),
      glyphPaints: (stream) => paints[stream] ??= () {
        final bytes = glyphBytes(stream);
        return bytes == null ? 0 : paintCount([bytes]);
      }(),
      type3Procs: (font) => _type3Procs[font] ??= _type3CodeProcs(font),
      glyphsFill: (font) => fill[font] ??= _fontHasOutlines(cos, font),
      shadingWeight: (resources, name) => _shCost(resources, name, shFallback),
      patternWeight: (resources, name) =>
          _paintCost(resources, name, paintFallback),
    );
    count.run(_joinedBytes(parts), contentTokens, resources);
    return (
      tokens: count.tokens,
      shows: count.shows,
      chars: count.chars,
      shadingCost: count.shadingCost,
      fontSets: count.fontSets,
      glyphShows: count.glyphShows,
    );
  }

  /// Opérateur `BI` (image en ligne) isolé par des blancs.
  /// P2-1544 (spec P2-1512) : [font], police Type3 d'émojis en images, peut-elle
  /// être lue sans rien perdre ? Oui quand **tout** ceci est vrai, sinon le
  /// refus de P2-498 reste :
  ///
  /// - chaque procédure de `/CharProcs` ne fait que poser des images : aucun
  ///   autre opérateur que `d0`, `d1`, `q`, `Q`, `cm`, `Do`, et chaque `Do`
  ///   désigne un XObject `/Image` des ressources **propres** de la police ;
  /// - chaque code qu'elle dessine a une entrée `/ToUnicode` faite seulement
  ///   de symboles : une lettre ou un chiffre serait un mot en image donné
  ///   pour un caractère.
  bool _isSymbolImageFont(CosDictionary font, CosDictionary procs) {
    final cos = _doc.cos;
    final resources = cos.resolve(font['Resources']);
    if (resources is! CosDictionary) return false;
    final objects = cos.resolve(resources['XObject']);
    if (objects is! CosDictionary) return false;
    final codes = _type3CodeProcs(font);
    if (codes.isEmpty) return false;

    for (final entry in procs.entries.values) {
      final proc = cos.resolve(entry);
      if (proc is! CosStream) return false;
      final names = _imageProcs.putIfAbsent(proc, () => _imagesPosees(proc));
      if (names == null) return false;
      for (final name in names) {
        final image = cos.resolve(objects[name]);
        if (image is! CosStream) return false;
        final kind = cos.resolve(image.dictionary['Subtype']);
        if (kind is! CosName || kind.value != 'Image') return false;
      }
    }

    // La table seule, sans nom de police ni encodage : un code sans entrée
    // retombe sur son propre numéro (ou sur rien), et se reconnaît ainsi.
    final toUnicode = cos.resolve(font['ToUnicode']);
    if (toUnicode is! CosStream) return false;
    final table = _symbolTables.putIfAbsent(
        toUnicode,
        () => PdfFontInfo.load(
            cos,
            CosDictionary({
              'Subtype': const CosName('Type3'),
              'ToUnicode': font['ToUnicode']!,
            })));
    for (final code in codes.keys) {
      final text = table.charFor(code);
      if (text == String.fromCharCode(code) || !_onlySymbols.hasMatch(text)) {
        return false;
      }
    }
    return true;
  }

  /// Les noms que la procédure de glyphe [proc] pose par `Do`, ou `null` si
  /// elle fait autre chose que poser des images, quatre au plus.
  List<String>? _imagesPosees(CosStream proc) {
    final decoded = decodeBounded(proc, _maxPerPage, resolve: _doc.cos.resolve);
    _work?.ruleDecodedBytes += decoded.size;
    final bytes = decoded.bytes;
    if (bytes == null) return null;
    final names = <String>[];
    final cursor = ContentStreamParser.cursor(bytes);
    try {
      for (var op = cursor.nextOperator();
          op != null;
          op = cursor.nextOperator()) {
        switch (op) {
          case 'd0' || 'd1' || 'q' || 'Q' || 'cm':
            cursor.takeOperation();
          case 'Do':
            final operands = cursor.takeOperation().operands;
            if (operands.length != 1 || names.length == 4) return null;
            final name = operands.single;
            if (name is! CosName) return null;
            names.add(name.value);
          default:
            return null;
        }
      }
    } on Exception {
      return null;
    }
    return names;
  }

  /// Symboles (catégorie `So`), sélecteurs de variante, liant et teintes.
  static final RegExp _onlySymbols = RegExp(
      r'^[\p{So}\u{FE0E}\u{FE0F}\u{200D}\u{1F3FB}-\u{1F3FF}]+$',
      unicode: true);

  /// Code (0 à 255) → procédure de glyphe de la police Type3 [font], par
  /// `/Encoding /Differences` seulement, comme `pdf_graphics` 16.2.0
  /// (`PdfFontInfo._loadType3Procs`) : un code hors de `/Differences`
  /// n'exécute aucune procédure (P2-555).
  Map<int, CosStream> _type3CodeProcs(CosDictionary font) {
    final cos = _doc.cos;
    final procs = cos.resolve(font['CharProcs']);
    final encoding = cos.resolve(font['Encoding']);
    if (procs is! CosDictionary || encoding is! CosDictionary) return const {};
    final differences = cos.resolve(encoding['Differences']);
    if (differences is! CosArray) return const {};
    final result = <int, CosStream>{};
    var code = 0;
    for (final item in differences.items) {
      final resolved = cos.resolve(item);
      if (resolved is CosInteger) {
        code = resolved.value;
      } else if (resolved is CosName) {
        final proc = cos.resolve(procs[resolved.value]);
        if (proc is CosStream && code >= 0 && code < 256) result[code] = proc;
        code++;
      }
    }
    return result;
  }

  static bool _hasInlineImage(Uint8List c) {
    bool blank(int b) =>
        b == 0x20 || b == 0x0A || b == 0x0D || b == 0x09 || b == 0x0C;
    for (var i = 0; i + 1 < c.length; i++) {
      if (c[i] == 0x42 &&
          c[i + 1] == 0x49 &&
          (i == 0 || blank(c[i - 1])) &&
          (i + 2 >= c.length || blank(c[i + 2]))) {
        return true;
      }
    }
    return false;
  }
}

/// Taille décodée de [stream] sous le plafond [maxBytes] : voir
/// [decodeBounded].
int decodedSizeBounded(CosStream stream, int maxBytes,
        {CosObject Function(CosObject?)? resolve}) =>
    decodeBounded(stream, maxBytes, resolve: resolve).size;

/// Décode [stream] en appliquant sa chaîne de filtres sous le plafond
/// [maxBytes] : lève [PdfDecodedTooLarge] au dépassement, pendant le
/// décodage et non après (P2-430).
///
/// Renvoie la taille décodée et, quand la chaîne a été suivie jusqu'au bout
/// comme la suivra la bibliothèque, les octets décodés (sinon `null`) :
///
/// - `FlateDecode` : décompression bornée ([inflateZlibBounded]) ;
/// - `ASCIIHexDecode`, `ASCII85Decode` : la sortie est plus courte que
///   l'entrée, décodée par `pdf_cos` ;
/// - `LZWDecode` : taille exacte calculée d'abord sans rien produire
///   ([lzwDecodedLength], linéaire en entrée), décodage par `pdf_cos`
///   ensuite si elle tient sous le plafond (P2-455, cas L16 : l'ancien
///   critère du pire gonflement, 4 096 × la taille brute, refusait toute
///   page LZW de plus de 8 Kio bruts) ;
/// - `RunLengthDecode` : décodé par `pdf_cos` si le pire gonflement (64
///   fois) tient sous le plafond, refus sinon ;
/// - `CCITTFaxDecode` : **refus**. `pdf_cos` le décode, remplit jusqu'à
///   `/Rows` et, sans `/Rows`, produit une ligne par bit d'entrée (P2-455,
///   cas H21 à H23 : 672 octets décodés en 1,5 Go). Ce filtre d'image en
///   noir et blanc n'a pas de sens dans un flux de contenu ou de
///   formulaire : refus explicite plutôt qu'estimation ;
/// - tout autre filtre (images, chiffrement) : la bibliothèque ne le décode
///   pas et traite le flux comme vide ; la mesure s'arrête là.
///
/// Chaque filtre est appliqué avec **les mêmes paramètres** que ceux que
/// lira la bibliothèque (sonde sur #803, cas H25) : `/EarlyChange` pour
/// LZW, et le prédicteur (`/Predictor`, `/Colors`, `/BitsPerComponent`,
/// `/Columns`) après Flate et LZW, par la fonction même de `pdf_cos`
/// ([applyPredictor]). Les octets mesurés sont donc ceux que la bibliothèque
/// passera au filtre suivant, prédicteur compris. Avant, un prédicteur
/// faisait décoder LZW sans paramètres (`/EarlyChange 1`) : un flux construit
/// pour se lire en 32 Kio avec `/EarlyChange 0` et en bombe de 2 Go avec
/// `/EarlyChange 1` était estimé sur la première lecture et décodé sur la
/// seconde, sans borne. Un prédicteur porté par un filtre antérieur faisait
/// aussi mesurer LZW sur des octets qui n'étaient pas ceux de la
/// bibliothèque. Les paramètres de prédicteur que la mesure ne sait pas
/// borner sont refusés, sous un motif dédié : voir [checkPredictorParams].
///
/// Un flux illisible compte pour ce qui a été décodé : la bibliothèque le
/// traitera comme vide.
///
/// Avec [outputProfile] (profil de sortie de `/OutputIntents`, P2-529), le
/// prédicteur TIFF (`/Predictor 2`) à `/BitsPerComponent` autre que 8 ou 16
/// n'est pas refusé : `applyPredictor` de `pdf_cos` lève une erreur sur lui
/// avant toute boucle, une fois le flux inflaté, et la bibliothèque ignore
/// alors le profil sans rien perdre du texte. La mesure fait de même :
/// inflation sous plafond, comptée, puis flux lu vide (sonde sur #891 :
/// `/BitsPerComponent 1` et `4`, admis par la norme, étaient refusés alors
/// que `main` lisait le document). Sur un flux de contenu, de formulaire ou
/// de police, ce prédicteur reste refusé avec motif : le lire vide y ferait
/// perdre du texte en silence.
({int size, Uint8List? bytes}) decodeBounded(CosStream stream, int maxBytes,
    {CosObject Function(CosObject?)? resolve, bool outputProfile = false}) {
  CosObject? deref(CosObject? o) => resolve == null ? o : resolve(o);
  if (maxBytes < 0) throw const PdfDecodedTooLarge();
  final filter = deref(stream.dictionary['Filter']);
  final names = <String>[
    if (filter is CosName) filter.value,
    if (filter is CosArray)
      for (final f in filter.items)
        if (deref(f) case final CosName n) n.value,
  ];
  final paramsObject =
      deref(stream.dictionary['DecodeParms'] ?? stream.dictionary['DP']);
  final params = <CosDictionary?>[
    if (paramsObject is CosDictionary) paramsObject,
    if (paramsObject is CosArray)
      for (final p in paramsObject.items)
        if (deref(p) case final CosDictionary d) d else null,
  ];
  var data = stream.rawBytes;
  if (data.length > maxBytes && names.isEmpty) {
    throw const PdfDecodedTooLarge();
  }
  for (var i = 0; i < names.length; i++) {
    final param = i < params.length ? params[i] : null;
    try {
      switch (names[i]) {
        case 'FlateDecode' || 'Fl':
          checkPredictorParams(param, maxBytes,
              tiffBitsReadAsEmpty: outputProfile);
          data = _inflateZlibBounded(data, maxBytes);
          data = applyPredictor(data, param);
        case 'ASCIIHexDecode' || 'AHx':
          data = const AsciiHexFilter().decode(data, null);
        case 'ASCII85Decode' || 'A85':
          data = const Ascii85Filter().decode(data, null);
        case 'LZWDecode' || 'LZW':
          checkPredictorParams(param, maxBytes,
              tiffBitsReadAsEmpty: outputProfile);
          // `/EarlyChange` lu comme `LzwFilter` le lit (entier 0, sinon 1),
          // pour l'estimation comme pour le décodage.
          final early = param?['EarlyChange'];
          final earlyChange = early is CosInteger && early.value == 0 ? 0 : 1;
          final size = lzwDecodedLength(data, earlyChange: earlyChange);
          if (size > maxBytes) throw const PdfDecodedTooLarge();
          // Décodage avec le seul `/EarlyChange` de l'estimation (le
          // prédicteur est appliqué ensuite, une fois ses paramètres
          // vérifiés) : il produit exactement [size] octets.
          data = const LzwFilter().decode(
              data, CosDictionary({'EarlyChange': CosInteger(earlyChange)}));
          if (data.length != size) throw const PdfDecodedTooLarge();
          data = applyPredictor(data, param);
        case 'RunLengthDecode' || 'RL':
          if (data.length * 64 > maxBytes) throw const PdfDecodedTooLarge();
          data = const RunLengthFilter().decode(data, null);
        case 'CCITTFaxDecode' || 'CCF':
          throw const PdfDecodedTooLarge();
        default:
          return (size: data.length, bytes: null);
      }
    } on ZipBombDetected {
      throw const PdfDecodedTooLarge();
    } on PdfDecodedTooLarge {
      rethrow;
    } on PdfUnsupportedFilterParams {
      rethrow;
    } catch (_) {
      // flux abîmé : la bibliothèque le lira vide
      return (size: data.length, bytes: null);
    }
    if (data.length > maxBytes) throw const PdfDecodedTooLarge();
  }
  return (size: data.length, bytes: data);
}

/// Bornes des paramètres de prédicteur que la mesure accepte : ceux de la
/// norme (ISO 32000-1, § 7.4.4.4). `/Colors` va jusqu'à 32 (nombre maximal
/// de composantes d'un espace `DeviceN`).
const int _maxPredictorColors = 32;

/// Vérifie que le prédicteur de [params] (s'il y en a un) est de ceux que
/// [applyPredictor] traite en temps et en mémoire bornés par la taille de
/// ses données, avant tout décodage.
///
/// Les valeurs sont lues comme les lit `pdf_cos` : une valeur qui n'est pas
/// un entier direct (référence, réel) prend la valeur par défaut. Refusés
/// par [PdfUnsupportedFilterParams] (paramètre non pris en charge) :
///
/// - `/Predictor` autre que 1 (ou moins : aucun prédicteur), 2 et 10 à 15 :
///   `pdf_cos` traiterait 3 à 9 et 16 et plus comme un prédicteur PNG ;
/// - `/Colors` hors de 1 à 32, `/BitsPerComponent` hors de 1, 2, 4, 8, 16
///   (8 ou 16 seulement pour le prédicteur TIFF 2, que `pdf_cos` ne traite
///   pas autrement), `/Columns` inférieur à 1 : avec une ligne de 0 octet ou
///   moins, le prédicteur TIFF de `pdf_cos` boucle sans fin et le
///   prédicteur PNG échoue.
///
/// Refusée par [PdfDecodedTooLarge] (plafond) : une ligne de plus de
/// [maxBytes] octets, le prédicteur PNG allouant une ligne entière avant de
/// lire la moindre donnée. Ce cas reste un plafond : le paramètre est pris
/// en charge, c'est la taille qui ne l'est pas, et [maxBytes] est le budget
/// restant de la page (la même ligne passe sur une page moins chargée).
///
/// Le motif des premiers cas est dédié (P2-460) : jusque-là, ils étaient
/// refusés comme un flux qui dépasse le plafond, ce qui induisait en erreur
/// sur la cause (sonde sur #803).
///
/// Avec [tiffBitsReadAsEmpty] (profil de sortie, P2-529), le prédicteur TIFF
/// à `/BitsPerComponent` autre que 8 ou 16 est accepté sans autre
/// vérification : `applyPredictor` le rejette avant de lire `/Colors` ou
/// `/Columns`, donc sans boucle, et l'appelant traite ce rejet comme un flux
/// illisible.
void checkPredictorParams(CosDictionary? params, int maxBytes,
    {bool tiffBitsReadAsEmpty = false}) {
  int read(String key, int fallback) {
    final v = params?[key];
    return v is CosInteger ? v.value : fallback;
  }

  final predictor = read('Predictor', 1);
  if (predictor <= 1) return;
  if (predictor != 2 && (predictor < 10 || predictor > 15)) {
    throw const PdfUnsupportedFilterParams();
  }
  final colors = read('Colors', 1);
  final bitsPerComponent = read('BitsPerComponent', 8);
  final columns = read('Columns', 1);
  if (tiffBitsReadAsEmpty &&
      predictor == 2 &&
      bitsPerComponent != 8 &&
      bitsPerComponent != 16) {
    return;
  }
  final bitsOk = predictor == 2
      ? bitsPerComponent == 8 || bitsPerComponent == 16
      : const [1, 2, 4, 8, 16].contains(bitsPerComponent);
  if (colors < 1 || colors > _maxPredictorColors || !bitsOk || columns < 1) {
    throw const PdfUnsupportedFilterParams();
  }
  // colors × bitsPerComponent ≤ 512 : le produit par columns ne déborde pas
  // tant que columns reste sous 2^50.
  if (columns > (maxBytes + 1) * 8) throw const PdfDecodedTooLarge();
  final bytesPerRow = (colors * bitsPerComponent * columns + 7) ~/ 8;
  if (bytesPerRow > maxBytes) throw const PdfDecodedTooLarge();
}

/// Nombre d'octets que produit le décodage LZW de [data] par `pdf_cos`
/// (`LzwFilter`, 16.2.0 : codes de 9 à 12 bits, MSB d'abord, table remise
/// à zéro par le code 256, fin au code 257), sans prédicteur.
///
/// Seules les longueurs des entrées de la table sont tenues : temps linéaire
/// en la taille de [data], mémoire bornée (4 096 entiers), quelle que soit
/// la taille décodée. Lève [FormatException] là où `pdf_cos` échouerait
/// (code cité avant d'être défini) : la bibliothèque lirait le flux vide.
int lzwDecodedLength(Uint8List data, {int earlyChange = 1}) {
  const clearCode = 256, eodCode = 257, firstFree = 258, maxCode = 4095;
  final lengths = <int>[];
  var codeWidth = 9;
  var previous = 0; // longueur de la séquence précédente, 0 si aucune
  var buffer = 0;
  var bitsInBuffer = 0;
  var position = 0;
  var total = 0;
  while (true) {
    while (bitsInBuffer < codeWidth && position < data.length) {
      buffer = ((buffer << 8) | data[position++]) & 0xFFFFFF;
      bitsInBuffer += 8;
    }
    if (bitsInBuffer < codeWidth) break;
    bitsInBuffer -= codeWidth;
    final code = (buffer >> bitsInBuffer) & ((1 << codeWidth) - 1);
    if (code == eodCode) break;
    if (code == clearCode) {
      lengths.clear();
      codeWidth = 9;
      previous = 0;
      continue;
    }
    final int length;
    if (code - firstFree == lengths.length && previous > 0) {
      length = previous + 1;
    } else if (code < 256) {
      length = 1;
    } else if (code - firstFree < lengths.length && code >= firstFree) {
      length = lengths[code - firstFree];
    } else {
      throw const FormatException('LZW');
    }
    total += length;
    if (previous > 0 && firstFree + lengths.length <= maxCode) {
      lengths.add(previous + 1);
    }
    previous = length;
    final next = firstFree + lengths.length;
    if (codeWidth < 12 && next + earlyChange > (1 << codeWidth)) {
      codeWidth++;
    }
  }
  return total;
}

/// Classe lexicale d'un octet pour [glyphCitesResource] : 1 blanc, 2
/// délimiteur, 0 autre (`CosLexer.isWhitespace`, `isDelimiter` de
/// `pdf_cos`, plus NUL parmi les blancs).
final Uint8List _lexClass = () {
  final t = Uint8List(256);
  for (final b in const [0x20, 0x0A, 0x0D, 0x09, 0x0C, 0x00]) {
    t[b] = 1;
  }
  for (final b in '()<>[]{}/%'.codeUnits) {
    t[b] = 2;
  }
  return t;
}();

/// Espaces de couleur que `cs` et `CS` nomment sans ressource.
const _deviceColorSpaceNames = {
  'DeviceGray',
  'DeviceRGB',
  'DeviceCMYK',
  'G',
  'RGB',
  'CMYK',
};

/// [_deviceColorSpaceNames] en octets, pour [glyphCitesResource].
final List<Uint8List> _deviceColorSpaces = [
  for (final n in _deviceColorSpaceNames) Uint8List.fromList(n.codeUnits),
];

/// Le nom `content[start, end)` est un espace de couleur prédéfini.
bool _isDeviceColorSpace(Uint8List content, int start, int end) {
  final length = end - start;
  for (final name in _deviceColorSpaces) {
    if (name.length != length) continue;
    var same = true;
    for (var k = 0; k < length && same; k++) {
      same = content[start + k] == name[k];
    }
    if (same) return true;
  }
  return false;
}

/// Octets qui peuvent ouvrir une citation pour [glyphCitesResource] : `/`
/// (début d'un nom) et la première lettre de `Tf`, `Do`, `gs`, `sh`.
final Uint8List _citeStart = () {
  final t = Uint8List(256);
  for (final b in const [0x2F, 0x54, 0x44, 0x67, 0x73]) {
    t[b] = 1;
  }
  return t;
}();

/// Tri rapide avant [glyphCitesResource] (P2-535, décision 106) : `false`
/// garantit que le lexique complet répondrait `false`.
///
/// Toute citation que reconnaît le lexique est soit l'un des opérateurs
/// `Tf`, `Do`, `gs`, `sh` (deux octets consécutifs du flux), soit un
/// opérateur dont le dernier opérande est un nom (un octet `/`). Un flux
/// qui ne contient ni l'un ni l'autre ne cite rien. Dès qu'un candidat
/// apparaît, même dans une chaîne, un commentaire ou des données d'image,
/// la réponse est `true` et le lexique tranche.
///
/// Pourquoi : sonde de #896, un glyphe Type3 sain de 16 à 30 Mo choisi par
/// `gs` coûtait +425 à +750 ms sur une base qui ne le décodait pas ; la
/// relecture lexicale en était la plus grosse part (mesuré : 30 Mo décodés
/// en 40 à 66 ms, relus par le lexique en 90 à 145 ms). Un glyphe de tracés
/// (`m`, `l`, `c`, `re`, `f`, `S`, `h`, `d0`, `d1`) n'a aucun candidat.
bool glyphMayCiteResource(Uint8List content) {
  final n = content.length;
  final start = _citeStart;
  for (var i = 0; i < n; i++) {
    final b = content[i];
    if (start[b] == 0) continue;
    if (b == 0x2F) return true;
    if (i + 1 >= n) return false;
    final y = content[i + 1];
    if ((b == 0x54 && y == 0x66) || // Tf
        (b == 0x44 && y == 0x6F) || // Do
        (b == 0x67 && y == 0x73) || // gs
        (b == 0x73 && y == 0x68)) {
      // sh
      return true;
    }
  }
  return false;
}

/// La procédure de glyphe [content] d'une police Type3 cite une autre
/// ressource (P2-498, décision 96) :
///
/// - par la seule présence de l'opérateur : police (`Tf`), XObject (`Do`),
///   état graphique (`gs`), dégradé (`sh`) ;
/// - quand le dernier opérande est un nom : motif (`scn`, `SCN`, et `sc`,
///   `SC` que la bibliothèque traite de la même façon, sonde sur #845),
///   espace de couleur (`cs`, `CS`, sauf espace prédéfini : `/Pattern cs`
///   compte), propriétés de contenu marqué (`BDC`, `DP`).
///
/// Lecture lexicale du flux, comme `pdf_cos` le découpe : chaînes `( )` et
/// `< >`, commentaires et données d'images en ligne (`ID` … `EI`) sont
/// sautés, de sorte que des octets d'image ou de texte qui ressemblent à
/// `Tf` ou `Do` ne comptent pas (polices bitmap façon TeX). Un opérateur
/// qui cite une ressource absente compte quand même : la règle n'ajoute que
/// des refus.
///
/// Une seule passe sur les octets, sans aucune chaîne allouée par jeton :
/// la lecture est linéaire et s'arrête à la première citation (sonde sur
/// #859 : un `latin1.decode` par jeton triplait le coût d'un glyphe de
/// 30 Mo).
bool glyphCitesResource(Uint8List content) => _scanCitations(content).cites;

/// Lecture de [glyphCitesResource].
///
/// `gluedEi` : une image en ligne contient un `EI` suivi d'un blanc, d'un
/// délimiteur ou de la fin du flux, mais qui ne la termine pas pour la
/// bibliothèque (pas de blanc avant, par exemple). C'est peut-être sa vraie
/// fin, et la suite du contenu que la bibliothèque prendra pour des données
/// (mesure P2-806, § 4). Avec [endAtAnyEi], l'image s'arrête là (P2-813).
///
/// Un nombre collé devant un opérateur (`0Do`, `.5scn`) en est séparé, comme
/// par `pdf_cos`, et un nombre ne fait pas oublier le nom qui le précède
/// (`/M 0scn`) (P2-813).
({bool cites, bool gluedEi}) _scanCitations(Uint8List content,
    {bool endAtAnyEi = false}) {
  const cited = (cites: true, gluedEi: false);
  var gluedEi = false;
  // Un `BI` attend son `ID` : un `ID` isolé n'ouvre pas de données.
  var inImage = false;
  final n = content.length;
  final cls = _lexClass;
  // Nom qui précède immédiatement le jeton courant : `content[nameStart,
  // nameEnd)`, ou aucun si nameStart < 0.
  var nameStart = -1;
  var nameEnd = -1;
  var i = 0;
  while (i < n) {
    final b = content[i];
    final c = cls[b];
    if (c == 1) {
      i++;
      continue;
    }
    if (b == 0x25) {
      // commentaire, jusqu'à la fin de ligne
      while (i < n && content[i] != 0x0A && content[i] != 0x0D) {
        i++;
      }
      continue;
    }
    if (b == 0x28) {
      // chaîne littérale, parenthèses imbriquées, échappements
      var depth = 0;
      while (i < n) {
        final d = content[i];
        if (d == 0x5C) {
          i += 2;
          continue;
        }
        if (d == 0x28) depth++;
        if (d == 0x29 && --depth == 0) break;
        i++;
      }
      i++;
      nameStart = -1;
      continue;
    }
    if (b == 0x3C && i + 1 < n && content[i + 1] != 0x3C) {
      // chaîne hexadécimale
      while (i < n && content[i] != 0x3E) {
        i++;
      }
      i++;
      nameStart = -1;
      continue;
    }
    if (b == 0x2F) {
      final start = ++i;
      while (i < n && cls[content[i]] == 0) {
        i++;
      }
      nameStart = start;
      nameEnd = i;
      continue;
    }
    if (c == 2) {
      // << >> [ ] { } : un nom suivi d'un délimiteur n'est plus le dernier
      // opérande d'un opérateur.
      i += (b == 0x3C || b == 0x3E) && i + 1 < n && content[i + 1] == b ? 2 : 1;
      nameStart = -1;
      continue;
    }
    var start = i;
    while (i < n && cls[content[i]] == 0) {
      i++;
    }
    while (start < i && _isNumberByte(content[start])) {
      start++;
    }
    final length = i - start;
    if (length == 0) continue; // un nombre : le nom qui précède reste
    if (length == 2) {
      final x = content[start];
      final y = content[start + 1];
      // Tf, Do, gs, sh
      if ((x == 0x54 && y == 0x66) ||
          (x == 0x44 && y == 0x6F) ||
          (x == 0x67 && y == 0x73) ||
          (x == 0x73 && y == 0x68)) {
        return cited;
      }
      if (nameStart >= 0) {
        // sc, SC, DP : tout nom ; cs, CS : nom hors espace prédéfini
        if ((x == 0x73 && y == 0x63) ||
            (x == 0x53 && y == 0x43) ||
            (x == 0x44 && y == 0x50)) {
          return cited;
        }
        if (((x == 0x63 && y == 0x73) || (x == 0x43 && y == 0x53)) &&
            !_isDeviceColorSpace(content, nameStart, nameEnd)) {
          return cited;
        }
      }
      if (x == 0x42 && y == 0x49) inImage = true; // BI
      if (inImage && x == 0x49 && y == 0x44) {
        // ID : données d'image en ligne, jusqu'à `EI` précédé d'un blanc et
        // suivi d'un blanc ou de la fin du flux.
        inImage = false;
        i++;
        while (i + 1 < n) {
          if (content[i] == 0x45 && content[i + 1] == 0x49) {
            final after = i + 2 >= n ? 1 : cls[content[i + 2]];
            if (after == 1 && cls[content[i - 1]] == 1) break;
            if (after != 0) {
              gluedEi = true;
              if (endAtAnyEi) break;
            }
          }
          i++;
        }
        i += 2;
      }
    } else if (length == 3 && nameStart >= 0) {
      final x = content[start];
      final y = content[start + 1];
      final z = content[start + 2];
      // scn, SCN, BDC
      if ((x == 0x73 && y == 0x63 && z == 0x6E) ||
          (x == 0x53 && y == 0x43 && z == 0x4E) ||
          (x == 0x42 && y == 0x44 && z == 0x43)) {
        return cited;
      }
    }
    nameStart = -1;
  }
  return (cites: false, gluedEi: gluedEi);
}

/// Ce qu'une procédure de glyphe Type3 demande à ses ressources (P2-813).
enum GlyphCitation {
  /// Rien, de façon sûre : la bibliothèque n'ouvrira aucune ressource.
  none,

  /// Aucun texte, aucune police, aucun formulaire ni motif, mais un nom
  /// parmi les opérandes : au plus un espace de couleur
  /// (`[/Indexed /C0 …] cs`, image en ligne `/CS /C0`).
  colors,

  /// Une ressource dont le texte serait perdu : page refusée (P2-498).
  cites,
}

/// Ce que cite la procédure de glyphe [content], lue avec le découpage de la
/// bibliothèque elle-même ([ContentStreamParser.cursor], celui que
/// `pdf_graphics` exécute) (P2-813).
///
/// Vient après [glyphCitesResource], dont une citation suffit. Mesure
/// P2-806 : deux écritures lui échappaient, le document était accepté et le
/// texte du glyphe manquait sans avertissement :
///
/// - `ID \xffEI BT /F1 500 Tf …` : `EI` collé aux données d'une image en
///   ligne. La bibliothèque ne voit pas cette fin : elle prend la suite pour
///   des données jusqu'à un autre `EI`, ou dessine un glyphe vide s'il n'y en
///   a pas. Le lexique relit alors le flux en arrêtant l'image là ;
/// - `/Fm 0Do` : nombre collé à l'opérateur.
///
/// Les noms sont cherchés à toute place parmi les opérandes, pas seulement à
/// la dernière : pour `/CI 0cs`, la bibliothèque lit le premier opérande et
/// ouvre le profil de couleur (un prototype qui ne regardait que le dernier
/// laissait passer un profil qui boucle, plus de 40 s).
///
/// [GlyphCitation.none] demande que le découpage aille au bout et que tout
/// opérande soit un nombre, une chaîne, un booléen ou un tableau qui n'en
/// contient pas d'autres ; une image en ligne ne doit nommer qu'un espace de
/// couleur prédéfini. Tout autre nom vaut [GlyphCitation.colors], même s'il
/// ne désigne rien (étiquette de `BMC`).
///
/// [onPass] est appelé à chaque lecture de [content] : deux au plus, trois
/// si une image contient un `EI` collé.
GlyphCitation glyphCitation(Uint8List content, {void Function()? onPass}) {
  onPass?.call();
  final scan = _scanCitations(content);
  if (scan.cites) return GlyphCitation.cites;
  if (scan.gluedEi) {
    onPass?.call();
    if (_scanCitations(content, endAtAnyEi: true).cites) {
      return GlyphCitation.cites;
    }
  }
  onPass?.call();
  final cursor = ContentStreamParser.cursor(content);
  var verdict = GlyphCitation.none;
  try {
    for (var op = cursor.nextOperator();
        op != null;
        op = cursor.nextOperator()) {
      switch (op) {
        case 'Tf' || 'Do' || 'gs' || 'sh':
          return GlyphCitation.cites;
      }
      if (cursor.pendingIsNumeric) continue;
      final operands = cursor.takeOperation().operands;
      switch (op) {
        case 'BI':
          // Seul l'espace de couleur d'une image en ligne peut être pris
          // dans les ressources (clé abrégée ou entière).
          final image = operands.first;
          if (image is! CosDictionary ||
              !_isInlineDeviceSpace(image['CS']) ||
              !_isInlineDeviceSpace(image['ColorSpace'])) {
            verdict = GlyphCitation.colors;
          }
          continue;
        case 'sc' || 'scn' || 'SC' || 'SCN':
          if (operands.any((o) => o is CosName)) return GlyphCitation.cites;
        case 'cs' || 'CS':
          if (operands.any((o) =>
              o is CosName && !_deviceColorSpaceNames.contains(o.value))) {
            return GlyphCitation.cites;
          }
        case 'BDC' || 'DP':
          // Le premier nom est l'étiquette ; le suivant, des propriétés.
          if (operands.skip(1).any((o) => o is CosName)) {
            return GlyphCitation.cites;
          }
      }
      if (!operands.every(_citesNothing)) verdict = GlyphCitation.colors;
    }
  } on Exception {
    // La bibliothèque dessine un glyphe vide et n'ouvre rien.
    return GlyphCitation.colors;
  }
  return verdict;
}

/// L'espace de couleur [space] d'une image en ligne est absent ou prédéfini.
bool _isInlineDeviceSpace(CosObject? space) =>
    space == null ||
    (space is CosName && _deviceColorSpaceNames.contains(space.value));

/// L'opérande [o] ne contient aucun nom, à aucune profondeur. Un
/// dictionnaire est toujours un doute.
bool _citesNothing(CosObject o) => switch (o) {
      CosInteger() || CosReal() || CosString() || CosBoolean() => true,
      CosArray() => o.items.every(_citesNothing),
      _ => false,
    };

/// Le flux de contenu [content] affiche du texte : l'un des opérateurs
/// `Tj`, `TJ`, `'` ou `"` y apparaît comme opérateur (P2-518).
///
/// Sonde de #898, 1er passage : la première version cherchait ces opérateurs
/// par une expression régulière sur tous les octets du flux, et lisait comme
/// des opérateurs les données d'une image en ligne et le contenu des
/// chaînes (groupe sain d'une image de 10 Ko refusé 6 fois sur 6).
///
/// Sonde de #898, 2e passage : la reprise lisait le flux avec un second
/// lexique, écrit ici, qui découpait autrement que `CosLexer`. 15
/// constructions de texte restaient acceptées sans ce texte : nombre collé
/// à l'opérateur (`(x)0Tj`, `[(x)]0TJ`, `-1Tj`, `.5Tj`, `1"`…), `ID` isolé
/// hors de `BI … ID` pris pour un début d'image, `EI` collé à la fin d'une
/// image `/DCT` non reconnu. Le flux est donc découpé par le curseur de
/// `pdf_cos` lui-même ([ContentStreamParser.cursor]), celui que
/// `pdf_graphics` exécute : un opérateur relevé ici est, par construction,
/// un opérateur exécuté par la bibliothèque, et réciproquement.
///
/// Un flux que le curseur ne sait pas découper (image en ligne sans fin,
/// dictionnaire non fermé…) compte comme affichant du texte : la
/// bibliothèque n'y lit rien de sûr, Écluse non plus (un refus de trop,
/// jamais une perte).
///
/// Coût : le lexique de `pdf_cos` lit environ 7 ns par octet (160 ms pour un
/// groupe de tracés de 23 Mo, mesure de la reprise 2). Un préfiltre écarte
/// d'abord, en une passe sur les octets bruts, le flux où ni `Tj`, ni `TJ`,
/// ni `'`, ni `"` n'apparaît nulle part : aucun de ces opérateurs ne peut y
/// être exécuté. Il ne décide jamais « texte » : dès qu'un de ces octets est
/// présent, n'importe où, c'est le curseur qui tranche.
bool contentShowsText(Uint8List content) {
  if (!_mayShowText(content)) return false;
  final cursor = ContentStreamParser.cursor(content);
  try {
    for (var op = cursor.nextOperator();
        op != null;
        op = cursor.nextOperator()) {
      if (op == 'Tj' || op == 'TJ' || op == "'" || op == '"') return true;
    }
  } on Exception {
    return true;
  }
  return false;
}

/// Les octets d'un opérateur `Tj`, `TJ`, `'` ou `"` apparaissent quelque part
/// dans [content] (préfiltre de [contentShowsText], sans aucun découpage).
bool _mayShowText(Uint8List content) {
  final n = content.length;
  for (var i = 0; i < n; i++) {
    final b = content[i];
    if (b == 0x27 || b == 0x22) return true;
    if (b == 0x54 && i + 1 < n) {
      final y = content[i + 1];
      if (y == 0x6A || y == 0x4A) return true;
    }
  }
  return false;
}

/// Ajoute à [counts] (256 compteurs) chaque octet des chaînes de [bytes],
/// littérales `( )` et hexadécimales `< >`, décodé comme le lit `pdf_cos` :
/// les codes que la bibliothèque peut afficher (P2-555).
///
/// Plus appelé par la mesure depuis P2-564 : l'exécution à blanc
/// ([PdfExecutedTokens]) suit la police de chaque chaîne, ce que ce relevé
/// « toutes polices confondues » ne savait pas faire (sonde de #932, F4 et
/// C2). Gardé avec ses tests pour l'outillage de sonde.
///
/// Relevé large, sans lexique complet : un commentaire ou les données d'une
/// image en ligne qui contiennent `(` ou `<` font compter des octets de
/// trop, jamais de moins. Une parenthèse ouverte à tort englobe les vraies
/// chaînes qui suivent (équilibrées ou échappées, elles ne la ferment pas)
/// et leurs octets sont comptés ; une chaîne hexadécimale s'arrête au
/// premier octet qui n'est ni chiffre hexadécimal ni blanc, sans l'avaler.
void stringByteCounts(Uint8List bytes, List<int> counts) {
  final n = bytes.length;
  var i = 0;
  while (i < n) {
    final b = bytes[i];
    if (b == 0x28) {
      var depth = 1;
      i++;
      while (i < n) {
        final c = bytes[i];
        if (c == 0x5C) {
          i++;
          if (i >= n) break;
          final e = bytes[i];
          i++;
          switch (e) {
            case 0x6E:
              counts[0x0A]++;
            case 0x72:
              counts[0x0D]++;
            case 0x74:
              counts[0x09]++;
            case 0x62:
              counts[0x08]++;
            case 0x66:
              counts[0x0C]++;
            case 0x0D:
              // Fin de ligne échappée : rien n'est affiché.
              if (i < n && bytes[i] == 0x0A) i++;
            case 0x0A:
              break;
            default:
              if (e >= 0x30 && e <= 0x37) {
                // Octal, un à trois chiffres.
                var v = e - 0x30;
                for (var k = 0; k < 2 && i < n; k++) {
                  final d = bytes[i];
                  if (d < 0x30 || d > 0x37) break;
                  v = v * 8 + d - 0x30;
                  i++;
                }
                counts[v & 0xFF]++;
              } else {
                counts[e]++;
              }
          }
          continue;
        }
        i++;
        if (c == 0x28) {
          depth++;
        } else if (c == 0x29 && --depth == 0) {
          break;
        }
        counts[c]++;
      }
    } else if (b == 0x3C) {
      i++;
      if (i < n && bytes[i] == 0x3C) {
        i++;
        continue;
      }
      var high = -1;
      while (i < n) {
        final c = bytes[i];
        final h = c >= 0x30 && c <= 0x39
            ? c - 0x30
            : c >= 0x41 && c <= 0x46
                ? c - 0x37
                : c >= 0x61 && c <= 0x66
                    ? c - 0x57
                    : -1;
        if (h >= 0) {
          if (high < 0) {
            high = h;
          } else {
            counts[high * 16 + h]++;
            high = -1;
          }
          i++;
        } else if (c == 0x20 ||
            c == 0x0A ||
            c == 0x0D ||
            c == 0x09 ||
            c == 0x0C ||
            c == 0x00) {
          i++;
        } else {
          if (c == 0x3E) i++;
          break;
        }
      }
      if (high >= 0) counts[high * 16]++;
    } else {
      i++;
    }
  }
}

/// Coût de la procédure de glyphe [bytes], en lexèmes pondérés par famille
/// d'opérateurs (P2-574, décision 117) : [GlyphCost.first] pour sa première
/// exécution sur une page, [GlyphCost.again] pour chaque exécution
/// suivante, l'un et l'autre arrêtés au-dessus de [limit].
///
/// Le budget de la page (`maxTokensPerPage`) admet au pire un million de
/// `q` isolés (pièges de #943) : 0,36 µs par lexème ré-exécuté, 0,57 µs à
/// la première exécution, mesurés sur `pdf_graphics` 16.2.0 (budget levé,
/// glyphe de 40 000 groupes en 1 et 21 tailles, ou 8 glyphes distincts
/// affichés une fois ; reprise de #957). Les poids visent ce prix-là :
///
/// - une **ré-exécution** (glyphe déjà analysé sur la page, état nouveau)
///   coûte 0,46 à 0,65 µs par remplissage avec son tracé (`m l f`,
///   `m l l h f`, `re f`, `m c h f`, `m l l l h f`), dont 20 à 60 ns par
///   lexème de construction. La construction d'un tracé **rempli** (`f`,
///   `F`, `f*`) ou fermé par `n` hors découpage compte un vingtième par
///   lexème, `re` comme `m l l l h` qu'il abrège (13 vingtièmes avec ses
///   nombres), le remplissage 12 vingtièmes : 0,43 à 0,56 µs par lexème
///   pondéré. Un tracé tracé (`S`, `s`), rempli et tracé (`B`, `b`…),
///   découpé (`W`) ou jamais peint garde le prix plein (`re B` : 1,0 µs
///   par groupe, que le rabais du tracé ramenait à 0,8 µs par lexème) ;
/// - la **première** exécution décode et analyse la procédure (cache
///   d'opérations de la bibliothèque, par page) : 0,17 à 0,25 µs par
///   lexème. Elle ajoute 7 vingtièmes par lexème au coût d'une
///   ré-exécution, sans dépasser le prix plein : un glyphe affiché une
///   fois compte au plus comme sur `main`. Sans ce supplément (première
///   tête de #957), 8 glyphes distincts de 150 000 `re f` affichés une
///   fois, refusés sur `main` en moins de 120 ms, étaient lus en 4 à 5 s.
///
/// Les témoins « Type3 en tracés » de la sonde de #943 (`m l l h f`, 26
/// glyphes de 1 000 à 8 000 lexèmes en 5 à 40 tailles) passent sous le
/// budget : E8000 × 40 compte environ 0,91 M.
///
/// Un lexème régulier qui commence comme un nombre et se poursuit hors de
/// `0-9 . + -` (`1e12`, `2e6`) compte pour deux : le nombre, puis un
/// opérateur inconnu au prix plein, comme les lit `pdf_cos` 16.2.0 (reprise
/// 2 de #957). Vu comme un seul nombre, il était rabattu au tarif d'une
/// coordonnée : des courbes `1e12 1e12 -1e12 1e12 1 0 c`, refusées sur
/// `main`, étaient lues en 1,1 à 12 s. En nombres valides (entiers de 13
/// chiffres, réels de 17 chiffres), la même construction coûte comme en
/// petites coordonnées.
///
/// Compté dans le même passage que [contentTokenCount], sur les octets de
/// la mesure (ni second décodage ni second lexique : sonde sur #859). Le
/// rabais ne porte que sur les opérateurs au niveau des opérations (hors
/// tableau, dictionnaire et image en ligne) et sur les nombres qui les
/// précèdent, au plus autant que l'opérateur en lit (`c` : 6, `m` : 2…) ;
/// tout autre lexème garde le prix plein. Le compte s'arrête quand le coût
/// de la première exécution dépasse [limit] : la page est alors refusée
/// dès cette exécution.
GlyphCost glyphCost(Uint8List bytes, int limit) {
  final w = _GlyphWeights();
  final n = _countTokens(bytes, limit, w);
  int units(int twentieths) {
    final u = (twentieths + _full - 1) ~/ _full;
    return u > limit ? limit + 1 : u;
  }

  final again = _full * n - w.discount;
  final first = again + _parseWeight * n;
  return (
    first: units(first < _full * n ? first : _full * n),
    again: units(again),
    popsCaller: w.popsCaller,
  );
}

/// Coût d'une procédure de glyphe ([glyphCost]) ; [popsCaller] : la
/// procédure exécute un `Q` de plus que ses `q` (P2-592 : elle dépile un
/// état de la page), relevé dans la même lecture que le coût.
typedef GlyphCost = ({int first, int again, bool popsCaller});

/// Poids de [glyphCost], en vingtièmes de lexème : prix plein, lexème de
/// construction de tracé peint, supplément de `re` (4 segments et une
/// fermeture), remplissage, analyse à la première exécution.
const int _full = 20,
    _pathWeight = 1,
    _rectExtra = 8,
    _fillWeight = 12,
    _parseWeight = 7;

/// Rabais de [glyphCost] en cours de compte : acquis, et en attente sur le
/// tracé en construction (acquis s'il est rempli, perdu s'il est tracé,
/// découpé ou jamais peint).
final class _GlyphWeights {
  int discount = 0;
  int pending = 0;
  bool clip = false;

  /// `q` ouverts au niveau des opérations, et `Q` sans `q` vu (P2-592).
  int depth = 0;
  bool popsCaller = false;

  /// Opérateur [bytes] (`start`, `len`) précédé de [numbers] nombres.
  void onOperator(Uint8List bytes, int start, int len, int numbers) {
    if (len == 1 && bytes[start] == 0x71) depth++;
    if (len == 1 && bytes[start] == 0x51) {
      if (depth == 0) popsCaller = true;
      if (depth > 0) depth--;
    }
    final arity = _pathArity(bytes, start, len);
    if (arity > 0 || (arity == 0 && bytes[start] == 0x68)) {
      // m, l, c, v, y, re, h : construction.
      pending +=
          (_full - _pathWeight) * (1 + (numbers < arity ? numbers : arity));
      if (arity == 4 && len == 2) pending -= _rectExtra;
      return;
    }
    final b = bytes[start];
    if (_isFillOp(bytes, start, len)) {
      discount += pending + _full - _fillWeight;
    } else if (len == 1 && b == 0x6E) {
      // n : tracé fermé sans peinture ; rabattu hors découpage.
      if (!clip) discount += pending + _full - _pathWeight;
    } else if (b == 0x57 && (len == 1 || bytes[start + 1] == 0x2A)) {
      // W, W* : découpage.
      clip = true;
      return;
    } else if (!_isPaintOp(bytes, start, len)) {
      // Autre opérateur : le tracé en cours reste en attente.
      return;
    }
    pending = 0;
    clip = false;
  }
}

/// Octet d'un nombre pour le lexique de `pdf_cos` 16.2.0 : chiffre, point
/// ou signe.
bool _isNumberByte(int b) =>
    (b >= 0x30 && b <= 0x39) || b == 0x2E || b == 0x2B || b == 0x2D;

/// `S`, `s`, `B`, `B*`, `b`, `b*` : peinture qui trace.
bool _isPaintOp(Uint8List bytes, int start, int len) {
  final b = bytes[start];
  if (len == 1) return b == 0x53 || b == 0x73 || b == 0x42 || b == 0x62;
  return len == 2 && (b == 0x42 || b == 0x62) && bytes[start + 1] == 0x2A;
}

/// Nombres rabattus au plus pour un opérateur de construction de tracé
/// (opérandes qu'il lit) ; les autres gardent le prix plein.
int _pathArity(Uint8List bytes, int start, int len) {
  final b = bytes[start];
  if (len == 1) {
    return switch (b) {
      0x6D || 0x6C => 2, // m, l
      0x63 => 6, // c
      0x76 || 0x79 => 4, // v, y
      0x68 || 0x6E => 0, // h, n
      _ => -1,
    };
  }
  if (len == 2 && b == 0x72 && bytes[start + 1] == 0x65) return 4; // re
  return -1;
}

/// `f`, `F` ou `f*`.
bool _isFillOp(Uint8List bytes, int start, int len) =>
    (len == 1 && (bytes[start] == 0x66 || bytes[start] == 0x46)) ||
    (len == 2 && bytes[start] == 0x66 && bytes[start + 1] == 0x2A);

/// Nombre de lexèmes d'un flux de contenu [bytes] (P2-503) : opérateurs,
/// nombres, noms, chaînes littérales et hexadécimales, délimiteurs de
/// tableau (`[`, `]`), de dictionnaire (`<<`, `>>`) et accolades, comptés
/// chacun pour un ; blancs et commentaires non comptés. Arrêt dès que le
/// compte atteint [limit] : la relecture d'un contenu trop chargé s'arrête
/// au budget.
///
/// Pourquoi les délimiteurs comptent (reprise de #910) : la bibliothèque
/// construit un objet par `[` ou `<<` et exécute `{` et `}` comme des
/// opérateurs. Non comptés, 30 Mo de `[]` coûtaient 4 s et près d'1 Go par
/// page sans refus. Un `>` ou un `)` isolé compte aussi : la bibliothèque
/// s'y arrête, le compter ne retire rien.
///
/// Les données d'une image en ligne sont sautées comme le fait la
/// bibliothèque (`pdf_cos`, `ContentStreamParser`) : seulement après un
/// opérateur `BI` hors de tout tableau et dictionnaire, au premier `ID` de
/// même niveau, jusqu'à la fin que retient la bibliothèque (voir plus bas).
/// Sinon un octet `(` de
/// l'image ferait lire la suite comme une chaîne, et compter trop peu. Un
/// `ID` ailleurs (seul, dans un tableau, après un `BI` que la bibliothèque
/// ignore dans un tableau) est un opérateur ordinaire : il compte pour un et
/// la suite est comptée. Avant la reprise, tout lexème `ID` arrêtait le
/// compte jusqu'à un `EI` absent (le témoin `gros_q_30Mo` précédé de
/// `ID⏎` épuisait la mémoire sans refus).
///
/// Fin des données (reprise 2 de #910), règle de `pdf_cos` 16.2.0
/// (`_inlineImageEnd`, code lu) : un seul blanc, ou `␍⏎`, après `ID` ; pour
/// une image DCT (`/Filter`, à défaut `/F`, valant `/DCT` ou `/DCTDecode`,
/// seul ou dans un tableau), le premier `EI` après la fin du JPEG (`FF D9`),
/// blancs sautés, même collé à `FF D9` ; sinon, ou sans cette fin, le premier
/// `EI` précédé d'un blanc (ou en tête des données) et suivi d'un blanc ou
/// de la fin du flux. Avant, le lexique exigeait toujours un blanc avant `EI`
/// et acceptait un délimiteur après : une image DCT dont l'`EI` est collé à
/// `FF D9` (43 octets) lui faisait sauter le reste du flux, que la
/// bibliothèque exécute (le témoin `gros_q_30Mo` ainsi précédé épuisait la
/// mémoire sans refus). Un test tiré au hasard compare ce compte au nombre
/// d'opérations que lit le curseur de la bibliothèque : il doit le majorer.
int contentTokenCount(Uint8List bytes, int limit) =>
    _countTokens(bytes, limit, null);

/// Poids des chaînes (littérales ou hexadécimales) lues par le dernier
/// compte de lexèmes ([contentTokenCount], [glyphCost]), jusqu'à son arrêt
/// (P2-602, reprise 1 de #999) : [_stringBase] par chaîne, plus un par
/// octet de la chaîne. Il s'ajoute aux lexèmes, dans le seul budget du
/// document.
///
/// Pourquoi : un affichage de texte coûte bien plus qu'un autre lexème, et
/// d'autant plus que la chaîne est longue. Mesures de la reprise (une
/// machine, `pdf_graphics` 16.2.0, une page) : `(a) Tj` coûte environ
/// 1,7 µs par chaîne, linéaire de 30 000 à 480 000 chaînes ; une chaîne de
/// 8 caractères, 3 µs ; une ligne de 60 caractères, environ 17 µs ; un
/// lexème de tracé ou un nombre, 0,1 à 0,25 µs. Lu après l'appel, dans le
/// même isolat (la lecture d'un PDF est synchrone).
int _lastStringWeight = 0;

/// Poids fixe d'une chaîne dans [_lastStringWeight] (P2-602) : avec son
/// lexème et un octet, une chaîne d'un caractère vaut 6 unités d'environ
/// 0,25 µs, et `(a) Tj` 7, soit les 1,7 µs mesurées.
const int _stringBase = 4;

/// Opérateurs `sh` lus par le dernier compte de lexèmes, au niveau des
/// opérations (P2-610), comme [_lastStringWeight].
int _lastShadings = 0;

/// Opérateurs `Tf` lus par le dernier compte de lexèmes, au niveau des
/// opérations (P2-611), comme [_lastStringWeight].
int _lastFontSets = 0;

/// Peintures faites sous un motif par le dernier compte de lexèmes
/// (P2-616), comme [_lastStringWeight] : remplissages (`f`, `F`, `f*`, `B`,
/// `B*`, `b`, `b*`) et affichages de texte (`Tj`, `TJ`, `'`, `"`) pendant
/// qu'un motif est la couleur de remplissage (`/P0 scn` ou `/P0 sc`, rendu
/// par `g`, `rg`, `k`, `cs`, gardé par `q` et `Q`), et `SC`/`SCN` qui
/// nomment un motif.
///
/// Pourquoi : `pdf_graphics` 16.2.0 refait l'ombre d'un motif d'ombre à
/// chaque remplissage (`_fillWithPatternContent` : `toGradient`, ou
/// `toMesh`), à chaque affichage de texte (`_gradientOfPattern`) et à
/// chaque `SCN` (`_patternAverageColor`), comme un `sh`. Sonde de #1009 :
/// un motif d'ombre peint par `0 0 10 10 re f` 100 000 fois sur une page,
/// sans aucun `sh`, se lisait en 3,3 s ; 20 000 fois sur 20 pages, en 13 s.
/// Un motif de pavage est compté aussi (le lexique ne sait pas lequel est
/// nommé) : c'est la page qui ne lui donne aucun poids d'ombre
/// ([_Open._shadingWeight]).
int _lastPatternPaints = 0;

/// Opérateurs `sh` et peintures sous un motif du dernier compte de lexèmes,
/// **par nom** (P2-617, décision 134), pour que chacun pèse sa propre
/// ombre. null : aucun.
///
/// Pourquoi : P2-616 pesait chaque `sh` et chaque peinture au poids de
/// l'ombre la plus lourde de la page. Sonde de #1014 : une page qui peint
/// une fois un maillage de Coons, puis 200 dégradés simples, lue en 6 ms,
/// était refusée (6 pages mixtes sur 6).
///
/// Le nom relevé est celui que lit la bibliothèque : le premier opérande
/// d'un `sh` (`_applyShading` lit `o[0]`), le dernier d'un `sc`, `scn`,
/// `SC` ou `SCN` (`o.last`). La clé null, « nom inconnu », vaut l'ombre la
/// plus lourde de la page, comme avant : `sh` dont le nom n'est pas le
/// premier opérande relevé, ou nom que ce relevé ne décode pas comme
/// `pdf_cos` (échappement `#`, octet hors ASCII). Un de trop, jamais un de
/// moins.
Map<String?, int>? _lastShadingNames;
Map<String?, int>? _lastPatternPaintNames;

/// Nom lu entre [start] (le `/`) et [end], ou null si ce relevé ne le
/// décode pas à coup sûr comme `pdf_cos` (P2-617) : un `#` (échappement)
/// ou un octet hors ASCII imprimable.
String? _plainName(Uint8List bytes, int start, int end) {
  for (var p = start + 1; p < end; p++) {
    final b = bytes[p];
    if (b == 0x23 || b < 0x21 || b > 0x7E) return null;
  }
  return String.fromCharCodes(bytes, start + 1, end);
}

/// Ajoute un à [key] dans [map] (créée au besoin).
Map<String?, int> _bump(Map<String?, int>? map, String? key) {
  final m = map ?? <String?, int>{};
  m[key] = (m[key] ?? 0) + 1;
  return m;
}

/// Rôle d'un opérateur de deux ou trois octets pour [_lastPatternPaints]
/// (P2-616) : 1 remplissage, 2 affichage de texte, 3 `sc`/`scn`, 4
/// `SC`/`SCN`, 5 couleur unie ou nouvel espace (`g`, `rg`, `k`, `cs`), 6
/// `q`, 7 `Q`, 0 autre.
int _patternOp(Uint8List bytes, int start, int len) {
  final b = bytes[start];
  if (len == 1) {
    return switch (b) {
      0x66 || 0x46 || 0x42 || 0x62 => 1, // f F B b
      0x27 || 0x22 => 2, // ' "
      0x67 || 0x6B => 5, // g k
      0x71 => 6, // q
      0x51 => 7, // Q
      _ => 0,
    };
  }
  final c = bytes[start + 1];
  if (len == 2) {
    // f* B* b*
    if (c == 0x2A && (b == 0x66 || b == 0x42 || b == 0x62)) return 1;
    if (b == 0x54 && (c == 0x6A || c == 0x4A)) return 2; // Tj TJ
    if (b == 0x73 && c == 0x63) return 3; // sc
    if (b == 0x53 && c == 0x43) return 4; // SC
    if ((b == 0x72 && c == 0x67) || (b == 0x63 && c == 0x73)) return 5; // rg cs
    return 0;
  }
  final d = bytes[start + 2];
  if (b == 0x73 && c == 0x63 && d == 0x6E) return 3; // scn
  if (b == 0x53 && c == 0x43 && d == 0x4E) return 4; // SCN
  return 0;
}

/// [contentTokenCount] ; avec [weights], y tient le rabais de [glyphCost]
/// en vingtièmes, et arrête le compte quand le coût pondéré d'une première
/// exécution atteint [limit].
int _countTokens(Uint8List bytes, int limit, _GlyphWeights? weights) {
  final n = bytes.length;
  // Nombres lus depuis le dernier opérateur, au niveau des opérations.
  var numbers = 0;
  // Table de classes des octets (1 blanc, 2 délimiteur, 0 régulier) : une
  // lecture par octet plutôt qu'une suite de comparaisons.
  final cls = _lexClass;
  var count = 0;
  var i = 0;
  // Profondeur de tableau et de dictionnaire : `BI` et `ID` n'ouvrent une
  // image en ligne qu'au niveau des opérateurs.
  var arrays = 0;
  var dicts = 0;
  // Après un `BI` au niveau des opérateurs, jusqu'à son `ID`.
  var image = false;
  // Dictionnaire de l'image en cours, lu comme `pdf_cos` le range : clé
  // attendue ou valeur attendue, et filtres vus (reprise 2 de #910).
  final img = _InlineImageDict();
  // Dernière recherche de fin de JPEG (`FF D9`), pour qu'une suite d'images
  // DCT ne relise pas le flux à chaque fois : position de départ, position
  // trouvée (ou -1 : aucune après le départ).
  var jpegFrom = n + 1;
  var jpegAt = -1;
  // Poids des chaînes littérales et hexadécimales ([_lastStringWeight],
  // P2-602).
  var strings = 0;
  // Opérateurs `sh` ([_lastShadings], P2-610).
  var shadings = 0;
  // Opérateurs `Tf` ([_lastFontSets], P2-611).
  var fontSets = 0;
  // Peintures sous un motif ([_lastPatternPaints], P2-616) : motif choisi
  // pour le remplissage, états gardés par `q`, dernier opérande un nom.
  var patternPaints = 0;
  var patternFill = false;
  final patternSaved = <(bool, String?)>[];
  var lastName = false;
  // Par nom (P2-617, [_lastShadingNames]) : nom du motif de remplissage
  // (null : inconnu), position du dernier nom lu, et ce nom était-il le
  // premier opérande depuis le dernier opérateur ([opBoundary]).
  Map<String?, int>? shadingNames;
  Map<String?, int>? paintNames;
  String? patternName;
  var nameStart = 0;
  var nameEnd = 0;
  var nameFirst = false;
  var opBoundary = true;
  while (i < n &&
      (weights == null
          ? count < limit
          : (_full + _parseWeight) * count - weights.discount < _full * limit ||
              count < limit)) {
    final b = bytes[i];
    if (cls[b] == 1) {
      i++;
    } else if (b == 0x25) {
      // Commentaire, jusqu'à la fin de ligne.
      while (i < n && bytes[i] != 0x0A && bytes[i] != 0x0D) {
        i++;
      }
    } else if (b == 0x28) {
      // Chaîne littérale : parenthèses équilibrées, `\` échappe un octet.
      final open = i;
      var depth = 1;
      i++;
      while (i < n && depth > 0) {
        final c = bytes[i];
        if (c == 0x5C) {
          i += 2;
          continue;
        }
        if (c == 0x28) depth++;
        if (c == 0x29) depth--;
        i++;
      }
      count++;
      strings += _stringBase + (i - open - 2 > 0 ? i - open - 2 : 0);
      if (image && arrays == 0 && dicts == 0) img.value(dct: false);
    } else if (b == 0x3C) {
      if (i + 1 < n && bytes[i + 1] == 0x3C) {
        i += 2; // début de dictionnaire
        if (image && arrays == 0 && dicts == 0) img.open(array: false);
        dicts++;
      } else {
        // Chaîne hexadécimale.
        final open = i;
        i++;
        while (i < n && bytes[i] != 0x3E) {
          i++;
        }
        i++;
        strings += _stringBase + (i - open - 1) ~/ 2;
        if (image && arrays == 0 && dicts == 0) img.value(dct: false);
      }
      count++;
    } else if (b == 0x3E) {
      if (i + 1 < n && bytes[i + 1] == 0x3E) {
        i += 2; // fin de dictionnaire
        if (dicts > 0) dicts--;
        if (image && arrays == 0 && dicts == 0) img.close();
      } else {
        i++;
      }
      count++;
    } else if (b == 0x5B) {
      i++;
      if (image && arrays == 0 && dicts == 0) img.open(array: true);
      arrays++;
      count++;
    } else if (b == 0x5D) {
      i++;
      if (arrays > 0) arrays--;
      if (image && arrays == 0 && dicts == 0) img.close();
      count++;
    } else if (b == 0x7B || b == 0x7D || b == 0x29) {
      // Accolades : opérateurs pour la bibliothèque ; `)` isolé : arrêt.
      i++;
      count++;
      if (arrays == 0 && dicts == 0) image = false;
    } else {
      // Nom (`/…`) ou lexème régulier : nombre, opérateur, booléen.
      final start = i;
      i++;
      while (i < n && cls[bytes[i]] == 0) {
        i++;
      }
      count++;
      final len = i - start;
      if (weights != null && !image && arrays == 0 && dicts == 0) {
        if (b == 0x2B || b == 0x2D || b == 0x2E || (b >= 0x30 && b <= 0x39)) {
          numbers++;
          // Le lexique de `pdf_cos` 16.2.0 arrête un nombre au premier octet
          // hors de `0-9 . + -` : `1e12` y est le nombre `1` suivi de
          // l'opérateur inconnu `e12`, exécuté au prix plein (reprise 2 de
          // #957 : des « courbes » `1e12 1e12 -1e12 1e12 1 0 c`, comptées
          // 0,35 lexème, coûtaient 1,1 à 1,4 µs). La suite compte donc comme
          // un lexème de plus, opérateur, jamais rabattu sauf s'il nomme
          // lui-même un opérateur de tracé (`10re`).
          var p = start + 1;
          while (p < i && _isNumberByte(bytes[p])) {
            p++;
          }
          if (p < i) {
            count++;
            if (!_isLiteralKeyword(bytes, p, i - p)) {
              weights.onOperator(bytes, p, i - p, numbers);
            }
            numbers = 0;
          }
        } else if (b != 0x2F && !_isLiteralKeyword(bytes, start, len)) {
          // Opérateur : rabais de [glyphCost].
          weights.onOperator(bytes, start, len, numbers);
          numbers = 0;
        }
      }
      // Peintures sous un motif (P2-616), au niveau des opérations.
      if (!image && arrays == 0 && dicts == 0) {
        if (b == 0x2F) {
          lastName = true;
          nameStart = start;
          nameEnd = i;
          nameFirst = opBoundary;
          opBoundary = false;
        } else {
          // Opérande (nombre, `true`, `false`, `null`) ou opérateur.
          final operator = !(b == 0x2B ||
                  b == 0x2D ||
                  b == 0x2E ||
                  (b >= 0x30 && b <= 0x39)) &&
              !_isLiteralKeyword(bytes, start, len);
          if (len <= 3) {
            switch (_patternOp(bytes, start, len)) {
              case 1 || 2:
                if (patternFill) {
                  patternPaints++;
                  paintNames = _bump(paintNames, patternName);
                }
              case 3:
                patternFill = lastName;
                patternName =
                    lastName ? _plainName(bytes, nameStart, nameEnd) : null;
              case 4:
                if (lastName) {
                  patternPaints++;
                  paintNames =
                      _bump(paintNames, _plainName(bytes, nameStart, nameEnd));
                }
              case 5:
                patternFill = false;
                patternName = null;
              case 6:
                patternSaved.add((patternFill, patternName));
              case 7:
                if (patternSaved.isNotEmpty) {
                  (patternFill, patternName) = patternSaved.removeLast();
                }
            }
          }
          // `sh` : nom relevé s'il est le premier opérande (P2-617).
          if (len == 2 && b == 0x73 && bytes[start + 1] == 0x68) {
            shadingNames = _bump(
                shadingNames,
                lastName && nameFirst
                    ? _plainName(bytes, nameStart, nameEnd)
                    : null);
          }
          lastName = false;
          opBoundary = operator;
        }
      }
      // Chemin rapide : hors dictionnaire d'image, seul un lexème de deux
      // octets (`BI`, `ID`) peut changer l'état.
      if (!image && len != 2) continue;
      // `sh` au niveau des opérations (P2-610) : compté même s'il referme
      // le dictionnaire d'une image en ligne (un de trop, jamais de moins).
      if (len == 2 &&
          b == 0x73 &&
          bytes[start + 1] == 0x68 &&
          arrays == 0 &&
          dicts == 0) {
        shadings++;
      }
      // `Tf` au niveau des opérations (P2-611) : compté même s'il referme
      // le dictionnaire d'une image en ligne (un de trop, jamais de moins).
      if (len == 2 &&
          b == 0x54 &&
          bytes[start + 1] == 0x66 &&
          arrays == 0 &&
          dicts == 0) {
        fontSets++;
      }
      if (b == 0x2F) {
        // Nom : clé ou valeur du dictionnaire de l'image, ou élément d'un
        // tableau de filtres.
        if (image) {
          if (arrays == 0 && dicts == 0) {
            img.name(bytes, start + 1, i);
          } else if (arrays == 1 && dicts == 0) {
            img.arrayItem(bytes, start + 1, i);
          }
        }
      } else if (arrays != 0 || dicts != 0) {
        // Lexème dans un tableau ou un dictionnaire : ni `BI` ni `ID` d'une
        // image en ligne.
      } else if (b == 0x2B ||
          b == 0x2D ||
          b == 0x2E ||
          (b >= 0x30 && b <= 0x39)) {
        // Nombre.
        if (image) img.value(dct: false);
      } else if (len == 2 && b == 0x42 && bytes[start + 1] == 0x49) {
        image = true; // `BI`
        img.reset();
      } else if (len == 2 && b == 0x49 && bytes[start + 1] == 0x44 && image) {
        // `ID` d'une image en ligne : données sautées jusqu'à la fin que
        // retient `pdf_cos` (`_inlineImageEnd`).
        image = false;
        // Un seul blanc (ou ␍⏎) sépare `ID` des données.
        var data = i;
        if (data < n && _blank(bytes[data])) {
          data += bytes[data] == 0x0D && data + 1 < n && bytes[data + 1] == 0x0A
              ? 2
              : 1;
        }
        var end = -1;
        if (img.dct) {
          // Image DCT : premier `EI` après la fin du JPEG, blancs sautés,
          // même collé à `FF D9`.
          if (data < jpegFrom || (jpegAt >= 0 && jpegAt < data)) {
            jpegFrom = data;
            jpegAt = -1;
            for (var p = data; p + 1 < n; p++) {
              if (bytes[p] == 0xFF && bytes[p + 1] == 0xD9) {
                jpegAt = p;
                break;
              }
            }
          }
          if (jpegAt >= 0) {
            final after = jpegAt + 2;
            var p = after;
            while (p < n && _blank(bytes[p])) {
              p++;
            }
            if (_eiAt(bytes, after, p)) end = p;
          }
        }
        if (end < 0) {
          // Sinon : premier `EI` précédé d'un blanc (ou en tête des données)
          // et suivi d'un blanc ou de la fin du flux.
          for (var p = data; p + 1 < n; p++) {
            if (_eiAt(bytes, data, p)) {
              end = p;
              break;
            }
          }
        }
        // Sans fin, la bibliothèque s'arrête sur une erreur : plus rien
        // n'est exécuté.
        i = end < 0 ? n : end + 2;
        count++;
      } else if (image && !_isLiteralKeyword(bytes, start, len)) {
        // Tout autre opérateur au niveau des opérateurs referme le
        // dictionnaire d'une image en ligne (la bibliothèque s'y arrête) :
        // compter la suite plutôt que la sauter.
        image = false;
      } else if (image) {
        img.value(dct: false); // `true`, `false`, `null`
      }
    }
  }
  _lastStringWeight = strings;
  _lastShadings = shadings;
  _lastFontSets = fontSets;
  _lastPatternPaints = patternPaints;
  // Un `sh` compté hors du relevé par nom (il referme le dictionnaire d'une
  // image en ligne) : nom inconnu.
  var named = 0;
  for (final v in shadingNames?.values ?? const <int>[]) {
    named += v;
  }
  if (named < shadings) {
    shadingNames ??= <String?, int>{};
    shadingNames[null] = (shadingNames[null] ?? 0) + shadings - named;
  }
  _lastShadingNames = shadingNames;
  _lastPatternPaintNames = paintNames;
  return count;
}

bool _blank(int b) =>
    b == 0x20 || b == 0x0A || b == 0x0D || b == 0x09 || b == 0x0C || b == 0;

/// `EI` à la position [p] : précédé d'un blanc ou en tête des données
/// ([dataStart]), suivi d'un blanc ou de la fin du flux. Règle de `pdf_cos`
/// 16.2.0 (`ContentStreamParser._eiAt`) : un délimiteur après `EI` ne
/// termine pas l'image.
bool _eiAt(Uint8List bytes, int dataStart, int p) {
  final n = bytes.length;
  if (p + 2 > n || bytes[p] != 0x45 || bytes[p + 1] != 0x49) return false;
  return (p == dataStart || _blank(bytes[p - 1])) &&
      (p + 2 >= n || _blank(bytes[p + 2]));
}

/// Dictionnaire d'une image en ligne, lu au fil des lexèmes, pour savoir si
/// `pdf_cos` y verra un filtre DCT (`_hasDctFilter`) : `/Filter`, à défaut
/// `/F`, valant `/DCTDecode` ou `/DCT`, ou un tableau qui en contient un.
/// Une clé répétée remplace la précédente, comme dans la bibliothèque. Les
/// noms sont décodés (`#xx`) comme le fait son lexique.
class _InlineImageDict {
  // Valeur attendue : 0 aucune (clé attendue), 1 de `/Filter`, 2 de `/F`,
  // 3 d'une autre clé.
  int _pending = 0;
  // Valeur composée en cours (tableau ou dictionnaire) : clé et nature.
  int _composite = 0;
  bool _compositeIsArray = false;
  bool _filterSeen = false;
  bool _filterDct = false;
  bool _fSeen = false;
  bool _fDct = false;

  void reset() {
    _pending = 0;
    _composite = 0;
    _filterSeen = _filterDct = _fSeen = _fDct = false;
  }

  /// Filtre DCT retenu par la bibliothèque.
  bool get dct => _filterSeen ? _filterDct : _fSeen && _fDct;

  void _set(int key, bool dct) {
    if (key == 1) {
      _filterSeen = true;
      _filterDct = dct;
    } else if (key == 2) {
      _fSeen = true;
      _fDct = dct;
    }
  }

  /// Valeur simple (nombre, chaîne, booléen) au premier niveau.
  void value({required bool dct}) {
    _set(_pending, dct);
    _pending = 0;
  }

  /// Nom au premier niveau du dictionnaire : clé, ou valeur de la clé.
  void name(Uint8List bytes, int start, int end) {
    if (_pending == 0) {
      _pending = _nameIs(bytes, start, end, 'Filter')
          ? 1
          : _nameIs(bytes, start, end, 'F')
              ? 2
              : 3;
    } else {
      value(dct: _isDctName(bytes, start, end));
    }
  }

  /// Début d'une valeur tableau ou dictionnaire au premier niveau.
  void open({required bool array}) {
    _composite = _pending;
    _compositeIsArray = array;
    _set(_pending, false);
    _pending = 0;
  }

  /// Nom au premier niveau d'un tableau valeur : un filtre DCT y suffit.
  void arrayItem(Uint8List bytes, int start, int end) {
    if (_compositeIsArray && _isDctName(bytes, start, end)) {
      _set(_composite, true);
    }
  }

  /// Fin de la valeur composée.
  void close() {
    _composite = 0;
  }

  static bool _isDctName(Uint8List bytes, int start, int end) =>
      _nameIs(bytes, start, end, 'DCT') ||
      _nameIs(bytes, start, end, 'DCTDecode');

  /// Le nom aux octets [start] à [end] (sans `/`) vaut [want] une fois les
  /// `#xx` décodés, comme `CosLexer._nameWithEscapes`.
  static bool _nameIs(Uint8List bytes, int start, int end, String want) {
    var k = 0;
    var p = start;
    while (p < end) {
      var c = bytes[p++];
      if (c == 0x23 && p + 1 < bytes.length) {
        final h1 = _hex(bytes[p]);
        final h2 = _hex(bytes[p + 1]);
        if (h1 >= 0 && h2 >= 0) {
          c = (h1 << 4) | h2;
          p += 2;
        }
      }
      if (k >= want.length || want.codeUnitAt(k) != c) return false;
      k++;
    }
    return k == want.length;
  }

  static int _hex(int c) {
    if (c >= 0x30 && c <= 0x39) return c - 0x30;
    if (c >= 0x41 && c <= 0x46) return c - 0x37;
    if (c >= 0x61 && c <= 0x66) return c - 0x57;
    return -1;
  }
}

/// `true`, `false` ou `null` aux octets [start] à [start] + [len] : des
/// valeurs, pas des opérateurs.
bool _isLiteralKeyword(Uint8List bytes, int start, int len) {
  for (final w in _literalKeywords) {
    if (w.length != len) continue;
    var k = 0;
    while (k < len && bytes[start + k] == w.codeUnitAt(k)) {
      k++;
    }
    if (k == len) return true;
  }
  return false;
}

const List<String> _literalKeywords = ['true', 'false', 'null'];

final RegExp _nameEscape = RegExp(r'#([0-9A-Fa-f]{2})');

/// Parmi [keys], les noms qui apparaissent comme jeton `/Nom` dans l'un des
/// flux [content], décodés comme le fait `pdf_cos` (`#xx`, octets en
/// Latin-1). Relevé large : un nom cité ailleurs qu'avant `Do` (police,
/// chaîne de texte) est pris aussi.
///
/// Un flux cité plusieurs fois (même liste d'octets) n'est relu qu'une fois :
/// il ne cite pas d'autres noms la seconde fois (P2-546).
///
/// Un nom va du `/` au premier blanc ou délimiteur du lexique de `pdf_cos`
/// ([_lexClass]). Cherché octet par octet, sans expression régulière
/// (P2-766) : ce relevé est refait pour chaque famille de ressources.
Set<String> namesUsedIn(List<Uint8List> content, Iterable<String> keys) {
  final wanted = keys.toSet();
  final found = <String>{};
  final read = Set<Uint8List>.identity();
  for (final part in content) {
    if (!read.add(part)) continue;
    for (var i = 0; i < part.length; i++) {
      if (part[i] != 0x2F) continue;
      final start = i + 1;
      while (i + 1 < part.length && _lexClass[part[i + 1]] == 0) {
        i++;
      }
      var name = String.fromCharCodes(part, start, i + 1);
      if (name.contains('#')) {
        name = name.replaceAllMapped(_nameEscape,
            (e) => String.fromCharCode(int.parse(e.group(1)!, radix: 16)));
      }
      if (wanted.contains(name)) found.add(name);
    }
  }
  return found;
}

/// Opérateur `Do` précédé de son nom : blancs et commentaires entre les deux,
/// comme les saute le lexique de `pdf_cos`.
final RegExp _doDraw =
    RegExp(r'/([^\x00\t\n\x0C\r ()<>\[\]{}/%]*)(?:[\x00\t\n\x0C\r ]|%[^\r\n]*)*'
        r'Do(?![^\x00\t\n\x0C\r ()<>\[\]{}/%])');

/// Les flux [content] joints comme le fait `PdfPage.contentBytes` de
/// `pdf_document` 16.2.0 : un saut de ligne entre deux flux, aucun avant le
/// premier flux non vide (P2-546). Un nom et son opérateur répartis sur deux
/// flux forment ainsi le même couple que pour la bibliothèque.
String _joined(List<Uint8List> content) {
  if (content.length == 1) return latin1.decode(content.first);
  final out = StringBuffer();
  for (final part in content) {
    if (out.isNotEmpty) out.write('\n');
    out.write(latin1.decode(part));
  }
  return out.toString();
}

/// Nombre de `/Nom Do` par nom dans les flux [content], noms décodés comme
/// dans [namesUsedIn] (P2-502). Relevé large : un `Do` écrit dans une chaîne
/// de texte compte aussi, ce qui ne peut qu'ajouter des refus.
///
/// Les flux sont lus joints ([_joined]), répétitions comprises (P2-546) :
/// sonde de #907, `/X` en fin d'un flux et `Do` au début du suivant
/// n'étaient pas comptés, et le `/X` valait une exécution.
Map<String, int> doCounts(List<Uint8List> content) {
  final counts = <String, int>{};
  if (content.isEmpty) return counts;
  for (final m in _doDraw.allMatches(_joined(content))) {
    var name = m.group(1)!;
    if (name.contains('#')) {
      name = name.replaceAllMapped(_nameEscape,
          (e) => String.fromCharCode(int.parse(e.group(1)!, radix: 16)));
    }
    counts[name] = (counts[name] ?? 0) + 1;
  }
  return counts;
}

/// Les flux [content] joints en octets, comme [_joined].
Uint8List _joinedBytes(List<Uint8List> content) {
  if (content.length == 1) return content.first;
  final out = BytesBuilder(copy: false);
  for (final part in content) {
    if (out.isNotEmpty) out.addByte(0x0A);
    out.add(part);
  }
  return out.takeBytes();
}

/// Opérations d'un contenu relevées par [_contentOps] (reprise P2-546).
final class _ContentOps {
  _ContentOps(this.draws, this.fills);

  /// Nombre de `Do` exécutés, par nom de ressource.
  final Map<String, int> draws;

  /// Nombre de remplissages faits avec un motif, par nom de motif.
  final Map<String, int> fills;
}

/// `Do` exécutés et remplissages faits avec chaque motif dans les flux
/// [content], joints ([_joinedBytes]) et découpés par le curseur de
/// `pdf_cos` ([ContentStreamParser.cursor]), celui qu'exécute `pdf_graphics`
/// (même choix que [contentShowsText]) : un nom écrit dans une chaîne ou un
/// commentaire n'est pas une opération.
///
/// Le motif de remplissage suit `pdf_graphics` 16.2.0 (relu dans son code) :
/// choisi par `sc` ou `scn` dont le dernier opérande est un nom, effacé par
/// `sc` ou `scn` sans nom, `g`, `rg`, `k` et `cs`, sauvé par `q` et rétabli
/// par `Q` (un `Q` sans `q` est ignoré). Il sert aux remplissages de tracé
/// (`f`, `F`, `f*`, `B`, `B*`, `b`, `b*`). Un tracé (`S`) ne s'en sert pas.
///
/// Texte (`Tj`, `TJ`, `'`, `"`), reprise 2 (sonde de #921, H01 à H11) :
/// `_showText` ne remplit avec le motif, en exécutant la cellule, que si le
/// mode de rendu remplit (`Tr` 0, 2, 4 ou 6) et que la police a des contours
/// ou est Type3 ; une police substituée (non incorporée) prend une couleur
/// unie tirée de la cellule, sans l'exécuter (mesuré : 50 `Tj` en Helvetica,
/// 0 ms ; 10 `Tj` d'une police TrueType incorporée, plus d'une seconde, avec
/// une cellule de 4 681 formulaires). [glyphsFill] dit, pour le nom donné à
/// `Tf`, si la police peut remplir ainsi ; null : toute police compte. Avant
/// tout `Tf`, la police compte (prudence). La police et le mode sont sauvés
/// par `q` et rétablis par `Q`, comme le motif.
///
/// P2-572 (sonde de #921, E11, E12) : `_showText` ne construit aucun glyphe
/// quand la taille de police est nulle (`emScale == 0` ; `_setFont` lit 0
/// pour une taille absente ou non numérique), et une chaîne vide n'a aucun
/// contour (`_glyphOutlinePath` nul) : la cellule n'est pas exécutée, ces
/// affichages ne comptent pas. Avant tout `Tf` du flux, la taille est
/// inconnue (un formulaire hérite de celle de l'appelant) : elle compte.
/// Un `TJ` compte s'il porte au moins une chaîne non vide ; un opérateur
/// sans chaîne compte (prudence : un refus de trop, jamais une exécution
/// oubliée).
///
/// Échelle horizontale (P2-579) : `_showText` ne construit aucun glyphe, donc
/// ne remplit rien avec le motif, quand `emScale = taille × Tz / 100` vaut 0.
/// Un affichage fait après `0 Tz` ne compte pas, sauf en police Type3 : ses
/// procédures de glyphe sont exécutées quelle que soit l'échelle
/// (`drawType3` ne teste que la taille) et remplissent avec le motif hérité.
/// L'échelle est lue comme `_setHorizontalScaling` (`_num(o, 0) / 100`, 0
/// pour un opérande absent ou non numérique), n'est pas remise à 100 par
/// `BT`, et est sauvée par `q` et rétablie par `Q`. Avant tout `Tz` du flux,
/// elle compte (un formulaire hérite de l'échelle de l'appelant : prudence).
///
/// Pile désaccordée (reprise 1 de P2-579, sonde de #965, R01 à R04) : la
/// bibliothèque n'a qu'une pile d'états pour toute la page, et
/// `_restoreState` ne teste que `_stateStack.isEmpty`. Un `Q` en trop dans un
/// contenu imbriqué (formulaire, procédure de glyphe Type3, cellule de motif,
/// masque souple) dépile les états **de ce flux** sans que le `finally` qui
/// suit les rétablisse, et `_doXObject` reprend pour état courant le dernier
/// état restant. Après un opérateur qui peut exécuter un tel contenu
/// ([_runsNestedContent]), les états déjà sauvés ne sont donc plus sûrs : un
/// `Q` qui en rétablit un rend l'échelle inconnue (elle compte), comme un
/// `Q` sans `q` dans ce flux (il peut dépiler un état de l'appelant) et
/// l'état courant après un `Do`. Les états sauvés après ce point restent
/// sûrs : la bibliothèque les empile comme ce flux. Refus de trop possible
/// (`0 Tz` rétabli après un `Do` de formulaire équilibré), jamais une
/// exécution oubliée.
///
/// Null si le curseur ne sait pas découper le contenu : l'appelant revient
/// au relevé large ([doCounts], [paintCount]).
_ContentOps? _contentOps(List<Uint8List> content,
    {_GlyphFill Function(String font)? glyphsFill}) {
  final draws = <String, int>{};
  final fills = <String, int>{};
  if (content.isEmpty) return _ContentOps(draws, fills);
  final cursor = ContentStreamParser.cursor(_joinedBytes(content));
  String? fill;
  // La police courante peut-elle remplir avec le motif ; mode de rendu ;
  // échelle horizontale (P2-579), 1 tant qu'aucun `Tz` n'est lu.
  var glyphs = _GlyphFill.type3;
  var mode = 0;
  var scale = 1.0;
  // Taille de police non nulle ; null : inconnue (aucun `Tf` lu), compte.
  bool? sized;
  final saved = <(String?, _GlyphFill, int, double, bool?)>[];
  // Les états de `saved` d'indice inférieur ne sont plus sûrs (reprise 1 de
  // P2-579) : un contenu imbriqué a pu les dépiler côté bibliothèque.
  var unsafeBelow = 0;
  try {
    for (var op = cursor.nextOperator();
        op != null;
        op = cursor.nextOperator()) {
      switch (op) {
        case 'q':
          saved.add((fill, glyphs, mode, scale, sized));
        case 'Q':
          if (saved.isNotEmpty) {
            (fill, glyphs, mode, scale, sized) = saved.removeLast();
            if (saved.length < unsafeBelow) {
              // État peut-être déjà dépilé : la bibliothèque en rétablit un
              // plus ancien, d'échelle inconnue.
              scale = 1;
              unsafeBelow = saved.length;
            }
          } else {
            // Rien à dépiler ici : la bibliothèque dépile peut-être un état
            // de l'appelant (reprise 1 de P2-579).
            scale = 1;
          }
        case 'g' || 'rg' || 'k' || 'cs':
          fill = null;
        case 'sc' || 'scn':
          final o = cursor.takeOperation().operands;
          final last = o.isEmpty ? null : o.last;
          fill = last is CosName ? last.value : null;
        case 'Tf':
          // Comme `_setFont` : un nom introuvable donne Helvetica, sans
          // contours ; [glyphsFill] en décide.
          final o = cursor.takeOperation().operands;
          final first = o.isEmpty ? null : o.first;
          glyphs = glyphsFill == null
              ? _GlyphFill.type3
              : first is CosName
                  ? glyphsFill(first.value)
                  : _GlyphFill.none;
          // `_num(o, 1)` : 0 pour un opérande absent ou non numérique.
          final size = o.length < 2 ? null : o[1];
          sized = size is CosInteger
              ? size.value != 0
              : size is CosReal && size.value != 0;
        case 'Tr':
          // `_num(o, 0).toInt()` : 0 pour un opérande absent ou non numérique.
          final o = cursor.takeOperation().operands;
          final first = o.isEmpty ? null : o.first;
          mode = first is CosInteger
              ? first.value
              : first is CosReal
                  ? first.value.toInt()
                  : 0;
        case 'Tz':
          final o = cursor.takeOperation().operands;
          final first = o.isEmpty ? null : o.first;
          scale = (first is CosInteger
                  ? first.value.toDouble()
                  : first is CosReal
                      ? first.value
                      : 0.0) /
              100;
        case 'f' || 'F' || 'f*' || 'B' || 'B*' || 'b' || 'b*':
          final f = fill;
          if (f != null) fills[f] = (fills[f] ?? 0) + 1;
        case 'Tj' || 'TJ' || "'" || '"':
          final f = fill;
          if (f != null &&
              (glyphs == _GlyphFill.type3 ||
                  (glyphs == _GlyphFill.outlines && scale != 0)) &&
              sized != false &&
              (mode == 0 || mode == 2 || mode == 4 || mode == 6) &&
              _showsGlyphs(op, cursor.takeOperation().operands)) {
            fills[f] = (fills[f] ?? 0) + 1;
          }
        case 'Do':
          final o = cursor.takeOperation().operands;
          final first = o.isEmpty ? null : o.first;
          if (first is CosName) {
            draws[first.value] = (draws[first.value] ?? 0) + 1;
          }
          // `_doXObject` reprend pour état courant le dernier état de la pile,
          // qu'un `Q` en trop du formulaire a pu changer.
          scale = 1;
      }
      if (_runsNestedContent(op)) unsafeBelow = saved.length;
    }
  } on Exception {
    return null;
  }
  return _ContentOps(draws, fills);
}

/// Pour [_contentOps] (reprise 1 de P2-579) : l'opérateur [op] peut-il
/// exécuter un contenu imbriqué, donc un `Q` en trop qui dépile les états du
/// flux ? Formulaire (`Do`), masque souple (`gs`), cellule de motif (tout
/// remplissage ou trait, tout affichage de texte, `sh` par prudence),
/// procédure de glyphe Type3 (affichage de texte). Large par prudence : un
/// opérateur de trop ne fait que rendre l'échelle inconnue.
bool _runsNestedContent(String op) => switch (op) {
      'Do' ||
      'gs' ||
      'sh' ||
      'f' ||
      'F' ||
      'f*' ||
      'B' ||
      'B*' ||
      'b' ||
      'b*' ||
      'S' ||
      's' ||
      'Tj' ||
      'TJ' ||
      "'" ||
      '"' =>
        true,
      _ => false,
    };

/// Pour [_contentOps] : l'affichage [op] d'opérandes [operands] peut-il
/// donner un glyphe ? Faux seulement si chaque chaîne qu'il affiche est vide
/// (`Tj` et `'` : opérande 0, `"` : opérande 2, `TJ` : chaînes du tableau,
/// dont les nombres ne font que déplacer),
/// comme `_showText` de `pdf_graphics` 16.2.0, qui n'a alors aucun contour à
/// remplir. Opérande d'un autre type : vrai (prudence).
bool _showsGlyphs(String op, List<CosObject> operands) {
  final index = op == '"' ? 2 : 0;
  final shown = index < operands.length ? operands[index] : null;
  if (shown is CosString) return shown.bytes.isNotEmpty;
  if (op == 'TJ' && shown is CosArray) {
    return shown.items.any((i) => i is CosString && i.bytes.isNotEmpty);
  }
  return true;
}

/// Pour [_contentOps] : la police nommée dans les `/Font` de [resources]
/// peut-elle remplir un texte avec un motif de pavage dans `pdf_graphics`
/// 16.2.0 ? Oui si elle est Type3 ou si son descripteur (celui de la police
/// descendante pour une Type0) porte un programme (`/FontFile`,
/// `/FontFile2`, `/FontFile3`) : la bibliothèque n'a des contours que là
/// (`PdfFontInfo.hasOutlines`). Un programme qu'elle ne saurait pas lire
/// compte aussi (prudence : un refus de trop, jamais une exécution oubliée).
/// Un nom introuvable donne Helvetica (`_setFont`), sans contours.
///
/// Réponse en trois valeurs ([_GlyphFill]) : une Type3 remplit même à
/// échelle horizontale nulle (P2-579).
_GlyphFill Function(String) _glyphsFillIn(
    CosDocument cos, CosDictionary resources) {
  final fonts = cos.resolve(resources['Font']);
  final memo = <String, _GlyphFill>{};
  return (name) => memo[name] ??= () {
        if (fonts is! CosDictionary) return _GlyphFill.none;
        final font = cos.resolve(fonts[name]);
        if (font is! CosDictionary) return _GlyphFill.none;
        if (!_fontHasOutlines(cos, font)) return _GlyphFill.none;
        final subtype = cos.resolve(font['Subtype']);
        return subtype is CosName && subtype.value == 'Type3'
            ? _GlyphFill.type3
            : _GlyphFill.outlines;
      }();
}

/// Ce qu'une police fait d'un texte rempli avec un motif de pavage, pour
/// [_contentOps] (P2-579).
enum _GlyphFill {
  /// Police substituée : couleur unie tirée de la cellule, sans l'exécuter.
  none,

  /// Contours incorporés : cellule exécutée si `taille × Tz` n'est pas nul.
  outlines,

  /// Type3 (ou police inconnue, par prudence) : procédures exécutées quelle
  /// que soit l'échelle horizontale.
  type3,
}

/// Police [font] Type3 ou à programme incorporé (voir [_glyphsFillIn]).
bool _fontHasOutlines(CosDocument cos, CosDictionary font) {
  final subtype = cos.resolve(font['Subtype']);
  if (subtype is CosName && subtype.value == 'Type3') return true;
  var described = font;
  if (subtype is CosName && subtype.value == 'Type0') {
    final descendants = cos.resolve(font['DescendantFonts']);
    if (descendants is! CosArray || descendants.length == 0) return false;
    final first = cos.resolve(descendants.items.first);
    if (first is! CosDictionary) return false;
    described = first;
  }
  final descriptor = cos.resolve(described['FontDescriptor']);
  if (descriptor is! CosDictionary) return false;
  return const ['FontFile', 'FontFile2', 'FontFile3']
      .any((key) => descriptor[key] != null);
}

/// Opérateur qui peut remplir avec un motif de pavage dans `pdf_graphics`
/// 16.2.0 : remplissage de tracé (`f`, `F`, `f*`, `B`, `B*`, `b`, `b*`) ou
/// affichage de texte (`Tj`, `TJ`, `'`, `"`), isolé par des blancs ou des
/// délimiteurs (un nom `/f` n'en est pas un).
final RegExp _paintOp = RegExp(r'(?<![^\x00\t\n\x0C\r ()<>\[\]{}%])'
    r'''(?:f\*?|F|B\*?|b\*?|Tj|TJ|'|")'''
    r'(?![^\x00\t\n\x0C\r ()<>\[\]{}/%])');

/// Nombre d'opérations de peinture qui peuvent exécuter un motif de pavage
/// dans les flux [content], joints ([_joined]) (P2-546). Relevé large : une
/// peinture sans motif, ou un opérateur écrit dans une chaîne, compte aussi,
/// ce qui ne peut qu'ajouter des refus.
int paintCount(List<Uint8List> content) =>
    content.isEmpty ? 0 : _paintOp.allMatches(_joined(content)).length;

/// Rôle d'un objet dans la marche des couleurs (P2-501).
enum _ColorRole { space, shading, function }

/// Ce que la marche des couleurs trouve sous un objet : les flux que la
/// bibliothèque peut décoder ([streams]) et les noms d'espaces qu'elle
/// cherchera dans les ressources ([names]).
final class _ColorFound {
  const _ColorFound(this.streams, this.names, {this.fresh = false});

  static const _ColorFound none = _ColorFound(<CosStream>[], <String>[]);

  final List<CosStream> streams;
  final List<String> names;

  /// Listes construites ici (et non reprises d'un objet au-dessous) : elles
  /// comptent dans la borne de mémoire de la marche.
  final bool fresh;

  /// Réunion de [own], [name] et [parts], sans doublon. Si un seul élément
  /// de [parts] apporte quelque chose et que [own] et [name] sont vides, ses
  /// listes sont reprises telles quelles.
  static _ColorFound merge(
      List<CosStream> own, String? name, List<_ColorFound> parts) {
    _ColorFound? only;
    var single = own.isEmpty && name == null;
    for (final p in parts) {
      if (p.streams.isEmpty && p.names.isEmpty) continue;
      if (only == null) {
        only = p;
      } else if (!identical(only.streams, p.streams) ||
          !identical(only.names, p.names)) {
        single = false;
      }
    }
    if (single) {
      return only == null ? none : _ColorFound(only.streams, only.names);
    }
    final streams = Set<CosStream>.identity()..addAll(own);
    final names = <String>{if (name != null) name};
    for (final p in parts) {
      streams.addAll(p.streams);
      names.addAll(p.names);
    }
    return _ColorFound(List.unmodifiable(streams), List.unmodifiable(names),
        fresh: true);
  }
}

/// Inflation zlib bornée à [maxBytes] octets produits, levant
/// [PdfDecodedTooLarge] au dépassement, pendant l'écriture.
///
/// Même décodeur et mêmes règles d'erreur que [inflateZlibBounded]
/// (`zip_guard.dart`), mais sans recopie octet par octet : celui-ci recopie
/// chaque morceau produit par le zlib natif par un itérable (`take(n)`), ce
/// qui coûtait de l'ordre de 15 ms par Mio. Sonde sur #891 : un profil de
/// sortie sain de 20 Mio passait de 40 à 600 ms (critère de la décision 100
/// dépassé). Les morceaux sont gardés tels que le décodeur les donne et
/// joints une fois, comme le fait `inflateZlib` de `pdf_cos`. Défini ici
/// plutôt que dans `zip_guard.dart`, hors des fichiers prévus de P2-529.
Uint8List _inflateZlibBounded(Uint8List data, int maxBytes) {
  final output = _BoundedChunks(maxBytes);
  ZLibDecoder().decodeStream(InputMemoryStream(data), output);
  return output.takeBytes();
}

/// [OutputStream] qui garde les morceaux écrits sans les recopier quand ils
/// lui appartiennent, et refuse d'en accumuler plus de [maxBytes] octets.
/// Morceaux reçus par les tampons de décodage borné ([decodeBounded]),
/// cumulés sur l'isolat (P2-603). Compteur d'opérations pour les tests de
/// coût : la sonde de #891 avait relevé une inflation qui recopiait chaque
/// morceau octet par octet (+320 à +560 ms pour 20 Mio), visible ici sans
/// horloge. Aucun effet sur la lecture ; remis à zéro par le test qui le
/// lit.
int pdfBoundedChunkWrites = 0;

final class _BoundedChunks extends OutputStream {
  _BoundedChunks(this.maxBytes) : super(byteOrder: ByteOrder.littleEndian);

  final int maxBytes;
  final List<Uint8List> _chunks = [];
  int _length = 0;

  @override
  int get length => _length;

  void _add(Uint8List chunk) {
    pdfBoundedChunkWrites++;
    _length += chunk.length;
    if (_length > maxBytes) throw const PdfDecodedTooLarge();
    _chunks.add(chunk);
  }

  @override
  void writeByte(int value) => _add(Uint8List(1)..[0] = value);

  @override
  void writeBytes(List<int> bytes, {int? length}) {
    final n = length ?? bytes.length;
    if (n <= 0) return;
    // Gardé tel quel seulement s'il est une liste d'octets entière à lui :
    // une écriture partielle, une vue ou une autre liste est copiée, pour
    // que le résultat ne partage jamais une mémoire qu'on ne lui a pas
    // donnée.
    final own = bytes is Uint8List &&
        n == bytes.length &&
        bytes.lengthInBytes == bytes.buffer.lengthInBytes;
    if (!own && _length + n > maxBytes) throw const PdfDecodedTooLarge();
    _add(own
        ? bytes
        : (bytes is Uint8List
            ? Uint8List.fromList(Uint8List.sublistView(bytes, 0, n))
            : Uint8List.fromList(bytes.sublist(0, n))));
  }

  @override
  void writeStream(InputStream stream) => writeBytes(stream.toUint8List());

  @override
  void flush() {}

  @override
  void clear() {
    _chunks.clear();
    _length = 0;
  }

  @override
  Uint8List subset(int start, [int? end]) => takeBytes().sublist(start, end);

  /// Les octets écrits, dans un tampon de leur taille exacte.
  Uint8List takeBytes() {
    if (_chunks.length == 1) return _chunks.first;
    final out = Uint8List(_length);
    var at = 0;
    for (final chunk in _chunks) {
      out.setRange(at, at + chunk.length, chunk);
      at += chunk.length;
    }
    _chunks
      ..clear()
      ..add(out);
    return out;
  }
}

/// Écart, en hauteurs de fragment, au-delà duquel une espace peut séparer deux
/// colonnes. Une espace ordinaire en vaut environ 0,3.
const double _ecartDeColonne = 1.0;

/// Blanc, en points, sous lequel deux fragments se touchent.
const double _blancVisible = 0.5;

/// Différence, en points, sous laquelle les blancs d'une ligne sont égaux.
const double _ecartDeJustification = 0.2;

/// Blanc, en hauteurs de fragment, qu'aucune justification courante n'atteint.
const double _ecartSurementColonne = 3.0;

/// Liste à tabulations (P2-1511) : blanc, en hauteurs de fragment, qu'au moins
/// une rangée de la colonne doit atteindre. Il dépasse deux espaces ordinaires.
const double _ecartDeTabulation = 0.7;

/// Différence, en points, au-delà de laquelle les blancs d'une colonne sont
/// inégaux : après un préfixe répété (« - », « Mme »), ils sont égaux.
const double _inegaliteDeTabulation = 1.0;

/// Lignes qu'il faut, en-tête comprise, pour prouver une colonne par le seul
/// alignement.
const int _rangeesAlignees = 3;

/// Valeurs au plus sur une rangée prouvée par le seul alignement. Une ligne
/// justifiée, écrite mot à mot, en a bien davantage : des mots s'y alignent
/// par hasard, derrière des blancs étirés.
const int _valeursAlignees = 4;

/// Colonnes comptées au plus par ligne pour les cellules vides : borne le
/// coût d'une ligne faite de milliers de fragments.
const int _colonnesMax = 64;

/// Nombre de lignes, de part et d'autre, où chercher le même bord : une
/// cellule sur plusieurs lignes sépare deux rangées.
const int _voisinage = 3;

/// Écart de ligne, en hauteurs, entre deux lignes d'une même cellule.
const double _interligneDeCellule = 1.6;

final _debutEnMinuscule = RegExp(r'\p{Ll}', unicode: true);

final _lettreFinale = RegExp(r'\p{L}$', unicode: true);
final _chiffreInitial = RegExp(r'\d');
final _minusculeFinale = RegExp(r'\p{Ll}$', unicode: true);
final _majusculeInitiale = RegExp(r'\p{Lu}', unicode: true);

final _finDeMot = RegExp(r'\S+$');
final _debutDeMot = RegExp(r'\S+');
final _debutDeCourriel = RegExp(r'^[a-z0-9]+[._-][a-z0-9._-]*$');
final _suiteDeCourriel = RegExp(r'^[a-z0-9._@-]+$');
final _courrielEntier = RegExp(r'^[^@\s]+@[\w-]+(?:\.[\w-]+)*\.[a-z]{2,}$');

/// Espace entre deux fragments d'une ligne : bord droit du premier, bord
/// gauche du second.
typedef _Espace = ({
  int ligne,
  int position,
  double bord,
  double gauche,
  double hauteur,
  // Aucune espace dans le texte : un chiffre suit une lettre, ou une majuscule
  // une minuscule, d'un autre fragment que la tabulation a amené contre le nom.
  bool colle,
});

/// Espaces de [espaces] qui sont des tabulations (P2-1511) : au moins
/// [_rangeesAlignees] lignes voisines reprennent à la même abscisse, derrière
/// des blancs inégaux dont un au moins est net. Un tri, puis un seul passage :
/// le coût reste borné sur une page très longue.
///
/// Un nom plus long pousse sa valeur au taquet suivant : une ligne collée à la
/// liste, à la même marge, dont la valeur est à ce taquet ou plus loin, la
/// rejoint si un grand blanc ou une ligne proche le confirme.
List<_Espace> _tabulationsAlignees(
    List<_Espace> espaces, List<(int, double)?> premiers) {
  final triees = [...espaces]..sort((a, b) => a.bord.compareTo(b.bord));
  final preuves = <_Espace>[];
  // Pour chaque ligne, le nombre de rangées possibles qui la précèdent.
  final portent = {for (final e in espaces) e.ligne};
  final rangs = List.filled(premiers.length + 1, 0);
  for (var l = 0; l < premiers.length; l++) {
    rangs[l + 1] = rangs[l] + (portent.contains(l) ? 1 : 0);
  }
  var debut = 0;
  for (var i = 1; i <= triees.length; i++) {
    // Deux dixièmes de point au plus entre les extrêmes d'une même colonne.
    if (i < triees.length && triees[i].bord - triees[debut].bord <= 0.2) {
      continue;
    }
    final colonne = triees.sublist(debut, i)
      ..sort((a, b) => a.ligne.compareTo(b.ligne));
    debut = i;
    var tete = 0;
    for (var j = 1; j <= colonne.length; j++) {
      // Entre deux taquets qui se relaient, la liste continue tant que les
      // lignes intermédiaires sont elles aussi des rangées.
      if (j < colonne.length &&
          (colonne[j].ligne - colonne[j - 1].ligne <= _voisinage ||
              rangs[colonne[j].ligne] - rangs[colonne[j - 1].ligne] ==
                  colonne[j].ligne - colonne[j - 1].ligne)) {
        continue;
      }
      final rangees = colonne.sublist(tete, j);
      tete = j;
      var petit = double.infinity;
      var grand = 0.0;
      var net = false;
      final lignes = <int>{};
      for (final e in rangees) {
        final blanc = e.bord - e.gauche;
        petit = min(petit, blanc);
        grand = max(grand, blanc);
        net = net || blanc >= _ecartDeTabulation * e.hauteur;
        lignes.add(e.ligne);
      }
      if (lignes.length >= _rangeesAlignees &&
          net &&
          grand - petit > _inegaliteDeTabulation) {
        preuves.addAll(rangees);
      }
    }
  }
  if (preuves.isEmpty) return preuves;

  final parLigne = <int, List<_Espace>>{};
  for (final e in espaces) {
    (parLigne[e.ligne] ??= []).add(e);
  }
  // Par ligne de la liste : la marge gauche et le nombre de valeurs.
  final liste = <int, (double, int)>{};
  for (final e in preuves) {
    final premier = premiers[e.ligne];
    if (premier != null) {
      liste[e.ligne] = (premier.$2, parLigne[e.ligne]!.length);
    }
  }
  // Descente puis montée : chaque ligne tient sa marge de la ligne de la liste
  // qu'elle touche.
  final depart = liste.keys.toList()..sort();
  for (final (sens, lignes) in [(1, depart), (-1, depart.reversed)]) {
    for (final origine in lignes) {
      final (marge, valeurs) = liste[origine]!;
      for (var l = origine + sens;
          l >= 0 && l < premiers.length && !liste.containsKey(l);
          l += sens) {
        final premier = premiers[l];
        final suite = parLigne[l];
        // Une ligne de prose écrite mot à mot en a davantage.
        if (premier == null ||
            suite == null ||
            (premier.$2 - marge).abs() > 1 ||
            suite.length > valeurs) {
          break;
        }
        liste[l] = (marge, valeurs);
      }
    }
  }
  // Collée au nom, la valeur n'est séparée qu'à un taquet que la liste montre
  // ailleurs derrière une espace.
  final taquets = {
    for (final l in liste.keys)
      for (final e in parLigne[l]!.take(_colonnesMax))
        if (!e.colle) (e.bord * 10).round(),
  };
  bool auTaquet(_Espace e) {
    final x = (e.bord * 10).round();
    return taquets.contains(x) ||
        taquets.contains(x - 1) ||
        taquets.contains(x + 1);
  }

  return [
    for (final l in liste.keys)
      for (final e in parLigne[l]!)
        if (!e.colle || auTaquet(e)) e,
  ];
}

/// Le saut de ligne juste avant [debut] coupe-t-il une adresse de courriel ?
/// Les lignes de [suites] déjà recollées font partie du mot.
bool _courrielCoupe(
    String text, int debut, Set<int> suites, List<(int, double)?> premiers) {
  final sauts = {for (final l in suites) premiers[l]!.$1 - 1};
  var mot = '';
  var fin = debut - 1;
  while (true) {
    final ligne = text.lastIndexOf('\n', fin - 1) + 1;
    final bout = _finDeMot.stringMatch(text.substring(ligne, fin)) ?? '';
    mot = bout + mot;
    if (bout.length < fin - ligne || !sauts.contains(ligne - 1)) break;
    fin = ligne - 1;
  }
  final suite = _debutDeMot.matchAsPrefix(text, debut)?.group(0) ?? '';
  // « …@exemple.or » puis « g » : l'adresse n'était entière qu'en apparence.
  if (!_suiteDeCourriel.hasMatch(suite) ||
      _courrielEntier.hasMatch(mot) && suite.length > 2) {
    return false;
  }
  return mot.contains('@') ||
      suite.contains('@') && _debutDeCourriel.hasMatch(mot);
}

/// Seuls en-têtes de la colonne des noms d'une liste à matricules (P2-1558).
const _colonneDesNoms = {'agent', 'nom', 'nom prénom', 'salarié'};

final _blancs = RegExp(r'[ \t]+');

/// Un en-tête dont le premier mot porte déjà sa tabulation : un tableau, dont
/// les colonnes ne sont pas à refaire.
final _premierMotTabule = RegExp(r'^[ ]*[^ \t]+\t');

final _jour = RegExp(
    r'^(?:lun(?:di)?|mar(?:di)?|mer(?:credi)?|jeu(?:di)?|ven(?:dredi)?|'
    r'sam(?:edi)?|dim(?:anche)?)\.?$',
    caseSensitive: false);

final _jourDate = RegExp(r'^\d{1,2}/\d{1,2}$');

/// Ce qu'une case de jour peut porter. Liste fermée : une colonne de jour n'est
/// pas masquée, un nom ou un matricule de remplaçant y resterait en clair.
final _codeDeJour = RegExp(
    r'^(?:matin|soir|nuit|jour|repos|formation|congé|absent|ca|cp|rtt|rh|'
    r'[mjsn]\d?|\d{1,2}h(?:\d{2})?-\d{1,2}h(?:\d{2})?)$',
    caseSensitive: false);

/// Un matricule, seul ou collé à la fin d'un prénom (« SarahA40707 »).
final _matricule =
    RegExp(r'^(\p{L}*\p{Ll})?(\p{Lu}{0,3}\d{4,8})$', unicode: true);

final _motDeNom = RegExp(r"^\p{L}[\p{L}\p{M}'’.-]*$", unicode: true);

/// Colonnes de l'en-tête « Agent Matricule Lundi … », ou `null`. Liste fermée :
/// des noms, le matricule, puis au moins deux jours, datés ou non.
List<String>? _enTeteAMatricules(String ligne) {
  if (ligne.length > 200) return null;
  final mots = ligne.trim().split(_blancs);
  final m = mots.indexWhere((mot) => mot.toLowerCase() == 'matricule');
  if (m < 1 || m > 2) return null;
  final noms = mots.sublist(0, m).join(' ');
  if (!_colonneDesNoms.contains(noms.toLowerCase())) return null;
  final colonnes = [noms, mots[m]];
  for (var i = m + 1; i < mots.length; i++) {
    if (!_jour.hasMatch(mots[i])) return null;
    if (i + 1 < mots.length && _jourDate.hasMatch(mots[i + 1])) {
      colonnes.add('${mots[i]} ${mots[++i]}');
    } else {
      colonnes.add(mots[i]);
    }
  }
  return colonnes.length >= 4 ? colonnes : null;
}

/// La rangée [ligne] en ses [colonnes] cellules, ou `null` si elle n'a pas
/// exactement un nom, un matricule, puis un code connu par jour.
List<String>? _rangeeAMatricule(String ligne, int colonnes) {
  if (ligne.length > 200) return null;
  final mots = ligne.trim().split(_blancs);
  for (var i = 0; i < mots.length && i <= 5; i++) {
    final lu = _matricule.firstMatch(mots[i]);
    if (lu == null) continue;
    final noms = [...mots.take(i), if (lu.group(1) != null) lu.group(1)!];
    if (noms.isEmpty ||
        !noms.every(_motDeNom.hasMatch) ||
        mots.length - i - 1 != colonnes - 2 ||
        !mots.skip(i + 1).every(_codeDeJour.hasMatch)) {
      return null;
    }
    return [noms.join(' '), lu.group(2)!, ...mots.skip(i + 1)];
  }
  return null;
}

/// P2-1558 : [texte] où les listes « Agent Matricule Lundi … » retrouvent leurs
/// colonnes. Une liste à tabulations exportée en PDF en perd : l'en-tête n'est
/// plus reconnu, et le matricule reste en clair, en tout ou partie.
///
/// Rien n'est deviné : il faut un en-tête de liste fermée, encore non tabulé
/// après sa première colonne, et au moins deux rangées qui ont exactement ses
/// colonnes jusqu'à la ligne vide ou la fin. Une seule ligne irrégulière laisse
/// tout tel quel : couper un tableau en deux démasquerait ses dernières rangées.
String _avecListeDeMatricules(String texte) {
  if (!texte.toLowerCase().contains('matricule')) return texte;
  final lignes = texte.split('\n');
  // Une tabulation depuis la dernière ligne vide ; `vues` la tient à jour sans
  // relire les lignes à chaque en-tête.
  var sousUnTableau = false;
  var vues = 0;
  for (var i = 0; i < lignes.length; i++) {
    for (; vues < i; vues++) {
      sousUnTableau = lignes[vues].trim().isNotEmpty &&
          (sousUnTableau || lignes[vues].contains('\t'));
    }
    final entete = _enTeteAMatricules(lignes[i]);
    if (entete == null || _premierMotTabule.hasMatch(lignes[i])) continue;
    // Sous un tableau, même après une ligne sans mot (« 12 », une date), la
    // liste tabulée en prendrait l'en-tête, et l'envoi serait refusé pour ses
    // colonnes en plus.
    if (sousUnTableau) continue;
    final rangees = <List<String>>[];
    var j = i + 1;
    for (; j < lignes.length && lignes[j].trim().isNotEmpty; j++) {
      final rangee = _rangeeAMatricule(lignes[j], entete.length);
      if (rangee == null) break;
      rangees.add(rangee);
    }
    final entiere = j == lignes.length || lignes[j].trim().isEmpty;
    if (entiere && rangees.length >= 2) {
      lignes[i] = entete.join('\t');
      lignes.setRange(i + 1, j, [for (final r in rangees) r.join('\t')]);
    }
    // La liste est lue une fois : le coût reste linéaire.
    i = j - 1;
  }
  return lignes.join('\n');
}

/// Texte de [page] où l'espace entre deux colonnes devient une tabulation
/// (P2-1260). L'extracteur rendait la frontière d'un tableau par une espace :
/// la détection, qui lit les colonnes à la tabulation, laissait les noms en
/// clair.
///
/// Un grand blanc ne suffit pas : un texte justifié en a de plus larges qu'un
/// tableau. Il faut aussi que le fragment qui le suit commence à la même
/// abscisse qu'un autre fragment précédé d'un grand blanc, sur une ligne
/// voisine, et que les blancs de la ligne ne soient pas tous égaux, comme les
/// laisse la justification.
///
/// Une cellule vide ne dessine rien : sa colonne, connue par les lignes
/// voisines, reçoit sa tabulation. Sans elle, la rangée a une colonne de moins
/// que l'en-tête et l'envoi est refusé.
///
/// Une tabulation d'un traitement de texte laisse parfois moins d'une hauteur
/// de blanc (P2-1511) : la colonne est alors prouvée par l'alignement seul,
/// voir [_tabulationsAlignees].
///
/// Colonnes centrées ou alignées à droite, rangée unique : rien ne confirme la
/// frontière, le blanc reste une espace et les noms peuvent rester lisibles.
/// `frontiereDouteuse` le signale (P2-1271) : un grand blanc d'une ligne non
/// justifiée qui n'est pas devenu une tabulation, ou une ligne aux blancs
/// égaux qui ressemble à une rangée.
({String texte, bool frontiereDouteuse}) avecColonnes(PdfPageText page) {
  final text = page.text;
  // Par ligne du texte : position et bord gauche de chaque grand blanc.
  final lignes = <List<(int, double, double)>>[[]];
  // Plus petit et plus grand blanc de chaque ligne, et leur nombre.
  final blancs = <(double, double, int)>[(double.infinity, 0, 0)];
  // Fin de chaque ligne dans le texte, et bord droit de son dernier fragment.
  final fins = <int>[0];
  final droites = <double>[double.infinity];
  // Position et bord gauche du premier fragment de chaque ligne.
  final premiers = <(int, double)?>[null];
  // Bas et hauteur du premier fragment de chaque ligne.
  final appuis = <(double, double)>[(0, 0)];
  // Lignes qui portent un grand blanc, et un blanc très large.
  final espacees = <int>{};
  final larges = <int>{};
  // Toute espace entre deux fragments disjoints (P2-1511).
  final espaces = <_Espace>[];
  // Lignes qui portent aussi plusieurs espaces de suite, écrites par l'auteur.
  final doublees = <int>{};
  PdfExtractedRun? avant;
  var lu = 0;
  for (final run in page.runs) {
    final debut = run.startIndex;
    if (debut < lu || debut > text.length) continue;
    for (var i = lu; i < debut; i++) {
      if (text.codeUnitAt(i) == 0x0A) {
        lignes.add([]);
        blancs.add((double.infinity, 0, 0));
        fins.add(i);
        droites.add(double.infinity);
        premiers.add(null);
        appuis.add((0, 0));
        avant = null;
      }
    }
    final hauteur = run.bounds.top - run.bounds.bottom;
    final blanc = avant == null ? 0.0 : run.bounds.left - avant.bounds.right;
    if (blanc > _blancVisible) {
      final (petit, grand, n) = blancs.last;
      blancs.last = (min(petit, blanc), max(grand, blanc), n + 1);
    }
    if (avant != null &&
        debut == avant.startIndex + avant.text.length + 1 &&
        text.codeUnitAt(debut - 1) == 0x20 &&
        blanc > _blancVisible) {
      if (debut > 1 && text.codeUnitAt(debut - 2) == 0x20) {
        doublees.add(lignes.length - 1);
      }
      espaces.add((
        ligne: lignes.length - 1,
        position: debut - 1,
        bord: run.bounds.left,
        gauche: avant.bounds.right,
        hauteur: hauteur,
        colle: false,
      ));
      if (blanc > _ecartDeColonne * hauteur) {
        lignes.last.add((debut - 1, run.bounds.left, avant.bounds.right));
        espacees.add(lignes.length - 1);
        if (blanc > _ecartSurementColonne * hauteur) {
          larges.add(lignes.length - 1);
        }
      }
    }
    if (avant != null &&
        debut > 0 &&
        debut == avant.startIndex + avant.text.length &&
        (_lettreFinale.hasMatch(avant.text) &&
                _chiffreInitial.matchAsPrefix(run.text) != null ||
            _minusculeFinale.hasMatch(avant.text) &&
                _majusculeInitiale.matchAsPrefix(run.text) != null)) {
      espaces.add((
        ligne: lignes.length - 1,
        position: debut,
        bord: run.bounds.left,
        gauche: avant.bounds.right,
        hauteur: hauteur,
        colle: true,
      ));
    }
    if (premiers.last == null) {
      premiers.last = (debut, run.bounds.left);
      appuis.last = (run.bounds.bottom, hauteur);
    }
    avant = run;
    lu = debut;
    fins.last = min(debut + run.text.length, text.length);
    droites.last = run.bounds.right;
  }
  // La justification étire tous les blancs d'une ligne d'autant : des blancs
  // égaux ne sont pas des colonnes.
  // Lignes écartées ainsi : une rangée de tableau peut y tomber (P2-1271).
  final egales = <int, List<(int, double, double)>>{};
  for (var l = 0; l < lignes.length; l++) {
    final (petit, grand, n) = blancs[l];
    if (n > 1 && grand - petit <= _ecartDeJustification) {
      if (lignes[l].isNotEmpty) egales[l] = lignes[l];
      lignes[l] = const [];
    }
  }
  // Les blancs étroits d'une colonne prouvée par l'alignement rejoignent les
  // grands (P2-1511). Une ligne aux blancs égaux reste de la justification.
  final completees = <int>{};
  // Acquis sans la voisine au même bord que la règle des grands blancs exige.
  final alignes = <int>{};
  // Positions sans espace à remplacer : la tabulation s'ajoute.
  final collees = <int>{};
  final parLigne = List.filled(lignes.length, 0);
  for (final e in espaces) {
    parLigne[e.ligne]++;
  }
  final candidats = [
    for (final e in espaces)
      if (parLigne[e.ligne] <= _valeursAlignees && !doublees.contains(e.ligne))
        e,
  ];
  for (final e in _tabulationsAlignees(candidats, premiers)) {
    final (petit, grand, n) = blancs[e.ligne];
    if (n > 1 && grand - petit <= _ecartDeJustification) continue;
    alignes.add(e.position);
    if (e.bord - e.gauche > _ecartDeColonne * e.hauteur) continue;
    lignes[e.ligne].add((e.position, e.bord, e.gauche));
    completees.add(e.ligne);
    if (e.colle) collees.add(e.position);
  }
  for (final l in completees) {
    lignes[l].sort((a, b) => a.$1.compareTo(b.$1));
  }
  // Bords d'une ligne au dixième de point : les cellules d'une colonne alignée
  // à gauche commencent à la même abscisse, les mots d'un texte justifié
  // rarement. La recherche ne dépend pas du nombre de blancs d'une ligne.
  final bords = [
    for (final ligne in lignes)
      {for (final (_, bord, _) in ligne) (bord * 10).round()},
  ];
  bool memeBord(Set<int> autres, int x) =>
      autres.contains(x) || autres.contains(x - 1) || autres.contains(x + 1);

  final retenus =
      List.generate(lignes.length, (_) => <(int, double, double)>[]);
  for (var l = 0; l < lignes.length; l++) {
    for (final blanc in lignes[l]) {
      if (alignes.contains(blanc.$1)) {
        retenus[l].add(blanc);
        continue;
      }
      final x = (blanc.$2 * 10).round();
      for (var v = max(0, l - _voisinage);
          v <= min(lignes.length - 1, l + _voisinage);
          v++) {
        if (v != l && memeBord(bords[v], x)) {
          retenus[l].add(blanc);
          break;
        }
      }
    }
  }
  // Voisines du même tableau que la ligne [l] : elles ont toutes ses colonnes.
  // Deux tableaux proches, de mises en page différentes, ne se comptent pas
  // leurs colonnes.
  final colonnesDe = [
    for (final ligne in retenus)
      {
        for (final (_, bord, _) in ligne.take(_colonnesMax)) (bord * 10).round()
      },
  ];
  // Frontière douteuse : un grand blanc resté une espace, ou une ligne aux
  // blancs égaux, très larges ou alignés sur les colonnes d'une voisine.
  bool alignee(int l) => egales[l]!.any((blanc) {
        final x = (blanc.$2 * 10).round();
        for (var v = max(0, l - _voisinage);
            v <= min(lignes.length - 1, l + _voisinage);
            v++) {
          if (memeBord(colonnesDe[v], x)) return true;
        }
        return false;
      });
  // Une ligne justifiée lâche a les deux bords d'une ligne de prose voisine,
  // sans grand blanc : une rangée de tableau n'en a pas.
  bool justifiee(int l) {
    for (var v = max(0, l - _voisinage);
        v <= min(lignes.length - 1, l + _voisinage);
        v++) {
      // Une ligne sans fragment n'a pas de bords.
      if (espacees.contains(v)) continue;
      final autre = premiers[v];
      if (autre != null &&
          (autre.$2 - premiers[l]!.$2).abs() < 1 &&
          (droites[v] - droites[l]).abs() < 1) {
        return true;
      }
    }
    return false;
  }

  final douteuse = espacees.any((l) =>
      !justifiee(l) &&
      (retenus[l].length < lignes[l].length ||
          egales.containsKey(l) && (larges.contains(l) || alignee(l))));

  Iterable<int> memeTableau(int l) sync* {
    for (var v = max(0, l - _voisinage);
        v <= min(lignes.length - 1, l + _voisinage);
        v++) {
      if (colonnesDe[l].every((x) => memeBord(colonnesDe[v], x))) yield v;
    }
  }

  // Colonnes de ces voisines comprises strictement entre deux abscisses :
  // celles qu'une ligne a sautées.
  int sautees(int l, double apres, double jusqua) {
    final colonnes = <int>{};
    for (final v in memeTableau(l)) {
      for (final (_, bord, _) in retenus[v].take(_colonnesMax)) {
        if (bord > apres && bord < jusqua - 1) colonnes.add(bord.round());
      }
    }
    return colonnes.length;
  }

  // P2-1308 : la suite d'une cellule passée à la ligne sortait comme une
  // rangée d'une seule colonne, et le tableau était refusé à l'envoi. Elle
  // rejoint sa cellule quand la position le prouve : seule sur sa ligne,
  // juste dessous, au bord de la dernière colonne. En minuscules seulement :
  // un patronyme en tête de rangée ne l'est pas.
  final suites = <int>{};
  // Rangée dont la ligne précédente fait partie, ou -1.
  var rangee = -1;
  for (var l = 0; l < lignes.length; l++) {
    if (retenus[l].isNotEmpty) {
      rangee = l;
      continue;
    }
    final premier = premiers[l];
    if (rangee < 0 || premier == null) {
      rangee = -1;
      continue;
    }
    final (debut, bord) = premier;
    final (bas, hauteur) = appuis[l];
    final interligne = appuis[l - 1].$1 - bas;
    final x = (bord * 10).round();
    if (lignes[l].isEmpty &&
        !egales.containsKey(l) &&
        interligne > 0 &&
        interligne <= _interligneDeCellule * hauteur &&
        text.codeUnitAt(debut - 1) == 0x0A &&
        // Une espace écrite avant le saut : le mot est entier. Sans elle, il
        // est peut-être coupé ; seule une adresse de courriel est recollée,
        // telle quelle (« zavril⏎lec@… »), sinon la suite reste à part.
        debut >= 2 &&
        (text.codeUnitAt(debut - 2) == 0x20 &&
                _debutEnMinuscule.matchAsPrefix(text, debut) != null ||
            _courrielCoupe(text, debut, suites, premiers)) &&
        memeBord({(retenus[rangee].last.$2 * 10).round()}, x) &&
        sautees(rangee, droites[rangee], double.infinity) == 0) {
      suites.add(l);
    } else {
      rangee = -1;
    }
  }

  final sortie = StringBuffer();
  var copie = 0;
  for (var l = 0; l < lignes.length; l++) {
    if (suites.contains(l)) {
      final debut = premiers[l]!.$1;
      sortie.write(text.substring(copie, debut - 1));
      copie = debut;
      continue;
    }
    if (retenus[l].isEmpty) continue;
    // Première cellule vide : la ligne commence sur une colonne des voisines.
    if (premiers[l] case (final debut, final bord)?) {
      final x = (bord * 10).round();
      if (memeTableau(l).any((v) => memeBord(colonnesDe[v], x))) {
        sortie
          ..write(text.substring(copie, debut))
          ..write('\t' * (1 + sautees(l, double.negativeInfinity, bord)));
        copie = debut;
      }
    }
    for (final (position, bord, gauche) in retenus[l]) {
      sortie
        ..write(text.substring(copie, position))
        ..write('\t' * (1 + sautees(l, gauche, bord)));
      copie = collees.contains(position) ? position : position + 1;
    }
    sortie
      ..write(text.substring(copie, fins[l]))
      ..write('\t' * sautees(l, droites[l], double.infinity));
    copie = fins[l];
  }
  if (copie == 0) return (texte: text, frontiereDouteuse: douteuse);
  sortie.write(text.substring(copie));
  return (texte: sortie.toString(), frontiereDouteuse: douteuse);
}
