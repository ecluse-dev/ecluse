import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'docx_xml.dart' show maxSafeXmlTags;
import 'ingest_result.dart';
import 'magic_bytes.dart';
import 'motif_refus.dart';
import 'ods_xml.dart';
import 'pdf/pdf_guard.dart' show pdfRefusalEncrypted;
import 'refus_archive.dart';
import 'xlsx_xml.dart'
    show
        ContexteTableur,
        RefusTableur,
        TexteBorne,
        avertContenuMasque,
        avertPartiesIgnorees;
import 'xml_guards.dart';
import 'zip_guard.dart';

const String _typeMime = 'application/vnd.oasis.opendocument.spreadsheet';

/// Extrait le texte d'un classeur `.ods` tel que l'utilisateur le voit
/// (P2-816, spec `agent/specs/P2-809.md`).
///
/// Mêmes règles que `ingestXlsx` : ce qui n'est pas lu est signalé ou fait
/// refuser le fichier ; [maxOctets], [maxBalises] et [maxCaracteres], qui sont
/// des paramètres de test, valent pour **toutes les parties lues ensemble**.
IngestResult ingestOds(List<int> bytes,
    {int maxOctets = maxSafeZipEntryBytes,
    int maxBalises = maxSafeXmlTags,
    int maxCaracteres = maxSafeExtractedChars}) {
  if (!bytesStartWith(bytes, zipLocalFileSignature)) {
    return const IngestRefused(
      'Le fichier .ods est illisible : signature ZIP absente en tête de '
      'fichier (extension et contenu incohérents), fichier refusé.',
    );
  }

  // `Archive` ne garde que la dernière de deux entrées du même nom (P2-743).
  final noms = <String>{};
  var enDouble = false;
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes, callback: (entree) {
      if (!noms.add(entree.name.toLowerCase())) enDouble = true;
    });
  } catch (error) {
    return refusArchive('.ods', error);
  }
  if (archive.isEmpty) {
    return const IngestRefused(
      'Archive .ods corrompue ou illisible : aucune entrée lisible.',
    );
  }
  if (enDouble) {
    return const IngestRefused(
      'Fichier .ods refusé : une même partie figure plusieurs fois dans '
      "l'archive (contenu ambigu).",
    );
  }

  try {
    return _lis(_Parties(archive, maxOctets, maxBalises), maxCaracteres);
  } on RefusTableur catch (e) {
    return e.refus;
  } on ZipBombDetected {
    return const IngestRefused(
      'Fichier .ods refusé : le classeur dépasse la taille maximale autorisée '
      'une fois décompressé (protection zip bomb).',
      code: refusArchiveTropDense,
    );
  } on ExtractedTextTooLong {
    return const IngestRefused(
      'Fichier .ods refusé : le texte extrait dépasse la longueur maximale '
      'autorisée (document trop dense).',
      code: refusArchiveTropDense,
    );
  } catch (_) {
    // L'erreur n'est pas reprise : elle pourrait citer une valeur.
    return const IngestRefused(
      'Fichier .ods refusé : contenu XML du classeur malformé ou incohérent.',
      code: refusXmlMalforme,
    );
  }
}

