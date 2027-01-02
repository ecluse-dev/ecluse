import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'docx_xml.dart' show tropDeBalises;
import 'ingest_result.dart';
import 'magic_bytes.dart';
import 'motif_refus.dart';
import 'odt_xml.dart';
import 'refus_archive.dart';
import 'xml_guards.dart';
import 'zip_guard.dart';

/// Type MIME attendu dans l'entrée `mimetype` d'un `.odt` valide (norme
/// OpenDocument, ODF 1.x, format « text »).
const String _odtMimeType = 'application/vnd.oasis.opendocument.text';

/// Plafond de lecture de l'entrée `mimetype` elle-même : cette entrée est
/// conventionnellement stockée non compressée et minuscule (~40 octets) ;
/// une limite dédiée, bien plus basse que [maxSafeZipEntryBytes], suffit et
/// évite de faire confiance à une taille annoncée avant de l'avoir vérifiée.
const int _maxMimetypeEntryBytes = 256;

/// Extrait le texte d'un fichier `.odt` (dézippage + vérification du type
/// MIME OpenDocument + lecture de `content.xml`).
///
/// [maxEntryBytes] est un paramètre de test (valeur par défaut = la vraie
/// limite de production) : `ingestOdt` n'est pas exporté publiquement,
/// seul [ingestFile] l'est, donc l'exposer ici n'élargit pas l'API du
/// package.
IngestResult ingestOdt(List<int> bytes,
    {int maxEntryBytes = maxSafeZipEntryBytes}) {
  if (!bytesStartWith(bytes, zipLocalFileSignature)) {
    return const IngestRefused(
      'Le fichier .odt est illisible : signature ZIP absente en tête de '
      'fichier (extension et contenu incohérents), fichier refusé.',
    );
  }

  // `Archive` ne garde que la dernière de deux entrées du même nom : le
  // doublon n'est visible que pendant la lecture du répertoire (P2-743). La
  // casse est ignorée : d'autres lecteurs peuvent tenir ces noms pour égaux.
  var entreesLues = 0;
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes, callback: (entree) {
      if (entree.name.toLowerCase() == 'content.xml') entreesLues++;
    });
  } catch (error) {
    return refusArchive('.odt', error);
  }

  // Selon la version du package `archive`, un répertoire central illisible
  // lève une exception (cas ci-dessus) ou produit une archive vide sans
  // erreur. Un .odt sans aucune entrée n'est jamais valide : on le refuse
  // comme corrompu, pour que le motif ne dépende pas de la version de la
  // dépendance.
  if (archive.isEmpty) {
    return const IngestRefused(
      'Archive .odt corrompue ou illisible : aucune entrée lisible.',
    );
  }

  final mimetypeFile = archive.findFile('mimetype');
  if (mimetypeFile == null) {
    return const IngestRefused(
      'Fichier .odt invalide : entrée « mimetype » introuvable dans '
      "l'archive.",
    );
  }

  if (mimetypeFile.size > _maxMimetypeEntryBytes) {
    return const IngestRefused(
      'Fichier .odt invalide : entrée « mimetype » de taille inattendue.',
    );
  }

  final Uint8List mimetypeBytes;
  try {
    mimetypeBytes = decompressBounded(mimetypeFile, _maxMimetypeEntryBytes);
  } on ZipBombDetected {
    return const IngestRefused(
      'Fichier .odt invalide : entrée « mimetype » de taille inattendue.',
    );
  } catch (error) {
    return refusArchive('.odt', error, etape: 'mimetype');
  }

  if (utf8.decode(mimetypeBytes, allowMalformed: true) != _odtMimeType) {
    return const IngestRefused(
      'Fichier .odt invalide : type MIME OpenDocument absent ou '
      'incorrect (fichier refusé).',
    );
  }

  if (entreesLues > 1) {
    return const IngestRefused(
      'Fichier .odt refusé : « content.xml » figure plusieurs fois dans '
      "l'archive (contenu ambigu).",
    );
  }

  final documentFile = archive.findFile('content.xml');
  if (documentFile == null) {
    return const IngestRefused(
      'Fichier .odt invalide : « content.xml » introuvable dans '
      "l'archive.",
    );
  }

  // Garde-fou zip bomb, couche 1 : rejet rapide sur la taille annoncée par
  // l'en-tête ZIP, avant toute décompression — capte la grande majorité
  // des cas (générateurs de zip bomb usuels, fichiers énormes par erreur)
  // sans le moindre coût de décompression.
  if (documentFile.size > maxEntryBytes) {
    return const IngestRefused(
      'Fichier .odt refusé : « content.xml » déclare une taille '
      'décompressée excessive (protection zip bomb).',
      code: refusArchiveTropDense,
    );
  }

  // Garde-fou zip bomb, couche 2 : plafond appliqué PENDANT la
  // décompression elle-même, sur les octets réellement produits — au cas
  // où l'en-tête mentirait sur la taille déclarée (couche 1 seule fait
  // confiance à une métadonnée du fichier, jamais garantie honnête).
  final Uint8List content;
  try {
    content = decompressBounded(documentFile, maxEntryBytes);
  } on ZipBombDetected {
    return const IngestRefused(
      'Fichier .odt refusé : « content.xml » dépasse la taille maximale '
      'autorisée une fois décompressé (protection zip bomb).',
      code: refusArchiveTropDense,
    );
  } catch (error) {
    return refusArchive('.odt', error, etape: 'content.xml');
  }

  if (tropDeBalises(content)) {
    return const IngestRefused(
      'Fichier .odt refusé : « content.xml » contient trop de balises '
      '(document trop dense).',
      code: refusArchiveTropDense,
    );
  }

  final String xml;
  try {
    xml = utf8.decode(content);
  } on FormatException {
    return const IngestRefused(
      'Contenu de « content.xml » illisible (encodage inattendu).',
    );
  }

  // Extraction avant les contrôles du XML (P2-763) : un texte trop long est
  // refusé au plafond, sans payer leurs parcours complets. Toute autre erreur
  // attend ces contrôles, dont le motif est plus précis.
  String? texte;
  // Suivi des modifications ou commentaire sauté (P2-875).
  var nonLu = false;
  // Image ou objet en base64, jamais lu (P2-897).
  var binaire = false;
  try {
    texte = extractOdtPlainText(xml,
        surContenuNonLu: () => nonLu = true, surBinaire: () => binaire = true);
  } on ListeEncadreeADates {
    return const IngestRefused(
      'Fichier .odt refusé : une liste à dates de naissance est placée dans un '
      'autre tableau (encadré), ses dates ne peuvent pas être lues ligne par '
      'ligne. Sortez la liste de l’encadré, puis déposez à nouveau le fichier.',
    );
  } on ExtractedTextTooLong {
    return const IngestRefused(
      'Fichier .odt refusé : le texte extrait dépasse la longueur maximale '
      'autorisée (document trop dense).',
      code: refusArchiveTropDense,
    );
  } catch (_) {
    texte = null;
  }

  final refusal = namespacePrefixRefusal(
        xml,
        namespace: _odtTextNamespace,
        expectedPrefix: 'text',
        format: '.odt',
      ) ??
      // « office: » aussi : sous un autre préfixe, un commentaire serait lu.
      namespacePrefixRefusal(
        xml,
        namespace: _odtOfficeNamespace,
        expectedPrefix: 'office',
        format: '.odt',
      ) ??
      unsupportedXmlRefusal(xml, format: '.odt');
  // Même code que le XML malformé : pour le journal, le texte n'a pas pu être
  // lu (P2-744).
  if (refusal != null) return IngestRefused(refusal, code: refusXmlMalforme);
  // Balises coupées ou mal emboîtées (P2-787), comme pour le `.docx` : sans ce
  // contrôle, un document tronqué était lu en partie, sans signal.
  if (!xmlEquilibre(xml)) {
    return const IngestRefused(_refusMalforme, code: refusXmlMalforme);
  }

  final text = texte;
  if (text == null) {
    return const IngestRefused(_refusMalforme, code: refusXmlMalforme);
  }

  final enTetes = _enTetesEtPieds(archive, maxEntryBytes);
  return IngestedText(
    text: text,
    format: IngestFormat.odt,
    warnings: [
      if (text.trim().isEmpty) 'empty',
      if (nonLu || enTetes.nonLus || _objetsAvecTexte(archive, maxEntryBytes))
        'ignored_parts',
      if (binaire || enTetes.binaire || _hasImage(archive, xml))
        'images_non_traitees',
    ],
  );
}

