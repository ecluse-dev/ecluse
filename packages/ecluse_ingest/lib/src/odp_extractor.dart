import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'docx_xml.dart' show maxSafeXmlTags;
import 'ingest_result.dart';
import 'magic_bytes.dart';
import 'motif_refus.dart';
import 'odp_xml.dart';
import 'ods_xml.dart' show NoeudOds, lisXmlOds;
import 'pdf/pdf_guard.dart' show pdfRefusalEncrypted, pdfRefusalNoText;
import 'refus_archive.dart';
import 'xlsx_xml.dart'
    show RefusTableur, TexteBorne, avertContenuMasque, avertPartiesIgnorees;
import 'xml_guards.dart';
import 'zip_guard.dart';

const String _typeMime = 'application/vnd.oasis.opendocument.presentation';

/// Extrait le texte d'une présentation `.odp` (P2-1187, spec
/// `agent/specs/P2-982.md`) : pages dans l'ordre du fichier, puis les notes de
/// chacune.
///
/// Dans une page, l'ordre est celui du fichier (ordre d'empilement) : trier par
/// position serait une supposition. Ce qui n'est pas lu est signalé ou fait
/// refuser le fichier. [maxOctets], [maxBalises] et [maxCaracteres],
/// paramètres de test, valent pour **toutes les parties lues ensemble**.
IngestResult ingestOdp(List<int> bytes,
    {int maxOctets = maxSafeZipEntryBytes,
    int maxBalises = maxSafeXmlTags,
    int maxCaracteres = maxSafeExtractedChars}) {
  if (!bytesStartWith(bytes, zipLocalFileSignature)) {
    return const IngestRefused(
      'Le fichier .odp est illisible : signature ZIP absente en tête de '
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
    return refusArchive('.odp', error);
  }
  if (archive.isEmpty) {
    return const IngestRefused(
      'Archive .odp corrompue ou illisible : aucune entrée lisible.',
    );
  }
  if (enDouble) {
    return const IngestRefused(
      'Fichier .odp refusé : une même partie figure plusieurs fois dans '
      "l'archive (contenu ambigu).",
    );
  }

  try {
    return _lis(
        archive, _Parties(archive, maxOctets, maxBalises), maxCaracteres);
  } on RefusTableur catch (e) {
    return e.refus;
  } on ZipBombDetected {
    return const IngestRefused(
      'Fichier .odp refusé : la présentation dépasse la taille maximale '
      'autorisée une fois décompressée (protection zip bomb).',
      code: refusArchiveTropDense,
    );
  } on ExtractedTextTooLong {
    return const IngestRefused(
      'Fichier .odp refusé : le texte extrait dépasse la longueur maximale '
      'autorisée (document trop dense).',
      code: refusArchiveTropDense,
    );
  } catch (_) {
    // L'erreur n'est pas reprise : elle pourrait citer une valeur.
    return const IngestRefused(
      'Fichier .odp refusé : contenu XML de la présentation malformé ou '
      'incohérent.',
      code: refusXmlMalforme,
    );
  }
}

IngestResult _lis(Archive archive, _Parties parties, int maxCaracteres) {
  if (parties.texte('mimetype') != _typeMime) {
    throw const RefusTableur(IngestRefused(
      'Fichier .odp invalide : type MIME OpenDocument absent ou incorrect '
      '(fichier refusé).',
    ));
  }
  // Un `.odp` protégé par mot de passe reste un ZIP : seul le manifeste le dit.
  // À lire avant les autres parties.
  final manifeste = parties.texte('META-INF/manifest.xml');
  if (manifeste != null && _chiffre.hasMatch(manifeste)) {
    throw const RefusTableur(IngestRefused(
      'Fichier .odp refusé : présentation protégée par mot de passe. '
      'Enregistrez-en une copie sans mot de passe, puis recommencez.',
      code: pdfRefusalEncrypted,
    ));
  }
  final contenu = parties.xml('content.xml', 'office:document-content');
  if (contenu == null) {
    throw const RefusTableur(IngestRefused(
      'Fichier .odp invalide : « content.xml » introuvable dans '
      "l'archive.",
      code: refusXmlMalforme,
    ));
  }
  final styles = parties.xml('styles.xml', 'office:document-styles');
  final pages =
      contenu.enfant('office:body')?.enfant('office:presentation')?.enfants;
  if (pages == null) {
    throw const FormatException('présentation illisible');
  }

  final cachees = _stylesMasques([contenu, if (styles != null) styles]);
  final lecture = LecturePagesOdp(maxCaracteres);
  final sortie = TexteBorne(maxCaracteres);
  var masquees = 0;
  for (final page in pages) {
    switch (page.nom) {
      case 'draw:page':
        if (cachees.contains(page.attributs['draw:style-name'])) {
          masquees++;
          continue;
        }
        final lignes = lecture.lignes(page);
        if (lignes.isEmpty) continue;
        if (sortie.longueur > 0) sortie.ecris('\n');
        for (final ligne in lignes) {
          sortie
            ..ecris(ligne)
            ..ecris('\n');
        }
      case 'presentation:settings':
        break;
      // En-têtes, pieds de page et dates fixes, répétés sur les pages : non
      // lus, signalés.
      default:
        if (page.contenu.any((o) => o is! NoeudOds || o.contenu.isNotEmpty)) {
          lecture.avertissements.add(avertPartiesIgnorees);
        }
    }
  }

  // Masques : jamais lus, signalés s'ils portent un texte à eux.
  final masques = styles?.enfant('office:master-styles');
  if (masques != null && lecture.aUnTextePropre(masques)) {
    lecture.avertissements.add(avertPartiesIgnorees);
  }
  if (parties.resteNonLu) lecture.avertissements.add(avertPartiesIgnorees);

  final image =
      lecture.image || archive.files.any((f) => _imageRangee.hasMatch(f.name));

  final texte = sortie.texte;
  if (texte.isEmpty && (image || lecture.objet)) {
    return const IngestRefused(
      'Fichier .odp refusé : aucun texte lisible, la présentation ne porte '
      'que des images, des graphiques ou des objets, qui ne sont pas lus.',
      // Code de la spec, partagé avec le PDF, comme pour `.pptx`.
      code: pdfRefusalNoText,
    );
  }
  final total = masquees + lecture.masques;
  return IngestedText(
    text: texte,
    format: IngestFormat.odp,
    warnings: [
      if (texte.isEmpty) 'empty',
      ...lecture.avertissements,
      if (image) 'images_non_traitees',
      if (total > 0) '$avertContenuMasque:$total',
    ],
  );
}

/// Noms des styles de page qui masquent la page.
Set<String> _stylesMasques(List<NoeudOds> documents) {
  final masques = <String>{};
  for (final document in documents) {
    for (final groupe in document.enfants) {
      if (groupe.nom != 'office:automatic-styles' &&
          groupe.nom != 'office:styles') {
        continue;
      }
      for (final style in groupe.enfants) {
        if (style.nom != 'style:style' ||
            style.attributs['style:family'] != 'drawing-page') {
          continue;
        }
        final cache = style.enfants
            .any((p) => p.attributs['presentation:visibility'] == 'hidden');
        final nom = style.attributs['style:name'];
        if (cache && nom != null) masques.add(nom);
      }
    }
  }
  return masques;
}

final RegExp _chiffre = RegExp(r'<(?:[\w.-]+:)?encryption-data[\s/>]');

/// Images de l'auteur. Les `.svm` sont les aperçus que LibreOffice dessine pour
/// les tableaux : une image de l'auteur dans ce format est vue par `draw:image`.
final RegExp _imageRangee = RegExp(
    r'^Pictures/[^/]+\.(?:png|jpe?g|gif|bmp|tiff?|webp|svg|emf|wmf)$',
    caseSensitive: false);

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
      throw RefusTableur(
          refusArchive('.odp', error, etape: 'partie de la présentation'));
    }
    _octets -= contenu.length;
    for (final octet in contenu) {
      if (octet == 0x3C && --_balises < 0) {
        throw const RefusTableur(IngestRefused(
          'Fichier .odp refusé : la présentation contient trop de balises '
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
    var refus = unsupportedXmlRefusal(xml, format: '.odp');
    for (final MapEntry(key: prefixe, value: espace) in espacesOdp.entries) {
      refus ??= namespacePrefixRefusal(xml,
          namespace: espace, expectedPrefix: prefixe, format: '.odp');
    }
    if (refus != null) {
      throw RefusTableur(IngestRefused(refus, code: refusXmlMalforme));
    }
    return lisXmlOds(xml, racine: racine);
  }

  /// Parties sans texte de l'utilisateur : réglages, propriétés du fichier,
  /// vignette ; les images ont leur propre avertissement. Liste fermée : une
  /// partie oubliée ici est signalée, jamais tue.
  static final RegExp _neutre = RegExp(r'^(?:meta\.xml|settings\.xml'
      r'|manifest\.rdf|Thumbnails/thumbnail\.png|Configurations2/.*'
      r'|layout-cache|Pictures/[^/]+)$');

  bool get resteNonLu => _archive.files.any((f) =>
      !f.name.endsWith('/') &&
      !_lues.contains(f.name) &&
      !_neutre.hasMatch(f.name));
}