IngestResult _lis(_Parties parties, int maxCaracteres) {
  if (parties.texte('mimetype') != _typeMime) {
    throw const RefusTableur(IngestRefused(
      'Fichier .ods invalide : type MIME OpenDocument absent ou incorrect '
      '(fichier refusé).',
    ));
  }
  // Un `.ods` protégé par mot de passe reste un ZIP : seul le manifeste dit que
  // ses parties sont chiffrées. À lire avant elles.
  final manifeste = parties.texte('META-INF/manifest.xml');
  if (manifeste != null && _chiffre.hasMatch(manifeste)) {
    throw const RefusTableur(IngestRefused(
      'Fichier .ods refusé : classeur protégé par mot de passe. '
      'Enregistrez-en une copie sans mot de passe, puis recommencez.',
      code: pdfRefusalEncrypted,
    ));
  }
  final contenu = parties.xml('content.xml', 'office:document-content');
  if (contenu == null) {
    throw const RefusTableur(IngestRefused(
      'Fichier .ods invalide : « content.xml » introuvable dans '
      "l'archive.",
    ));
  }
  final styles = parties.xml('styles.xml', 'office:document-styles');

  final contexte =
      ContexteTableur(chaines: const [], formats: const [], date1904: false);
  final sortie = TexteBorne(maxCaracteres);
  final aucuneValeur = ecrisClasseurOds(contenu, styles, contexte, sortie);
  if (parties.resteNonLu) contexte.avertissements.add(avertPartiesIgnorees);

  return IngestedText(
    // Sans valeur lue, il ne reste que les en-têtes « Feuille n » : la page
    // annonce « rien ne sera envoyé », le texte doit le tenir (P2-865).
    text: aucuneValeur ? '' : sortie.texte,
    format: IngestFormat.ods,
    warnings: [
      if (aucuneValeur) 'empty',
      ...contexte.avertissements,
      if (contexte.masquees > 0) '$avertContenuMasque:${contexte.masquees}',
      // Sans texte, aucun onglet n'est renommé « Feuille n » : rien à dire.
      if (contexte.avertissementNoms case final a? when !aucuneValeur) a,
    ],
  );
}

final RegExp _chiffre = RegExp(r'<(?:[\w.-]+:)?encryption-data[\s/>]');

/// Parties de l'archive : lues sous un budget commun, et relevées, pour que
/// toute partie **non lue** soit signalée.
final class _Parties {
  _Parties(this._archive, this._octets, this._balises);

  final Archive _archive;
  int _octets;
  int _balises;
  final Set<String> _lues = {};

  /// Contenu de la partie [nom], `null` si elle est absente.
  String? texte(String nom) {
    final fichier = _archive.findFile(nom);
    if (fichier == null) return null;
    _lues.add(nom);
    if (fichier.size > _octets) throw const ZipBombDetected();
    final Uint8List contenu;
    try {
      contenu = decompressBounded(fichier, _octets);
    } on ZipBombDetected {
      rethrow;
    } catch (error) {
      throw RefusTableur(refusArchive('.ods', error, etape: nom));
    }
    _octets -= contenu.length;
    for (final octet in contenu) {
      if (octet == 0x3C && --_balises < 0) {
        throw const RefusTableur(IngestRefused(
          'Fichier .ods refusé : le classeur contient trop de balises '
          '(document trop dense).',
          code: refusArchiveTropDense,
        ));
      }
    }
    return utf8.decode(contenu);
  }

  NoeudOds? xml(String nom, String racine) {
    final xml = texte(nom);
    if (xml == null) return null;
    var refus = unsupportedXmlRefusal(xml, format: '.ods');
    for (final MapEntry(key: prefixe, value: espace) in espacesOds.entries) {
      refus ??= namespacePrefixRefusal(xml,
          namespace: espace, expectedPrefix: prefixe, format: '.ods');
    }
    if (refus != null) {
      throw RefusTableur(IngestRefused(refus, code: refusXmlMalforme));
    }
    return lisXmlOds(xml, racine: racine);
  }

  /// Parties sans texte de l'utilisateur : réglages, propriétés du fichier et
  /// vignette de la première feuille, que LibreOffice écrit dans tout classeur.
  /// Liste fermée : une partie oubliée ici est signalée, jamais tue.
  static final RegExp _neutre = RegExp(r'^(?:meta\.xml|settings\.xml'
      r'|manifest\.rdf|Thumbnails/thumbnail\.png|Configurations2/.*)$');

  bool get resteNonLu => _archive.files.any((f) =>
      !f.name.endsWith('/') &&
      !_lues.contains(f.name) &&
      !_neutre.hasMatch(f.name));
}