/// Image dans le corps : incluse (base64 comprise) ou liée.
final RegExp _imageTag = RegExp(r'<draw:image[\s/>]');

/// `true` si le document porte une image (P2-866). Elle n'est jamais lue ni
/// masquée : on la signale. Le dossier `Pictures/` couvre aussi les images
/// des en-têtes et pieds de page ; la miniature (`Thumbnails/`) n'en est pas.
bool _hasImage(Archive archive, String xml) =>
    archive.files
        .any((f) => f.name.startsWith('Pictures/') && !f.name.endsWith('/')) ||
    _imageTag.hasMatch(xml);

/// Partie principale d'un objet incorporé (`Object 1/content.xml`) : graphique,
/// équation, feuille. Le nom du dossier est libre.
final RegExp _contenuObjet = RegExp(r'/content\.xml$');

/// Un élément porte un caractère autre qu'un blanc.
final RegExp _texteXml = RegExp(r'>[ \t\r\n]*[^ \t\r\n<]');

/// `true` si un objet incorporé porte du texte, ou n'a pas pu être vérifié dans
/// le budget commun [maxBytes]. Il n'est jamais lu (P2-1331).
bool _objetsAvecTexte(Archive archive, int maxBytes) {
  var reste = maxBytes;
  for (final file in archive.files) {
    if (!_contenuObjet.hasMatch(file.name)) continue;
    if (file.size > reste) return true;
    try {
      final octets = decompressBounded(file, reste);
      reste -= octets.length;
      if (_texteXml.hasMatch(utf8.decode(octets, allowMalformed: true))) {
        return true;
      }
    } catch (_) {
      return true;
    }
  }
  return false;
}

const String _refusMalforme =
    'Fichier .odt refusé : contenu XML de « content.xml » malformé '
    '(entité ou balise illisible).';

const String _odtOfficeNamespace =
    'urn:oasis:names:tc:opendocument:xmlns:office:1.0';

const String _odtTextNamespace =
    'urn:oasis:names:tc:opendocument:xmlns:text:1.0';

/// Noms des blocs d'en-tête et de pied de page ODT (`style:header`,
/// `style:footer-left`…), dans l'ordre où l'ancien motif les essayait.
const List<String> _headerFooterNames = [
  'header-left',
  'header-first',
  'header',
  'footer-left',
  'footer-first',
  'footer',
];

final RegExp _wordChar = RegExp(r'[A-Za-z0-9_]');

/// Contenus des blocs `<style:header…>…</style:header…>` de [xml], dans
/// l'ordre.
///
/// Balayage linéaire (P2-429). L'ancien motif
/// `<style:(header|footer)(-left|-first)?\b[^>]*>([\s\S]*?)</style:…>`,
/// appliqué par `allMatches`, reprenait la recherche paresseuse du fermant
/// à chaque ouverture : des `<style:header>` non fermés répétés coûtaient un
/// temps quadratique (15,7 s pour 16 000 ouvertures). Même définition ici :
/// nom suivi d'un caractère hors `[A-Za-z0-9_]`, ouverture jusqu'au premier
/// `>`, contenu jusqu'au premier fermant de l'un des six noms ; la recherche
/// reprend après ce fermant. Les positions du prochain `>` et du prochain
/// fermant ne reculent jamais : chaque caractère est relu un nombre borné de
/// fois.
Iterable<String> _headerFooterContents(String xml) sync* {
  const ouverture = '<style:';
  const fermeture = '</style:';
  var i = 0;
  var gt = -1; // premier `>` connu à partir de la position courante
  while (true) {
    final open = xml.indexOf(ouverture, i);
    if (open < 0) return;
    final nameStart = open + ouverture.length;
    final isBlock = (xml.startsWith('header', nameStart) ||
            xml.startsWith('footer', nameStart)) &&
        (nameStart + 6 >= xml.length ||
            !_wordChar.hasMatch(xml[nameStart + 6]));
    if (!isBlock) {
      i = nameStart;
      continue;
    }
    if (gt < nameStart) gt = xml.indexOf('>', nameStart);
    if (gt < 0) return; // aucun `>` plus loin : plus aucune ouverture.
    final contentStart = gt + 1;
    final end = _firstClosing(xml, contentStart, fermeture);
    if (end == null) return; // aucun fermant plus loin.
    yield xml.substring(contentStart, end.$1);
    i = end.$2;
  }
}

/// Premier fermant `</style:header…>` ou `</style:footer…>` à partir de
/// [from] : (début, fin), ou `null`.
(int, int)? _firstClosing(String xml, int from, String fermeture) {
  var j = from;
  while (true) {
    final c = xml.indexOf(fermeture, j);
    if (c < 0) return null;
    final nameStart = c + fermeture.length;
    for (final name in _headerFooterNames) {
      final tagEnd = nameStart + name.length;
      if (xml.startsWith(name, nameStart) &&
          tagEnd < xml.length &&
          xml.codeUnitAt(tagEnd) == 0x3e /* > */) {
        return (c, tagEnd + 1);
      }
    }
    j = nameStart;
  }
}

/// En-têtes et pieds de page ODT : ils vivent dans `styles.xml`, que
/// l'extracteur ne lit pas. `nonLus` quand ils contiennent du texte ou des
/// données en base64 (ou sont illisibles), `binaire` pour ces dernières.
({bool nonLus, bool binaire}) _enTetesEtPieds(
    Archive archive, int maxEntryBytes) {
  const illisibles = (nonLus: true, binaire: false);
  final styles = archive.findFile('styles.xml');
  if (styles == null) return (nonLus: false, binaire: false);
  if (styles.size > maxEntryBytes) return illisibles;
  var nonLus = false;
  var binaire = false;
  try {
    final xml = utf8.decode(decompressBounded(styles, maxEntryBytes),
        allowMalformed: true);
    for (final contenu in _headerFooterContents(xml)) {
      final texte = extractOdtPlainText(contenu,
          surContenuNonLu: () => nonLus = true,
          surBinaire: () => binaire = true);
      if (texte.trim().isNotEmpty) nonLus = true;
      // Les deux signaux acquis : la suite n'apporte plus rien.
      if (nonLus && binaire) break;
    }
    return (nonLus: nonLus || binaire, binaire: binaire);
  } catch (_) {
    return (nonLus: true, binaire: binaire);
  }
}
